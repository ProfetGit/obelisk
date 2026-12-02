import hashlib
import os
import subprocess
import tempfile
import threading
from collections import deque

from PyQt6.QtCore import QObject, Qt, pyqtSignal
from PyQt6.QtGui import QImage, QImageReader

from .fsutil import path_to_uri

CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "thumbnails")
NEW = int(os.environ.get("OBELISK_FILES_THUMB_WORKERS", "3"))


def _cache_file(uri, sub):
    return os.path.join(CACHE, sub, hashlib.md5(uri.encode()).hexdigest() + ".png")


def _valid(file, mtime):
    if not os.path.isfile(file):
        return False
    r = QImageReader(file)
    img = r.size()
    if not img.isValid():
        return False
    m = r.text("Thumb::MTime")
    return not m or m == str(int(mtime))


def _store(img, uri, mtime, sub):
    d = os.path.join(CACHE, sub)
    os.makedirs(d, mode=0o700, exist_ok=True)
    img.setText("Thumb::URI", uri)
    img.setText("Thumb::MTime", str(int(mtime)))
    dest = _cache_file(uri, sub)
    fd, tmp = tempfile.mkstemp(suffix=".png", dir=d)
    os.close(fd)
    if img.save(tmp, "PNG"):
        os.chmod(tmp, 0o600)
        os.replace(tmp, dest)
        return dest
    os.unlink(tmp)
    return ""


def generate(path, mtime, ctype):
    uri = path_to_uri(path)
    for sub in ("large", "normal"):
        f = _cache_file(uri, sub)
        if _valid(f, mtime):
            return f
    img = QImage()
    if ctype.startswith("video/"):
        fd, tmp = tempfile.mkstemp(suffix=".png")
        os.close(fd)
        try:
            subprocess.run(["ffmpegthumbnailer", "-i", path, "-o", tmp, "-s", "256", "-q", "8"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20)
            img = QImage(tmp)
        except Exception:
            pass
        finally:
            try:
                os.unlink(tmp)
            except OSError:
                pass
    else:
        r = QImageReader(path)
        r.setAutoTransform(True)
        sz = r.size()
        if not sz.isValid():
            return ""
        if sz.width() > 256 or sz.height() > 256:
            r.setScaledSize(sz.scaled(256, 256, Qt.AspectRatioMode.KeepAspectRatio))
        img = r.read()
    if img.isNull():
        return ""
    if img.width() > 256 or img.height() > 256:
        img = img.scaled(256, 256, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
    out = _store(img, uri, mtime, "large")
    if out:
        small = img if img.width() <= 128 and img.height() <= 128 else img.scaled(
            128, 128, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
        _store(small, uri, mtime, "normal")
    return out


class ThumbService(QObject):
    ready = pyqtSignal(str, str)

    def __init__(self):
        super().__init__()
        self._q = deque()
        self._cv = threading.Condition()
        self._wanted = {}
        self._failed = set()
        self._threads = []

    def _start(self):
        if self._threads:
            return
        for _ in range(NEW):
            t = threading.Thread(target=self._run, daemon=True)
            t.start()
            self._threads.append(t)

    def request(self, path, mtime, ctype):
        if path in self._failed:
            return
        self._start()
        with self._cv:
            if path in self._wanted:
                return
            self._wanted[path] = True
            self._q.append((path, mtime, ctype))
            self._cv.notify()

    def cancel(self, path):
        with self._cv:
            self._wanted.pop(path, None)

    def _run(self):
        while True:
            with self._cv:
                while not self._q:
                    self._cv.wait()
                path, mtime, ctype = self._q.pop()
                if not self._wanted.pop(path, None):
                    continue
            try:
                f = generate(path, mtime, ctype)
            except Exception:
                f = ""
            if f:
                self.ready.emit(path, "file://" + f)
            else:
                self._failed.add(path)
