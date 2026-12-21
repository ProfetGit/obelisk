import json
import os
import shutil
import stat
import subprocess
import sys
import threading
import time

from PyQt6.QtCore import QMimeData, QObject, QProcess, QProcessEnvironment, Qt, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication

from . import fsutil, ops
from .fsutil import Gio, GLib, human_size, fmt_full_time
from .model import FolderModel
from .ops import OperationManager


class _Bridge(QObject):
    size = pyqtSignal(str, float, int, int, bool)


class Controller(QObject):
    pathChanged = pyqtSignal()
    historyChanged = pyqtSignal()
    statusChanged = pyqtSignal()
    navigated = pyqtSignal(int)
    renameRow = pyqtSignal(int)
    propsChanged = pyqtSignal()
    propertiesRequested = pyqtSignal(str)
    pickerChanged = pyqtSignal()
    filterIndexChanged = pyqtSignal()
    searchChanged = pyqtSignal()
    canPasteChanged = pyqtSignal()
    newWindowRequested = pyqtSignal(str)
    pickerResult = pyqtSignal(str)
    pickerCancelled = pyqtSignal()
    toast = pyqtSignal(str, bool)
    clipboardChanged = pyqtSignal()

    def __init__(self, cfg, places, thumbs, ops=None):
        super().__init__()
        self.cfg = cfg
        self._places = places
        self._model = FolderModel(thumbs)
        self._ops = ops or OperationManager()
        self._path = ""
        self._back = []
        self._fwd = []
        self._search = ""
        self._recursive = False
        self._rename_path = ""
        self._props = {}
        self._size_gen = 0
        self._bridge = _Bridge()
        self._bridge.size.connect(self._on_size)
        self._picker = ""
        self._multiple = False
        self._directory = False
        self._title = ""
        self._accept = ""
        self._filters = []
        self._filter_index = -1
        self._current_name = ""
        self._save_files = []
        self._free = ""
        self._pickers = set()
        m = self._model
        m.countChanged.connect(self._status)
        m.selectionChanged.connect(self._status)
        m.loadingChanged.connect(self._status)
        m.errorChanged.connect(self._status)
        m.searchingChanged.connect(self._status)
        m.revealRequested.connect(self._on_reveal)
        m.listingReady.connect(self._status)
        m.listingReady.connect(self._timing)
        self._ops.changed.connect(self._after_op)
        self._ops.toast.connect(self.toast)
        self._places.toast.connect(self.toast)
        cfg.prefsChanged.connect(self._apply_prefs)
        cb = QGuiApplication.clipboard()
        cb.dataChanged.connect(self._clipboard_changed)
        self._apply_prefs()

    def _timing(self):
        if os.environ.get("OBELISK_FILES_TIMING"):
            print(f"LISTED {self._model.count} {time.time():.3f}", file=sys.stderr, flush=True)

    def _apply_prefs(self):
        c = self.cfg
        self._model.setSort(c.sortKey, c.sortAsc, c.foldersFirst)
        self._model.setShowHidden(c.showHidden)

    def _after_op(self):
        self._model.refresh()
        self._places.updateTrash()
        self._places.rebuild()
        self._status()

    @pyqtProperty(QObject, constant=True)
    def model(self):
        return self._model

    @pyqtProperty(QObject, constant=True)
    def ops(self):
        return self._ops

    @pyqtProperty(QObject, constant=True)
    def places(self):
        return self._places

    @pyqtProperty(str, notify=pathChanged)
    def path(self):
        return self._path

    @pyqtProperty(bool, notify=pathChanged)
    def isTrash(self):
        return fsutil.is_trash(self._path)

    @pyqtProperty(str, notify=pathChanged)
    def windowTitle(self):
        if self._picker and self._title:
            return self._title
        return "Files — " + self.folderName

    @pyqtProperty(str, notify=pathChanged)
    def folderName(self):
        if fsutil.is_trash(self._path):
            return "Trash"
        if self._path == "/":
            return "/"
        if self._path == fsutil.HOME:
            return "Home"
        return os.path.basename(self._path.rstrip("/"))

    @pyqtProperty("QVariantList", notify=pathChanged)
    def crumbs(self):
        p = self._path
        if fsutil.is_trash(p):
            return [{"name": "Trash", "path": "trash:///"}]
        out = []
        home = fsutil.HOME
        if p == home or p.startswith(home + "/"):
            out.append({"name": "Home", "path": home})
            rest = p[len(home):].strip("/")
            acc = home
        else:
            out.append({"name": "/", "path": "/"})
            rest = p.strip("/")
            acc = ""
        for part in [x for x in rest.split("/") if x]:
            acc = acc + "/" + part
            out.append({"name": part, "path": acc})
        return out

    @pyqtProperty(bool, notify=historyChanged)
    def canBack(self):
        return bool(self._back)

    @pyqtProperty(bool, notify=historyChanged)
    def canForward(self):
        return bool(self._fwd)

    @pyqtProperty(bool, notify=pathChanged)
    def canUp(self):
        return fsutil.parent_of(self._path) is not None

    @pyqtProperty(str, notify=statusChanged)
    def statusText(self):
        m = self._model
        if self._model.error:
            return self._model.error
        if m.loading and not m.searching:
            return "Loading…"
        parts = []
        if m.searching or self._recursive:
            s = f"{m.count} result{'s' if m.count != 1 else ''}"
            if m.searchCapped:
                s += " (showing first 5,000)"
            if m.loading:
                s += " · searching…"
            parts.append(s)
        elif m.count != m.total:
            parts.append(f"{m.count} of {m.total} items")
        else:
            parts.append(f"{m.count} item{'s' if m.count != 1 else ''}")
        if m.selectedCount:
            s = f"{m.selectedCount} selected"
            if m.selectedSize:
                s += f" ({human_size(int(m.selectedSize))})"
            parts.append(s)
        if self._free:
            parts.append(self._free)
        return " · ".join(parts)

    def _update_free(self):
        if fsutil.is_trash(self._path):
            self._free = ""
            return
        try:
            self._free = human_size(shutil.disk_usage(self._path).free) + " free"
        except OSError:
            self._free = ""

    def _status(self):
        self.statusChanged.emit()

    @pyqtSlot(str)
    def navigate(self, target):
        self._go(target, +1, True)

    def _normalize(self, target):
        t = str(target).strip()
        if not t:
            return ""
        if t.startswith("file://"):
            t = fsutil.uri_to_path(t)
        if t.startswith("trash:"):
            return "trash:///"
        t = os.path.expanduser(t)
        if not os.path.isabs(t):
            t = os.path.join(self._path if self._path and not fsutil.is_trash(self._path) else fsutil.HOME, t)
        t = os.path.normpath(t)
        return t

    def _go(self, target, direction, record):
        p = self._normalize(target)
        if not p:
            return
        select = []
        if not fsutil.is_trash(p):
            if os.path.isfile(p) or (os.path.exists(p) and not os.path.isdir(p)):
                select = [p]
                p = os.path.dirname(p)
            if not os.path.isdir(p):
                self.toast.emit(f"“{os.path.basename(p)}” doesn't exist", False)
                return
            if not os.access(p, os.R_OK | os.X_OK):
                self.toast.emit("You don't have permission to open this folder", False)
                return
        if p == self._path and not select:
            return
        if record and self._path:
            self._back.append(self._path)
            self._fwd = []
        self._path = p
        self._search = ""
        self._recursive = False
        self.searchChanged.emit()
        self._model.setFilterText("")
        self._model.setPath(p)
        if select:
            self._model.selectAfterLoad(select)
        self._update_free()
        self.pathChanged.emit()
        self.historyChanged.emit()
        self.navigated.emit(direction)
        if self._picker:
            self.cfg.put("lastPickerFolder", p) if not fsutil.is_trash(p) else None

    @pyqtSlot()
    def back(self):
        if self._back:
            self._fwd.append(self._path)
            self._go(self._back.pop(), -1, False)

    @pyqtSlot()
    def forward(self):
        if self._fwd:
            self._back.append(self._path)
            self._go(self._fwd.pop(), +1, False)

    @pyqtSlot()
    def up(self):
        par = fsutil.parent_of(self._path)
        if par:
            old = self._path
            self._go(par, -1, True)
            self._model.selectAfterLoad([old])

    @pyqtSlot()
    def reload(self):
        self._update_free()
        self._model.refresh()
        self._places.rebuild()

    @pyqtSlot(str)
    def setSearch(self, text):
        self._search = text
        if self._recursive:
            self._recursive = False
            self._model.endSearch()
        self._model.setFilterText(text)
        self.searchChanged.emit()
        self._status()

    @pyqtSlot()
    def runRecursiveSearch(self):
        if not self._search.strip() or fsutil.is_trash(self._path):
            return
        self._recursive = True
        self._model.setFilterText("")
        self._model.beginSearch(self._search)
        self.searchChanged.emit()

    @pyqtSlot()
    def clearSearch(self):
        was = self._recursive
        self._search = ""
        self._recursive = False
        self._model.setFilterText("")
        if was:
            self._model.endSearch()
        self.searchChanged.emit()
        self._status()

    @pyqtProperty(str, notify=searchChanged)
    def searchText(self):
        return self._search

    @pyqtProperty(bool, notify=searchChanged)
    def recursiveSearch(self):
        return self._recursive

    @pyqtSlot(result=bool)
    def cancelSearchRun(self):
        return self._model.stopSearch()

    @pyqtSlot(str, result="QVariantMap")
    def complete(self, text):
        t = os.path.expanduser(text)
        if not t:
            return {"common": "", "items": []}
        d, _, prefix = t.rpartition("/")
        base = d if d else "/"
        items = []
        try:
            with os.scandir(base) as it:
                for de in it:
                    try:
                        if not de.is_dir():
                            continue
                    except OSError:
                        continue
                    if de.name.startswith(".") and not prefix.startswith("."):
                        continue
                    if de.name.casefold().startswith(prefix.casefold()):
                        items.append(de.name)
        except OSError:
            return {"common": text, "items": []}
        items.sort(key=str.casefold)
        common = os.path.commonprefix(items) if items else prefix
        if len(items) == 1:
            common = items[0] + "/"
        full = (d + "/" if d else "/") + common if d or t.startswith("/") else common
        return {"common": full, "items": items[:40], "dir": base}

    @pyqtSlot(int)
    def openRow(self, row):
        i = self._model.info(row)
        if not i:
            return
        if i["isDir"]:
            self.navigate(i["path"])
        elif self._picker == "open" and not self._directory:
            self.acceptPicker("", True)
        elif self._picker == "save" or self._picker == "save-files":
            self._pick_name(i["name"])
        elif self.isTrash:
            return
        else:
            self.launch(i["path"], i["ctype"])

    pickNameRequested = pyqtSignal(str)

    def _pick_name(self, name):
        self.pickNameRequested.emit(name)

    @pyqtSlot()
    def openSelected(self):
        ents = self._model.selected_entries()
        if not ents:
            return
        if len(ents) == 1:
            self.openRow(ents[0].row)
            return
        if self._picker:
            if self._picker == "open":
                self.acceptPicker("", True)
            return
        dirs = [e for e in ents if e.isDir]
        for e in ents:
            if not e.isDir:
                self.launch(e.path, e.ctype)
        for e in dirs:
            self.newWindowRequested.emit(e.path)

    @pyqtSlot(str, str)
    def launch(self, path, ctype=""):
        ct = ctype or Gio.content_type_guess(path, None)[0]
        uri = fsutil.path_to_uri(path)
        try:
            app = Gio.AppInfo.get_default_for_type(ct, False)
            if app is not None:
                app.launch_uris([uri], None)
                return
        except GLib.Error:
            pass
        try:
            subprocess.Popen(["xdg-open", path], start_new_session=True, stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL)
        except OSError as ex:
            self.toast.emit(f"Couldn't open: {ex.strerror}", False)

    @staticmethod
    def _icon_str(app):
        ic = app.get_icon()
        if ic is None:
            return "application-x-executable"
        if isinstance(ic, Gio.ThemedIcon):
            return ",".join(ic.get_names())
        try:
            return ic.get_file().get_path() or ""
        except Exception:
            return ""

    @pyqtSlot(str, result="QVariantList")
    def appsFor(self, path):
        ct = "inode/directory" if os.path.isdir(path) else (Gio.content_type_guess(path, None)[0] or "")
        try:
            apps = Gio.AppInfo.get_all_for_type(ct)
            default = Gio.AppInfo.get_default_for_type(ct, False)
        except GLib.Error:
            return []
        out = []
        for a in apps:
            if not a.should_show():
                continue
            out.append({"id": a.get_id(), "name": a.get_display_name(), "icon": self._icon_str(a),
                        "isDefault": bool(default and default.get_id() == a.get_id())})
        out.sort(key=lambda x: (not x["isDefault"], x["name"].casefold()))
        return out

    @pyqtSlot(str, str)
    def openWith(self, path, app_id):
        for a in Gio.AppInfo.get_all():
            if a.get_id() == app_id:
                try:
                    a.launch_uris([fsutil.path_to_uri(path)], None)
                except GLib.Error as ex:
                    self.toast.emit(f"Couldn't open: {ex.message}", False)
                return

    @pyqtSlot(str, str)
    def setDefaultApp(self, path, app_id):
        ct = "inode/directory" if os.path.isdir(path) else Gio.content_type_guess(path, None)[0]
        for a in Gio.AppInfo.get_all():
            if a.get_id() == app_id:
                try:
                    a.set_as_default_for_type(ct)
                    self.toast.emit(f"{a.get_display_name()} is now the default for this type", False)
                except GLib.Error as ex:
                    self.toast.emit(f"Couldn't set default: {ex.message}", False)
                if self._props.get("path") == path:
                    self._fill_default(path)
                return

    @pyqtSlot(str)
    def terminalHere(self, d):
        if fsutil.is_trash(d):
            d = fsutil.HOME
        for cmd in (["kitty", "--directory", d], ["konsole", "--workdir", d]):
            if shutil.which(cmd[0]):
                subprocess.Popen(cmd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                return
        self.toast.emit("No terminal found", False)

    @pyqtSlot()
    def newWindow(self):
        if self._picker:
            return
        self.newWindowRequested.emit(self._path if not self.isTrash else fsutil.HOME)

    @pyqtSlot(str)
    def newWindowAt(self, path):
        if not self._picker:
            self.newWindowRequested.emit(path)

    def _selected_paths(self):
        return self._model.selectedPaths()

    def _clip_set(self, paths, cut):
        if not paths:
            return
        md = QMimeData()
        urls = [QUrl.fromLocalFile(p) for p in paths]
        md.setUrls(urls)
        md.setText("\n".join(paths))
        enc = "\n".join(bytes(u.toEncoded()).decode() for u in urls)
        md.setData("x-special/gnome-copied-files", (("cut" if cut else "copy") + "\n" + enc).encode())
        md.setData("application/x-kde-cutselection", b"1" if cut else b"0")
        QGuiApplication.clipboard().setMimeData(md)
        self.toast.emit(("Cut " if cut else "Copied ") + (f"“{os.path.basename(paths[0])}”" if len(paths) == 1 else f"{len(paths)} items"), False)

    @staticmethod
    def clipboard_info():
        md = QGuiApplication.clipboard().mimeData()
        if md is None:
            return "", []
        action = "copy"
        paths = []
        if md.hasFormat("x-special/gnome-copied-files"):
            lines = bytes(md.data("x-special/gnome-copied-files")).decode(errors="replace").splitlines()
            if lines:
                action = lines[0].strip() if lines[0].strip() in ("cut", "copy") else "copy"
                paths = [fsutil.uri_to_path(u.strip()) for u in lines[1:] if u.strip().startswith("file://")]
        if not paths and md.hasUrls():
            paths = [u.toLocalFile() for u in md.urls() if u.isLocalFile()]
            if md.hasFormat("application/x-kde-cutselection") and bytes(md.data("application/x-kde-cutselection")).strip() == b"1":
                action = "cut"
        return action, [p for p in paths if p]

    def _clipboard_changed(self):
        action, paths = self.clipboard_info()
        self._model.set_cut(paths if action == "cut" else [])
        self.canPasteChanged.emit()

    @pyqtProperty(bool, notify=canPasteChanged)
    def canPaste(self):
        return bool(self.clipboard_info()[1]) and not self.isTrash

    @pyqtSlot()
    def copySelection(self):
        self._clip_set(self._selected_paths(), False)

    @pyqtSlot()
    def cutSelection(self):
        if self.isTrash:
            return
        self._clip_set(self._selected_paths(), True)

    @pyqtSlot()
    def paste(self):
        self.pasteInto(self._path)

    @pyqtSlot(str)
    def pasteInto(self, dest):
        if fsutil.is_trash(dest):
            return
        action, paths = self.clipboard_info()
        paths = [p for p in paths if os.path.lexists(p)]
        if not paths:
            return
        if action == "cut":
            handler = []

            def on_toast(text, undoable):
                self._ops.toast.disconnect(handler[0])
                # Only clear the cut clipboard once the move actually went
                # through — a failed or cancelled paste (e.g. a read-only
                # destination) should leave the cut selection in place so
                # the user can retry it.
                if not text.startswith("Couldn't") and text != "Cancelled":
                    QGuiApplication.clipboard().clear()

            handler.append(on_toast)
            self._ops.toast.connect(on_toast)
            self._ops.move(paths, dest)
        else:
            self._ops.copy(paths, dest)

    @pyqtSlot()
    def trashSelection(self):
        p = self._selected_paths()
        if p and not self.isTrash:
            self._ops.trash(p)

    @pyqtSlot()
    def deleteSelection(self):
        p = self._selected_paths()
        if p:
            self._ops.deletePermanently(p)

    @pyqtSlot()
    def extractSelected(self):
        p = self._selected_paths()
        if p and not self.isTrash:
            self._ops.extract(p)

    @pyqtSlot()
    def extractSelectedTo(self):
        paths = [p for p in self._selected_paths() if ops.archive_info(p)[1] is not None]
        if not paths or self.isTrash:
            return
        app_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        proc = QProcess(self)
        env = QProcessEnvironment.systemEnvironment()
        existing = env.value("PYTHONPATH")
        env.insert("PYTHONPATH", app_dir + (os.pathsep + existing if existing else ""))
        proc.setProcessEnvironment(env)
        proc.setProgram(sys.executable)
        proc.setArguments(["-m", "obelisk_files", "--pick", "open", "--directory",
                            "--title", "Extract to…", "--accept-label", "Extract", self._path])
        buf = bytearray()

        def on_ready():
            buf.extend(bytes(proc.readAllStandardOutput()))

        def on_done(code, _status):
            self._pickers.discard(proc)
            if code != 0:
                return
            lines = bytes(buf).decode(errors="replace").strip().splitlines()
            if not lines:
                return
            try:
                res = json.loads(lines[-1])
            except ValueError:
                return
            uris = res.get("uris") or []
            dest = fsutil.uri_to_path(uris[0]) if uris else ""
            if dest:
                self._ops.extractTo(paths, dest)

        proc.readyReadStandardOutput.connect(on_ready)
        proc.finished.connect(on_done)
        self._pickers.add(proc)
        proc.start()

    @pyqtSlot(str, result=bool)
    def isArchive(self, path):
        return ops.archive_info(path)[1] is not None

    @pyqtSlot()
    def restoreSelection(self):
        p = self._selected_paths()
        if p and self.isTrash:
            self._ops.restore(p)

    @pyqtSlot()
    def emptyTrash(self):
        self._ops.emptyTrash()

    @pyqtSlot(bool)
    def newItem(self, folder):
        if self.isTrash or not os.access(self._path, os.W_OK):
            self.toast.emit("Can't create items here", False)
            return
        p = self._ops.create(self._path, "New folder" if folder else "New file", folder)
        if p:
            self._rename_path = p
            self._model.selectAfterLoad([p])
            self._model.refresh()

    @pyqtSlot(int, str)
    def renameTo(self, row, new):
        i = self._model.info(row)
        if not i:
            return
        err = self._ops.rename(i["path"], new)
        if err:
            self.toast.emit(err, False)
        else:
            self._rename_path = ""
            self._model.selectAfterLoad([os.path.join(os.path.dirname(i["path"]), new.strip())])
            self._model.refresh()

    def _on_reveal(self, row):
        if row >= 0 and self._rename_path:
            i = self._model.info(row)
            if i and i["path"] == self._rename_path:
                self._rename_path = ""
                self.renameRow.emit(row)

    @pyqtSlot(result=bool)
    def undo(self):
        if self._ops.canUndo:
            self._ops.undo()
            return True
        return False

    @pyqtSlot()
    def copyPathToClipboard(self):
        p = self._selected_paths() or [self._path]
        QGuiApplication.clipboard().setText("\n".join(p))
        self.toast.emit("Path copied", False)

    @pyqtSlot(str)
    def addBookmark(self, path):
        self._places.addBookmark(path)
        self.toast.emit(f"Added “{os.path.basename(path)}” to the sidebar", False)

    @pyqtSlot(list)
    def addBookmarkUrls(self, urls):
        for u in urls:
            s = u.toString() if hasattr(u, "toString") else str(u)
            p = fsutil.uri_to_path(s) if s.startswith("file://") else ""
            if p and os.path.isdir(p):
                self._places.addBookmark(p)

    @pyqtSlot(list, str, int)
    def dropUrls(self, urls, dest, action):
        paths = []
        for u in urls:
            s = u.toString() if hasattr(u, "toString") else str(u)
            if s.startswith("file://"):
                paths.append(fsutil.uri_to_path(s))
        paths = [p for p in paths if os.path.lexists(p)]
        if not paths:
            return
        if fsutil.is_trash(dest):
            self._ops.trash(paths)
            return
        if not os.path.isdir(dest):
            return
        mods = QGuiApplication.queryKeyboardModifiers()
        if action == 1 or mods & Qt.KeyboardModifier.ControlModifier:
            self._ops.copy(paths, dest)
        elif mods & Qt.KeyboardModifier.ShiftModifier or all(fsutil.same_device(p, dest) for p in paths):
            self._ops.move(paths, dest)
        else:
            self._ops.copy(paths, dest)

    @pyqtSlot(result=str)
    def dragUriList(self):
        return "".join(u + "\r\n" for u in self._model.selectedUris())

    @pyqtSlot()
    def firstFrame(self):
        if os.environ.get("OBELISK_FILES_TIMING"):
            print(f"FIRSTFRAME {time.time():.3f}", file=sys.stderr, flush=True)

    @pyqtSlot(str, result=str)
    def dirOf(self, p):
        return os.path.dirname(p)

    @pyqtSlot(str, result=bool)
    def isDir(self, p):
        return os.path.isdir(p)

    @pyqtSlot(str, result=str)
    def uriOf(self, p):
        return fsutil.path_to_uri(p)

    @pyqtSlot(str, result=bool)
    def existsHere(self, name):
        return os.path.lexists(os.path.join(self._path, name))

    @pyqtSlot(str, result=int)
    def stemLength(self, name):
        return fsutil.stem_len(name)

    @pyqtProperty("QVariantMap", notify=propsChanged)
    def props(self):
        return self._props

    @pyqtSlot(str)
    def showProperties(self, path):
        if not path:
            sel = self._selected_paths()
            path = sel[0] if sel else self._path
        self._size_gen += 1
        gen = self._size_gen
        if fsutil.is_trash(path):
            path = fsutil.TRASH_FILES
            os.makedirs(path, exist_ok=True)
        try:
            st = os.stat(path)
            lst = os.lstat(path)
        except OSError as ex:
            self.toast.emit(ex.strerror or "Can't read properties", False)
            return
        isdir = stat.S_ISDIR(st.st_mode)
        ct = "inode/directory" if isdir else (Gio.content_type_guess(path, None)[0] or "application/octet-stream")
        e = self._model.entry_for_path(path)
        created = 0
        try:
            inf = Gio.File.new_for_path(path).query_info("time::created,standard::symlink-target", 0, None)
            created = inf.get_attribute_uint64("time::created")
        except GLib.Error:
            pass
        mode = st.st_mode
        perm = "".join(("r" if mode & b else "-") + ("w" if mode & (b >> 1) else "-") + ("x" if mode & (b >> 2) else "-")
                       for b in (0o400, 0o040, 0o004))
        try:
            import pwd
            import grp
            owner = f"{pwd.getpwuid(st.st_uid).pw_name}:{grp.getgrgid(st.st_gid).gr_name}"
        except Exception:
            owner = ""
        preview = ""
        if ct.startswith("image/"):
            preview = "file://" + path
        elif e is not None and e.thumb:
            preview = e.thumb
        name = e.name if e is not None else (os.path.basename(path.rstrip("/")) or "/")
        self._props = {
            "path": path, "name": name, "type": fsutil.type_text(ct, isdir), "mime": ct,
            "location": os.path.dirname(path.rstrip("/")) or "/", "isDir": isdir,
            "size": "Calculating…" if isdir else f"{human_size(st.st_size)} ({st.st_size:,} bytes)",
            "modified": fmt_full_time(int(st.st_mtime)), "created": fmt_full_time(created) if created else "",
            "perm": f"{perm}  ({oct(mode & 0o777)[2:]})", "owner": owner,
            "iconName": e.iconName if e is not None else (fsutil.folder_icon(path) if isdir else fsutil.icon_names(ct)),
            "preview": preview, "link": os.path.islink(path),
            "defaultApp": "", "defaultIcon": "", "apps": [],
        }
        self._fill_default(path, emit=False)
        self.propsChanged.emit()
        if isdir:
            def work():
                total, files, dirs, last = 0, 0, 0, time.monotonic()
                stack = [path]
                while stack:
                    if gen != self._size_gen:
                        return
                    d = stack.pop()
                    try:
                        with os.scandir(d) as it:
                            for de in it:
                                try:
                                    if de.is_dir(follow_symlinks=False):
                                        dirs += 1
                                        stack.append(de.path)
                                    else:
                                        files += 1
                                        total += de.stat(follow_symlinks=False).st_size
                                except OSError:
                                    pass
                    except OSError:
                        pass
                    if time.monotonic() - last > 0.1:
                        last = time.monotonic()
                        self._bridge.size.emit(path, float(total), files, dirs, False)
                self._bridge.size.emit(path, float(total), files, dirs, True)
            threading.Thread(target=work, daemon=True).start()

    def _fill_default(self, path, emit=True):
        apps = self.appsFor(path)
        d = next((a for a in apps if a["isDefault"]), None)
        p = dict(self._props)
        p["apps"] = apps
        p["defaultApp"] = d["name"] if d else "None"
        p["defaultIcon"] = d["icon"] if d else ""
        self._props = p
        if emit:
            self.propsChanged.emit()

    def _on_size(self, path, total, files, dirs, done):
        if self._props.get("path") != path:
            return
        p = dict(self._props)
        txt = f"{human_size(int(total))} · {files:,} file{'s' if files != 1 else ''}, {dirs:,} folder{'s' if dirs != 1 else ''}"
        p["size"] = txt if done else txt + " …"
        self._props = p
        self.propsChanged.emit()

    @pyqtSlot()
    def closeProperties(self):
        self._size_gen += 1

    def configure_picker(self, mode, multiple, directory, title, accept_label, filters, current_filter, current_name, files):
        self._picker = mode
        self._multiple = multiple
        self._directory = directory
        self._title = title
        self._accept = accept_label
        self._filters = filters or []
        self._current_name = current_name
        self._save_files = files or []
        idx = -1
        if self._filters:
            idx = 0
            if current_filter:
                for i, f in enumerate(self._filters):
                    if f[0] == current_filter[0] and [list(x) for x in f[1]] == [list(x) for x in current_filter[1]]:
                        idx = i
                        break
                else:
                    self._filters.append(current_filter)
                    idx = len(self._filters) - 1
        self._filter_index = idx
        self._model.setSingleSelect(mode != "save-files" and not multiple)
        self._model.setDirsOnly(mode == "open" and directory)
        self._apply_filter()
        self.pickerChanged.emit()
        self.pathChanged.emit()

    def _apply_filter(self):
        if 0 <= self._filter_index < len(self._filters):
            self._model.setTypeFilter(self._filters[self._filter_index][1])
        else:
            self._model.setTypeFilter([])

    @pyqtProperty(str, notify=pickerChanged)
    def pickerMode(self):
        return self._picker

    @pyqtProperty(bool, notify=pickerChanged)
    def pickerMultiple(self):
        return self._multiple

    @pyqtProperty(bool, notify=pickerChanged)
    def pickerDirectory(self):
        return self._directory

    @pyqtProperty(str, notify=pickerChanged)
    def acceptLabel(self):
        if self._accept:
            return self._accept
        if self._picker == "open":
            return "Select folder" if self._directory else "Open"
        return "Save"

    @pyqtProperty(str, notify=pickerChanged)
    def currentName(self):
        return self._current_name

    @pyqtProperty("QStringList", notify=pickerChanged)
    def saveFiles(self):
        return [str(x) for x in self._save_files]

    @pyqtProperty("QStringList", notify=pickerChanged)
    def filterNames(self):
        return [str(f[0]) for f in self._filters]

    @pyqtProperty(int, notify=filterIndexChanged)
    def filterIndex(self):
        return self._filter_index

    @filterIndex.setter
    def filterIndex(self, i):
        if i != self._filter_index and 0 <= i < len(self._filters):
            self._filter_index = i
            self._apply_filter()
            self.filterIndexChanged.emit()

    @pyqtSlot(str, bool, result=str)
    def acceptPicker(self, name, confirmed):
        mode = self._picker
        cur_filter = self._filters[self._filter_index] if 0 <= self._filter_index < len(self._filters) else None
        uris = []
        if mode == "open":
            ents = self._model.selected_entries()
            if self._directory:
                dirs = [e for e in ents if e.isDir]
                if not dirs and not self.isTrash:
                    uris = [fsutil.path_to_uri(self._path)]
                else:
                    uris = [e.uri for e in dirs]
                    if not self._multiple:
                        uris = uris[:1]
            else:
                files = [e for e in ents if not e.isDir]
                if not files:
                    return "none"
                uris = [e.uri for e in files]
                if not self._multiple:
                    uris = uris[:1]
        elif mode == "save":
            n = name.strip()
            if not n or "/" in n or n in (".", ".."):
                return "invalid"
            target = os.path.join(self._path, n)
            if os.path.isdir(target):
                self.navigate(target)
                return "navigated"
            if os.path.lexists(target) and not confirmed:
                return "exists"
            uris = [fsutil.path_to_uri(target)]
        elif mode == "save-files":
            names = [str(x) for x in self._save_files]
            if not names or self.isTrash:
                return "none"
            if any(os.path.lexists(os.path.join(self._path, x)) for x in names) and not confirmed:
                return "exists"
            uris = [fsutil.path_to_uri(os.path.join(self._path, x)) for x in names]
        if not uris:
            return "none"
        if mode == "open":
            self.cfg.put("lastPickerFolder", self._path) if not self.isTrash else None
        res = {"uris": uris, "current_filter": ([cur_filter[0], [list(x) for x in cur_filter[1]]] if cur_filter else None)}
        self.pickerResult.emit(json.dumps(res))
        return "ok"

    @pyqtSlot()
    def cancelPicker(self):
        self.pickerCancelled.emit()

    @pyqtSlot(result=str)
    def selectedFileName(self):
        ents = self._model.selected_entries()
        return ents[0].name if len(ents) == 1 and not ents[0].isDir else ""

    @pyqtSlot(result=str)
    def pickerSummary(self):
        ents = self._model.selected_entries()
        if not ents:
            return ""
        if len(ents) == 1:
            return ents[0].name
        return f"{len(ents)} items selected"
