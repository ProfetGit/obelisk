import os
import shutil

from PyQt6.QtCore import QAbstractListModel, QModelIndex, Qt, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from . import fsutil
from .fsutil import Gio, GLib
from .ops import trash_count

ROLES = ["kind", "label", "path", "glyph", "usage", "eject", "count", "mountId"]


class PlacesModel(QAbstractListModel):
    trashCountChanged = pyqtSignal()
    bookmarksChanged = pyqtSignal()
    toast = pyqtSignal(str, bool)

    def __init__(self, cfg):
        super().__init__()
        self._cfg = cfg
        self._rows = []
        self._trash = 0
        self._vm = Gio.VolumeMonitor.get()
        for sig in ("mount-added", "mount-removed", "mount-changed", "volume-added", "volume-removed", "drive-changed"):
            self._vm.connect(sig, lambda *a: self._soon.start())
        self._soon = QTimer(self)
        self._soon.setSingleShot(True)
        self._soon.setInterval(150)
        self._soon.timeout.connect(self.rebuild)
        self._pump = QTimer(self)
        self._pump.setInterval(250)
        self._ctx = GLib.MainContext.default()
        self._pump.timeout.connect(self._iterate)
        self._pump.start()
        self._slow = QTimer(self)
        self._slow.setInterval(8000)
        self._slow.timeout.connect(self.rebuild)
        self._slow.start()
        self._mounts = {}
        self.rebuild()

    def _iterate(self):
        n = 0
        while self._ctx.pending() and n < 20:
            self._ctx.iteration(False)
            n += 1

    def roleNames(self):
        return {int(Qt.ItemDataRole.UserRole) + 1 + i: r.encode() for i, r in enumerate(ROLES)}

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self._rows)

    def data(self, index, role=Qt.ItemDataRole.DisplayRole):
        if not index.isValid():
            return None
        r = self._rows[index.row()]
        i = role - int(Qt.ItemDataRole.UserRole) - 1
        if 0 <= i < len(ROLES):
            k = ROLES[i]
            return r.get(k, {"usage": 0.0, "eject": False, "count": 0}.get(k, ""))
        return None

    @pyqtProperty(int, notify=trashCountChanged)
    def trashCount(self):
        return self._trash

    @staticmethod
    def _usage(path):
        try:
            u = shutil.disk_usage(path)
            return u.used / u.total if u.total else 0
        except OSError:
            return 0

    def _build(self):
        rows = []
        home = fsutil.HOME
        glyphs = {"Home": "home", "Desktop": "monitor", "Documents": "file", "Downloads": "download",
                  "Music": "music", "Pictures": "image", "Videos": "video"}
        rows.append({"kind": "header", "label": "Places"})
        rows.append({"kind": "place", "label": "Home", "path": home, "glyph": "home"})
        D = GLib.UserDirectory
        for label, d in (("Desktop", D.DIRECTORY_DESKTOP), ("Documents", D.DIRECTORY_DOCUMENTS),
                         ("Downloads", D.DIRECTORY_DOWNLOAD), ("Music", D.DIRECTORY_MUSIC),
                         ("Pictures", D.DIRECTORY_PICTURES), ("Videos", D.DIRECTORY_VIDEOS)):
            p = GLib.get_user_special_dir(d)
            if p and os.path.isdir(p) and p != home:
                rows.append({"kind": "place", "label": label, "path": p, "glyph": glyphs[label]})
        rows.append({"kind": "header", "label": "Drives"})
        rows.append({"kind": "drive", "label": "System", "path": "/", "glyph": "drive", "usage": self._usage("/"),
                     "eject": False})
        root_dev = ""
        seen = {"/"}
        mounts = {}
        for m in self._vm.get_mounts():
            try:
                root = m.get_root().get_path()
            except Exception:
                root = None
            if not root or root in seen or m.is_shadowed():
                continue
            if root.startswith(("/boot", "/home", "/var", "/usr", "/etc", "/run/user", "/snap")) and \
                    not root.startswith(("/run/media", "/media")):
                continue
            seen.add(root)
            drive = m.get_drive()
            can_eject = bool((drive and (drive.can_eject() or drive.is_removable())) or m.can_eject()
                             or root.startswith(("/run/media", "/media")))
            mid = str(id(m))
            mounts[root] = m
            rows.append({"kind": "drive", "label": m.get_name() or os.path.basename(root), "path": root,
                         "glyph": "usb" if can_eject else "drive",
                         "usage": self._usage(root), "eject": can_eject, "mountId": root})
        self._mounts = mounts
        bms = [b for b in self._cfg.bookmarks if os.path.isdir(b)]
        if bms:
            rows.append({"kind": "header", "label": "Bookmarks"})
            for b in bms:
                rows.append({"kind": "bookmark", "label": os.path.basename(b.rstrip("/")) or b, "path": b,
                             "glyph": "folder"})
        return rows

    @pyqtSlot()
    def rebuild(self):
        rows = self._build()
        if [(r["kind"], r.get("path"), r.get("label"), round(r.get("usage", 0), 3)) for r in rows] != \
                [(r["kind"], r.get("path"), r.get("label"), round(r.get("usage", 0), 3)) for r in self._rows]:
            self.beginResetModel()
            self._rows = rows
            self.endResetModel()
            self.bookmarksChanged.emit()
        self.updateTrash()

    @pyqtSlot()
    def updateTrash(self):
        n = trash_count()
        if n != self._trash:
            self._trash = n
            self.trashCountChanged.emit()

    @pyqtSlot(result=str)
    def homePath(self):
        return fsutil.HOME

    @pyqtSlot(str)
    def addBookmark(self, path):
        path = path.rstrip("/") or "/"
        if not os.path.isdir(path):
            return
        b = self._cfg.bookmarks
        if path not in b and path not in [r.get("path") for r in self._rows if r["kind"] != "bookmark"]:
            b.append(path)
            self._cfg.set_bookmarks(b)
            self.rebuild()

    @pyqtSlot(str)
    def removeBookmark(self, path):
        b = [x for x in self._cfg.bookmarks if x != path]
        self._cfg.set_bookmarks(b)
        self.rebuild()

    @pyqtSlot(str, result=bool)
    def isBookmarked(self, path):
        return path.rstrip("/") in self._cfg.bookmarks

    @pyqtSlot(str)
    def eject(self, root):
        m = self._mounts.get(root)
        if not m:
            return
        name = m.get_name() or os.path.basename(root.rstrip("/")) or root
        op = Gio.MountOperation()
        drive = m.get_drive()

        def done(obj, res, kind):
            try:
                getattr(obj, kind)(res)
                self.toast.emit(f"“{name}” is safe to remove", False)
            except GLib.Error as ex:
                self.toast.emit(f"Couldn't eject “{name}”: {ex.message}", False)
            self._soon.start()

        if drive is not None and drive.can_eject():
            drive.eject_with_operation(Gio.MountUnmountFlags.NONE, op, None, done, "eject_with_operation_finish")
        elif m.can_eject():
            m.eject_with_operation(Gio.MountUnmountFlags.NONE, op, None, done, "eject_with_operation_finish")
        else:
            m.unmount_with_operation(Gio.MountUnmountFlags.NONE, op, None, done, "unmount_with_operation_finish")
