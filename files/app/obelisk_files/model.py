import os
import threading
import time
from enum import IntEnum
from PyQt6.QtCore import (QAbstractListModel, QFileSystemWatcher, QModelIndex, QObject, Qt, QTimer,
                          pyqtProperty, pyqtSignal, pyqtSlot)

from . import fsutil
from .fsutil import Gio, GLib, natural_key

ATTRS = ("standard::name,standard::display-name,standard::type,standard::size,standard::fast-content-type,"
         "standard::is-hidden,standard::is-symlink,standard::target-uri,time::modified,time::created,"
         "thumbnail::path,thumbnail::is-valid,access::can-write,trash::orig-path,unix::mode")


class Entry:
    __slots__ = ("name", "path", "uri", "isDir", "size", "mtime", "ctime", "ctype", "hidden", "iconName", "thumb",
                 "thumbable", "isLink", "canWrite", "sel", "row", "nkey", "subtitle", "orig", "mode", "_type")

    def __init__(self):
        self.thumb = ""
        self.sel = False
        self.row = -1
        self.subtitle = ""
        self.orig = ""
        self._type = None

    @property
    def typeText(self):
        if self._type is None:
            self._type = fsutil.type_text(self.ctype, self.isDir)
        return self._type


def _thumbable(ctype, size):
    return size > 0 and (ctype.startswith("image/") or ctype.startswith("video/")) and \
        ctype not in ("image/x-xcf", "image/vnd.adobe.photoshop")


def entry_from_info(info, parent, trash=False):
    e = Entry()
    name = info.get_name()
    ft = info.get_file_type()
    e.isDir = ft == Gio.FileType.DIRECTORY
    e.size = 0 if e.isDir else info.get_size()
    e.mtime = info.get_attribute_uint64("time::modified")
    e.ctime = info.get_attribute_uint64("time::created")
    e.isLink = info.get_is_symlink()
    e.hidden = info.get_is_hidden() or name.endswith("~")
    ct = info.get_attribute_string("standard::fast-content-type") or "application/octet-stream"
    if e.isDir:
        ct = "inode/directory"
    e.ctype = ct
    e.canWrite = info.get_attribute_boolean("access::can-write")
    e.mode = info.get_attribute_uint32("unix::mode")
    if trash:
        e.path = os.path.join(parent, name)
        e.uri = fsutil.path_to_uri(e.path)
        e.orig, deleted = fsutil.read_trashinfo(e.path)
        e.name = os.path.basename(e.orig) or name
        e.subtitle = os.path.dirname(e.orig)
        e.mtime = deleted or e.mtime
        e.hidden = False
    else:
        e.name = name
        e.path = os.path.join(parent, name)
        e.uri = fsutil.path_to_uri(e.path)
    e.nkey = natural_key(e.name)
    e.iconName = fsutil.folder_icon(e.path) if e.isDir else fsutil.icon_names(ct)
    e.thumbable = _thumbable(ct, e.size)
    if e.thumbable:
        tp = info.get_attribute_byte_string("thumbnail::path")
        if tp and info.get_attribute_boolean("thumbnail::is-valid") and os.path.exists(tp):
            e.thumb = "file://" + tp
    return e


def list_dir(path):
    trash = fsutil.is_trash(path)
    if trash:
        os.makedirs(fsutil.TRASH_FILES, exist_ok=True)
        dirs = [d for d, _, _ in fsutil.trash_dirs()]
    else:
        dirs = [path]
    out = []
    for d in dirs:
        try:
            en = Gio.File.new_for_path(d).enumerate_children(ATTRS, Gio.FileQueryInfoFlags.NONE, None)
        except GLib.Error:
            if len(dirs) == 1:
                raise
            continue
        while True:
            info = en.next_file(None)
            if info is None:
                break
            try:
                out.append(entry_from_info(info, d, trash))
            except Exception:
                continue
        en.close(None)
    return out


