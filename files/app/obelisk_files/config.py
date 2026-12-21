import json
import os

from PyQt6.QtCore import QObject, QFileSystemWatcher, QTimer, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QColor

CFG_DIR = os.environ.get("OBELISK_CONFIG_DIR") or os.path.expanduser("~/.config/obelisk")
FILES_JSON = os.environ.get("OBELISK_FILES_CONFIG") or os.path.join(CFG_DIR, "files.json")
COLORS_JSON = os.path.join(CFG_DIR, "colors.json")
SETTINGS_JSON = os.path.join(CFG_DIR, "settings.json")

DEFAULTS = {
    "viewMode": "grid",
    "iconSize": 96,
    "sortKey": "name",
    "sortAsc": True,
    "foldersFirst": True,
    "showHidden": False,
    "windowW": 1100,
    "windowH": 720,
    "lastPickerFolder": "",
    "bookmarks": [],
    "nameColW": 380,
    "sizeColW": 90,
    "modifiedColW": 150,
}


def _read(path):
    try:
        with open(path) as f:
            return json.load(f)
    except Exception:
        return {}


class Config(QObject):
    accentChanged = pyqtSignal()
    animSpeedChanged = pyqtSignal()
    prefsChanged = pyqtSignal()

    def __init__(self):
        super().__init__()
        self._accent = QColor("#9aa0ad")
        self._accentText = QColor("#0e0e10")
        self._speed = 1.0
        self._d = dict(DEFAULTS)
        self._d.update(_read(FILES_JSON))
        self._save_timer = QTimer(self)
        self._save_timer.setSingleShot(True)
        self._save_timer.setInterval(400)
        self._save_timer.timeout.connect(self._flush)
        self._load_theme()
        self._watch = QFileSystemWatcher(self)
        self._watch.addPath(CFG_DIR) if os.path.isdir(CFG_DIR) else None
        for p in (COLORS_JSON, SETTINGS_JSON):
            if os.path.exists(p):
                self._watch.addPath(p)
        self._watch.fileChanged.connect(self._theme_changed)
        self._watch.directoryChanged.connect(self._theme_changed)
        self._debounce = QTimer(self)
        self._debounce.setSingleShot(True)
        self._debounce.setInterval(80)
        self._debounce.timeout.connect(self._load_theme)

    def _theme_changed(self, *_):
        for p in (COLORS_JSON, SETTINGS_JSON):
            if os.path.exists(p) and p not in self._watch.files():
                self._watch.addPath(p)
        self._debounce.start()

    def _load_theme(self):
        c = _read(COLORS_JSON)
        a = QColor(c.get("accent", "#9aa0ad"))
        at = QColor(c.get("accentText", "#0e0e10"))
        if a.isValid() and a != self._accent:
            self._accent = a
            self.accentChanged.emit()
        if at.isValid() and at != self._accentText:
            self._accentText = at
            self.accentChanged.emit()
        try:
            sp = float(_read(SETTINGS_JSON).get("animSpeed", 1))
        except (TypeError, ValueError):
            sp = 1.0
        if sp != self._speed:
            self._speed = sp
            self.animSpeedChanged.emit()

    @pyqtProperty(QColor, notify=accentChanged)
    def accent(self):
        return self._accent

    @pyqtProperty(QColor, notify=accentChanged)
    def accentText(self):
        return self._accentText

    @pyqtProperty(float, notify=animSpeedChanged)
    def animSpeed(self):
        return self._speed

    def get(self, key):
        return self._d.get(key, DEFAULTS.get(key))

    def put(self, key, value):
        if self._d.get(key) == value:
            return
        self._d[key] = value
        self.prefsChanged.emit()
        self._save_timer.start()

    def _flush(self):
        data = _read(FILES_JSON)
        data.update(self._d)
        try:
            os.makedirs(os.path.dirname(FILES_JSON), exist_ok=True)
            tmp = FILES_JSON + ".tmp"
            with open(tmp, "w") as f:
                json.dump(data, f, indent=2)
            os.replace(tmp, FILES_JSON)
        except OSError:
            pass

    def flush(self):
        self._flush()

    @pyqtProperty(str, notify=prefsChanged)
    def viewMode(self):
        return self.get("viewMode")

    @viewMode.setter
    def viewMode(self, v):
        self.put("viewMode", v)

    @pyqtProperty(int, notify=prefsChanged)
    def iconSize(self):
        return int(self.get("iconSize"))

    @iconSize.setter
    def iconSize(self, v):
        self.put("iconSize", max(64, min(192, int(v))))

    @pyqtProperty(str, notify=prefsChanged)
    def sortKey(self):
        return self.get("sortKey")

    @sortKey.setter
    def sortKey(self, v):
        self.put("sortKey", v)

    @pyqtProperty(bool, notify=prefsChanged)
    def sortAsc(self):
        return bool(self.get("sortAsc"))

    @sortAsc.setter
    def sortAsc(self, v):
        self.put("sortAsc", bool(v))

    @pyqtProperty(bool, notify=prefsChanged)
    def foldersFirst(self):
        return bool(self.get("foldersFirst"))

    @foldersFirst.setter
    def foldersFirst(self, v):
        self.put("foldersFirst", bool(v))

    @pyqtProperty(bool, notify=prefsChanged)
    def showHidden(self):
        return bool(self.get("showHidden"))

    @showHidden.setter
    def showHidden(self, v):
        self.put("showHidden", bool(v))

    @pyqtProperty(int, notify=prefsChanged)
    def nameColW(self):
        return int(self.get("nameColW"))

    @nameColW.setter
    def nameColW(self, v):
        self.put("nameColW", max(160, int(v)))

    @pyqtProperty(int, notify=prefsChanged)
    def sizeColW(self):
        return int(self.get("sizeColW"))

    @sizeColW.setter
    def sizeColW(self, v):
        self.put("sizeColW", max(50, int(v)))

    @pyqtProperty(int, notify=prefsChanged)
    def modifiedColW(self):
        return int(self.get("modifiedColW"))

    @modifiedColW.setter
    def modifiedColW(self, v):
        self.put("modifiedColW", max(60, int(v)))

    @pyqtProperty(int, constant=True)
    def windowW(self):
        return int(self.get("windowW"))

    @pyqtProperty(int, constant=True)
    def windowH(self):
        return int(self.get("windowH"))

    @pyqtSlot(int, int)
    def saveWindowSize(self, w, h):
        self._d["windowW"] = w
        self._d["windowH"] = h
        self._save_timer.start()

    @property
    def bookmarks(self):
        return list(self._d.get("bookmarks") or [])

    def set_bookmarks(self, lst):
        self.put("bookmarks", list(lst))