class R(IntEnum):
    name = Qt.ItemDataRole.UserRole + 1
    path = name + 1
    isDir = name + 2
    size = name + 3
    sizeText = name + 4
    modifiedText = name + 5
    typeText = name + 6
    iconName = name + 7
    thumb = name + 8
    thumbable = name + 9
    selected = name + 10
    cut = name + 11
    hidden = name + 12
    subtitle = name + 13
    isLink = name + 14
    ctype = name + 15


class _Bridge(QObject):
    listed = pyqtSignal(int, list, str, int)
    found = pyqtSignal(int, list)
    searchDone = pyqtSignal(int, bool)


class FolderModel(QAbstractListModel):
    countChanged = pyqtSignal()
    loadingChanged = pyqtSignal()
    selectionChanged = pyqtSignal()
    listingReady = pyqtSignal()
    errorChanged = pyqtSignal()
    searchingChanged = pyqtSignal()
    changedExternally = pyqtSignal()
    thumbRequested = pyqtSignal(str, int, str)
    thumbCancelled = pyqtSignal(str)

    def __init__(self, thumbs):
        super().__init__()
        self._all = []
        self._rows = []
        self._by_path = {}
        self._sel = set()
        self._cut = set()
        self._anchor = -1
        self._path = ""
        self._gen = 0
        self._loading = False
        self._error = ""
        self._sort = ("name", True, True)
        self._hidden = False
        self._text = ""
        self._spec = []
        self._single = False
        self._dirs_only = False
        self._searching = False
        self._search_cancel = None
        self._search_capped = False
        self._selSize = 0
        self._selCount = 0
        self._total = 0
        self._thumbs = thumbs
        thumbs.ready.connect(self._thumb_ready)
        self._bridge = _Bridge()
        self._bridge.listed.connect(self._on_listed)
        self._bridge.found.connect(self._on_found)
        self._bridge.searchDone.connect(self._on_search_done)
        self._watch = QFileSystemWatcher(self)
        self._watch.directoryChanged.connect(self._dir_changed)
        self._debounce = QTimer(self)
        self._debounce.setSingleShot(True)
        self._debounce.setInterval(140)
        self._debounce.timeout.connect(self.refresh)
        self._pending_select = []

    def roleNames(self):
        return {int(r): r.name.encode() for r in R}

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self._rows)

    def data(self, index, role=Qt.ItemDataRole.DisplayRole):
        if not index.isValid():
            return None
        e = self._rows[index.row()]
        if role == R.name or role == Qt.ItemDataRole.DisplayRole:
            return e.name
        if role == R.selected:
            return e.sel
        if role == R.iconName:
            return e.iconName
        if role == R.isDir:
            return e.isDir
        if role == R.thumb:
            return e.thumb
        if role == R.path:
            return e.path
        if role == R.sizeText:
            return "" if e.isDir else fsutil.human_size(e.size)
        if role == R.modifiedText:
            return fsutil.fmt_time(e.mtime)
        if role == R.typeText:
            return e.typeText
        if role == R.thumbable:
            return e.thumbable
        if role == R.cut:
            return e.path in self._cut
        if role == R.hidden:
            return e.hidden
        if role == R.subtitle:
            return e.subtitle
        if role == R.isLink:
            return e.isLink
        if role == R.size:
            return e.size
        if role == R.ctype:
            return e.ctype
        return None

    @pyqtProperty(int, notify=countChanged)
    def count(self):
        return len(self._rows)

    @pyqtProperty(int, notify=countChanged)
    def total(self):
        return self._total

    @pyqtProperty(bool, notify=loadingChanged)
    def loading(self):
        return self._loading

    @pyqtProperty(str, notify=errorChanged)
    def error(self):
        return self._error

    @pyqtProperty(bool, notify=searchingChanged)
    def searching(self):
        return self._searching

    @pyqtProperty(bool, notify=searchingChanged)
    def searchCapped(self):
        return self._search_capped

    @pyqtProperty(int, notify=selectionChanged)
    def selectedCount(self):
        return self._selCount

    @pyqtProperty(float, notify=selectionChanged)
    def selectedSize(self):
        return float(self._selSize)

    @pyqtProperty(str, notify=listingReady)
    def path(self):
        return self._path

    def _set_loading(self, v):
        if self._loading != v:
            self._loading = v
            self.loadingChanged.emit()

    def _set_error(self, s):
        if self._error != s:
            self._error = s
            self.errorChanged.emit()

    def _emit_counts(self):
        self._total = len(self._all) if self._hidden else sum(1 for e in self._all if not e.hidden)
        self.countChanged.emit()

    @pyqtSlot(str)
    def setPath(self, path):
        self._cancel_search()
        self._gen += 1
        self._path = path
        self._sel.clear()
        self._anchor = -1
        self._pending_select = []
        self._set_error("")
        self._set_loading(True)
        self._rewatch()
        self._spawn(path, self._gen, 0)

    @pyqtSlot()
    def reload(self):
        self._gen += 1
        self._set_loading(True)
        self._spawn(self._path, self._gen, 1)

    def _spawn(self, path, gen, mode):
        def work():
            try:
                res = list_dir(path)
                self._bridge.listed.emit(gen, res, "", mode)
            except GLib.Error as ex:
                self._bridge.listed.emit(gen, [], ex.message, mode)
            except OSError as ex:
                self._bridge.listed.emit(gen, [], ex.strerror or str(ex), mode)
        threading.Thread(target=work, daemon=True).start()

    def _rewatch(self):
        w = self._watch.directories()
        if w:
            self._watch.removePaths(w)
        ps = [d for d, _, _ in fsutil.trash_dirs()] if fsutil.is_trash(self._path) else [self._path]
        for p in ps:
            if p and os.path.isdir(p):
                self._watch.addPath(p)

    def _dir_changed(self, _):
        if not self._searching:
            self._debounce.start()

    @pyqtSlot()
    def refresh(self):
        if self._searching or self._loading or not self._path:
            return
        self._spawn(self._path, self._gen, 2)

    def _on_listed(self, gen, entries, err, mode):
        if gen != self._gen:
            return
        if err:
            self._set_error(err)
            entries = []
        if mode == 2:
            if not self._loading and not err:
                self._merge(entries)
            return
        keep = mode == 1
        for e in entries:
            e.sel = keep and e.path in self._sel
        if not keep:
            self._sel = set()
        else:
            self._sel = {e.path for e in entries if e.sel}
        self._all = entries
        self._by_path = {e.path: e for e in entries}
        self._set_loading(False)
        self._full_rebuild()
        self._rewatch()
        self.listingReady.emit()
        self._apply_pending_select()

    def _apply_pending_select(self):
        if self._pending_select:
            names = self._pending_select
            self._pending_select = []
            self.selectPaths(names)

    @pyqtSlot(list)
    def selectAfterLoad(self, paths):
        self._pending_select = [str(p) for p in paths]

    def _merge(self, entries):
        new = {e.path: e for e in entries}
        old = self._by_path
        changed = False
        for p, e in new.items():
            o = old.get(p)
            if o is None:
                continue
            if o.size != e.size or o.mtime != e.mtime or o.name != e.name:
                o.size, o.mtime, o.ctime, o.ctype, o.mode = e.size, e.mtime, e.ctime, e.ctype, e.mode
                o.iconName, o.thumbable = e.iconName, e.thumbable
                o.thumb = e.thumb
                o._type = None
                if o.row >= 0:
                    ix = self.index(o.row)
                    self.dataChanged.emit(ix, ix)
        removed = [p for p in old if p not in new]
        added = [e for p, e in new.items() if p not in old]
        if not removed and not added:
            self._apply_pending_select()
            return
        for p in removed:
            self._thumbs.cancel(p)
            self._sel.discard(p)
        self._all = [e for e in self._all if e.path in new] + added
        self._by_path = {e.path: e for e in self._all}
        self._incremental()
        self._update_sel_stats()
        self._apply_pending_select()
        self.changedExternally.emit()

    def _visible(self, e):
        if e.hidden and not self._hidden:
            return False
        if self._text and self._text not in e.name.casefold():
            return False
        if self._dirs_only and not e.isDir:
            return False
        if self._spec and not e.isDir and not fsutil.match_filter(self._spec, e.name, e.ctype):
            return False
        return True

    def _sorted_rows(self):
        rows = [e for e in self._all if self._visible(e)]
        key, asc, ff = self._sort
        if key == "size":
            rows.sort(key=lambda e: (e.size, e.nkey), reverse=not asc)
        elif key == "modified":
            rows.sort(key=lambda e: (e.mtime, e.nkey), reverse=not asc)
        elif key == "type":
            rows.sort(key=lambda e: (e.typeText.casefold(), e.nkey), reverse=not asc)
        else:
            rows.sort(key=lambda e: e.nkey, reverse=not asc)
        if ff:
            rows.sort(key=lambda e: not e.isDir)
        return rows

    def _renumber(self):
        for i, e in enumerate(self._rows):
            e.row = i

    def _full_rebuild(self):
        rows = self._sorted_rows()
        self.beginResetModel()
        for e in self._rows:
            if e.row >= 0:
                e.row = -1
        self._rows = rows
        self._renumber()
        self.endResetModel()
        self._emit_counts()
        self._update_sel_stats()

    def _incremental(self):
        target = self._sorted_rows()
        tset = set(map(id, target))
        i = len(self._rows) - 1
        while i >= 0:
            if id(self._rows[i]) not in tset:
                j = i
                while j > 0 and id(self._rows[j - 1]) not in tset:
                    j -= 1
                self.beginRemoveRows(QModelIndex(), j, i)
                for e in self._rows[j:i + 1]:
                    e.row = -1
                del self._rows[j:i + 1]
                self.endRemoveRows()
                i = j - 1
            else:
                i -= 1
        cur = set(map(id, self._rows))
        missing = sum(1 for e in target if id(e) not in cur)
        if missing > 300 or any(a is not b for a, b in zip(
                [e for e in target if id(e) in cur], self._rows)):
            self._full_rebuild()
            return
        j = 0
        for k, e in enumerate(target):
            if j < len(self._rows) and self._rows[j] is e:
                j += 1
            else:
                self.beginInsertRows(QModelIndex(), k, k)
                self._rows.insert(k, e)
                self.endInsertRows()
                j = k + 1
        self._renumber()
        self._emit_counts()

    def _refilter(self):
        self._full_rebuild()

    @pyqtSlot(str, bool, bool)
    def setSort(self, key, asc, folders_first):
        s = (key, asc, folders_first)
        if s != self._sort:
            self._sort = s
            self._full_rebuild()

    @pyqtSlot(bool)
    def setShowHidden(self, v):
        if v != self._hidden:
            self._hidden = v
            self._full_rebuild()

    @pyqtSlot(str)
    def setFilterText(self, t):
        t = t.strip().casefold()
        if t != self._text:
            self._text = t
            self._full_rebuild()

    def setSingleSelect(self, v):
        self._single = v

    def setDirsOnly(self, v):
        if v != self._dirs_only:
            self._dirs_only = v
            self._full_rebuild()

    def setTypeFilter(self, spec):
        spec = [(int(k), str(p)) for k, p in spec]
        if spec != self._spec:
            self._spec = spec
            self._full_rebuild()

    def _thumb_ready(self, path, url):
        e = self._by_path.get(path)
        if e is not None:
            e.thumb = url
            if e.row >= 0:
                ix = self.index(e.row)
                self.dataChanged.emit(ix, ix, [int(R.thumb)])

    @pyqtSlot(int)
    def requestThumb(self, row):
        if 0 <= row < len(self._rows):
            e = self._rows[row]
            if e.thumbable and not e.thumb:
                self._thumbs.request(e.path, e.mtime, e.ctype)

    @pyqtSlot(int)
    def cancelThumb(self, row):
        if 0 <= row < len(self._rows):
            self._thumbs.cancel(self._rows[row].path)

    @pyqtSlot(str)
    def beginSearch(self, text):
        self._cancel_search()
        text = text.strip().casefold()
        if not text:
            return
        self._gen += 1
        gen = self._gen
        self._searching = True
        self._search_capped = False
        self.searchingChanged.emit()
        self._set_loading(True)
        self._all = []
        self._by_path = {}
        self._sel.clear()
        self._full_rebuild()
        cancel = threading.Event()
        self._search_cancel = cancel
        root = self._path
        hidden = self._hidden
        bridge = self._bridge

        def work():
            batch = []
            n = 0
            last = time.monotonic()
            stack = [root]
            while stack and not cancel.is_set() and n < 5000:
                d = stack.pop()
                try:
                    it = os.scandir(d)
                except OSError:
                    continue
                with it:
                    for de in it:
                        if cancel.is_set():
                            break
                        nm = de.name
                        if nm.startswith(".") and not hidden:
                            continue
                        try:
                            isdir = de.is_dir(follow_symlinks=False)
                        except OSError:
                            continue
                        if isdir:
                            stack.append(de.path)
                        if text in nm.casefold():
                            try:
                                st = de.stat(follow_symlinks=False)
                            except OSError:
                                continue
                            e = Entry()
                            e.name, e.path = nm, de.path
                            e.uri = fsutil.path_to_uri(de.path)
                            e.isDir = isdir
                            e.size = 0 if isdir else st.st_size
                            e.mtime, e.ctime, e.mode = int(st.st_mtime), int(st.st_ctime), st.st_mode
                            e.isLink = de.is_symlink()
                            e.hidden = nm.startswith(".") or nm.endswith("~")
                            e.ctype = "inode/directory" if isdir else (Gio.content_type_guess(nm, None)[0] or "application/octet-stream")
                            e.canWrite = os.access(de.path, os.W_OK)
                            e.nkey = natural_key(nm)
                            e.iconName = fsutil.folder_icon(de.path) if isdir else fsutil.icon_names(e.ctype)
                            e.thumbable = _thumbable(e.ctype, e.size)
                            e.subtitle = os.path.relpath(d, root) if d != root else ""
                            batch.append(e)
                            n += 1
                if batch and time.monotonic() - last > 0.12:
                    bridge.found.emit(gen, batch)
                    batch = []
                    last = time.monotonic()
            if batch and not cancel.is_set():
                bridge.found.emit(gen, batch)
            bridge.searchDone.emit(gen, n >= 5000)

        threading.Thread(target=work, daemon=True).start()

    def _on_found(self, gen, entries):
        if gen != self._gen or not self._searching:
            return
        self._all.extend(entries)
        for e in entries:
            self._by_path[e.path] = e
        self._incremental()

    def _on_search_done(self, gen, capped):
        if gen == self._gen:
            if capped != self._search_capped:
                self._search_capped = capped
                self.searchingChanged.emit()
            self._set_loading(False)
            self.listingReady.emit()

    def _cancel_search(self):
        if self._search_cancel:
            self._search_cancel.set()
            self._search_cancel = None
        if self._searching:
            self._searching = False
            self._search_capped = False
            self.searchingChanged.emit()
            self._set_loading(False)

    @pyqtSlot()
    def endSearch(self):
        if self._searching:
            self._cancel_search()
            self.setPath(self._path)

    @pyqtSlot(result=bool)
    def stopSearch(self):
        if self._searching and self._loading:
            if self._search_cancel:
                self._search_cancel.set()
            self._set_loading(False)
            return True
        return False

    def _emit_rows(self, rows, roles):
        if not rows:
            return
        if len(rows) > 400:
            self.dataChanged.emit(self.index(0), self.index(len(self._rows) - 1), roles)
            return
        for r in rows:
            ix = self.index(r)
            self.dataChanged.emit(ix, ix, roles)

    def _update_sel_stats(self):
        ents = [self._by_path[p] for p in self._sel if p in self._by_path]
        self._selCount = len(ents)
        self._selSize = sum(e.size for e in ents if not e.isDir)
        self.selectionChanged.emit()

    def _set_selection(self, newset):
        old = self._sel
        changed = []
        for p in old ^ newset:
            e = self._by_path.get(p)
            if e is not None:
                e.sel = p in newset
                if e.row >= 0:
                    changed.append(e.row)
        self._sel = newset
        self._emit_rows(changed, [int(R.selected)])
        self._update_sel_stats()

    @pyqtSlot(int, bool, bool)
    def click(self, row, ctrl, shift):
        if not 0 <= row < len(self._rows):
            return
        if self._single:
            ctrl = shift = False
        e = self._rows[row]
        if shift and self._anchor >= 0:
            a, b = sorted((self._anchor, row))
            rng = {self._rows[i].path for i in range(a, min(b, len(self._rows) - 1) + 1)}
            self._set_selection((self._sel | rng) if ctrl else rng)
        elif ctrl:
            s = set(self._sel)
            s.symmetric_difference_update({e.path})
            self._anchor = row
            self._set_selection(s)
        else:
            self._anchor = row
            self._set_selection({e.path})

    @pyqtSlot(list, bool)
    def setSelectionRows(self, rows, additive):
        s = {self._rows[int(r)].path for r in rows if 0 <= int(r) < len(self._rows)}
        if self._single:
            s = set(sorted(s)[:1])
        elif additive:
            s |= self._base
        self._set_selection(s)

    @pyqtSlot()
    def beginBand(self):
        self._base = set(self._sel)

    @pyqtSlot()
    def clearBase(self):
        self._base = set()

    _base = set()

    @pyqtSlot()
    def selectAll(self):
        if self._single:
            return
        self._set_selection({e.path for e in self._rows})

    @pyqtSlot()
    def clearSelection(self):
        if self._sel:
            self._set_selection(set())

    @pyqtSlot(list)
    def selectPaths(self, paths):
        s = {str(p) for p in paths} & set(self._by_path)
        self._set_selection(s)
        rows = [self._by_path[p].row for p in s if self._by_path[p].row >= 0]
        if rows:
            self._anchor = min(rows)
        self.revealRequested.emit(min(rows) if rows else -1)

    revealRequested = pyqtSignal(int)

    @pyqtSlot(int, result=bool)
    def isSelected(self, row):
        return 0 <= row < len(self._rows) and self._rows[row].sel

    @pyqtSlot(result=list)
    def selectedPaths(self):
        return [e.path for e in self._rows if e.sel]

    @pyqtSlot(result=list)
    def selectedUris(self):
        return [e.uri for e in self._rows if e.sel]

    @pyqtSlot(result=list)
    def selectedRows(self):
        return [e.row for e in self._rows if e.sel]

    def selected_entries(self):
        return [e for e in self._rows if e.sel]

    @pyqtSlot(str, int, result=int)
    def findPrefix(self, prefix, start):
        p = prefix.casefold()
        n = len(self._rows)
        if not n:
            return -1
        for k in range(n):
            i = (start + k) % n
            if self._rows[i].name.casefold().startswith(p):
                return i
        return -1

    @pyqtSlot(str, result=int)
    def rowOfPath(self, path):
        e = self._by_path.get(path)
        return e.row if e else -1

    @pyqtSlot(int, result="QVariantMap")
    def info(self, row):
        if not 0 <= row < len(self._rows):
            return {}
        e = self._rows[row]
        return {"name": e.name, "path": e.path, "uri": e.uri, "isDir": e.isDir, "ctype": e.ctype,
                "size": e.size, "orig": e.orig, "iconName": e.iconName, "thumb": e.thumb, "row": e.row,
                "canWrite": e.canWrite}

    def entry_for_path(self, path):
        return self._by_path.get(path)

    def set_cut(self, paths):
        old = self._cut
        self._cut = set(paths)
        rows = [self._by_path[p].row for p in (old ^ self._cut) if p in self._by_path and self._by_path[p].row >= 0]
        self._emit_rows(rows, [int(R.cut)])

    def has_name(self, name):
        return any(e.name == name for e in self._all)
