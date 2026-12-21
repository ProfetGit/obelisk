import os
import queue
import shutil
import subprocess
import tarfile
import threading
import time
import zipfile

from PyQt6.QtCore import QObject, pyqtProperty, pyqtSignal, pyqtSlot

from . import fsutil
from .fsutil import Gio, GLib, human_size


class Cancelled(Exception):
    pass


# Longest suffix first, so ".tar.gz" matches before a bare ".gz" would.
_ARCHIVE_KINDS = (
    (".tar.gz", "tar"), (".tar.bz2", "tar"), (".tar.xz", "tar"),
    (".tgz", "tar"), (".tbz2", "tar"), (".tbz", "tar"), (".txz", "tar"),
    (".tar", "tar"), (".zip", "zip"), (".rar", "rar"),
)


def archive_info(path):
    """(name without the archive suffix, kind) for a supported archive, else (None, None)."""
    name = os.path.basename(path)
    low = name.lower()
    for suf, kind in _ARCHIVE_KINDS:
        if low.endswith(suf) and len(name) > len(suf):
            return name[: -len(suf)], kind
    return None, None


class _Bridge(QObject):
    started = pyqtSignal(str)
    progress = pyqtSignal(float, str, str, str)
    ask = pyqtSignal(str, bool, str)
    ended = pyqtSignal(str, bool, object, bool)
    unsupported = pyqtSignal(list)


def _plural(n, one, many=None):
    return f"{n} {one}" if n == 1 else f"{n} {many or one + 's'}"


def _tree_size(path):
    total, count = 0, 0
    try:
        if os.path.islink(path) or not os.path.isdir(path):
            return os.lstat(path).st_size, 1
        stack = [path]
        while stack:
            d = stack.pop()
            with os.scandir(d) as it:
                for de in it:
                    count += 1
                    if de.is_dir(follow_symlinks=False):
                        stack.append(de.path)
                    else:
                        try:
                            total += de.stat(follow_symlinks=False).st_size
                        except OSError:
                            pass
    except OSError:
        pass
    return total, count + 1


def trash_count():
    return len(fsutil.trash_items())


def _remove_trash_item(p):
    ok = True
    if os.path.isdir(p) and not os.path.islink(p):
        shutil.rmtree(p, ignore_errors=True)
        if os.path.lexists(p):
            ok = False
    else:
        try:
            os.unlink(p)
        except OSError:
            ok = False
    ctx = fsutil.trash_context(p)
    if ctx:
        try:
            os.unlink(os.path.join(ctx[1], os.path.basename(p) + ".trashinfo"))
        except OSError:
            pass
    return ok


class OperationManager(QObject):
    busyChanged = pyqtSignal()
    progressChanged = pyqtSignal()
    conflictAsked = pyqtSignal(str, bool, str)
    toast = pyqtSignal(str, bool)
    undoChanged = pyqtSignal()
    changed = pyqtSignal()
    trashUnsupported = pyqtSignal(list)

    def __init__(self):
        super().__init__()
        self._q = queue.Queue()
        self._thread = None
        self._busy = 0
        self._title = ""
        self._current = ""
        self._speed = ""
        self._detail = ""
        self._progress = 0.0
        self._undo = []
        self._cancel = threading.Event()
        self._cancellable = None
        self._answer = None
        self._answer_ev = threading.Event()
        self._policy = None
        self._br = _Bridge()
        self._br.started.connect(self._on_started)
        self._br.progress.connect(self._on_progress)
        self._br.ask.connect(self.conflictAsked)
        self._br.ended.connect(self._on_ended)
        self._br.unsupported.connect(self.trashUnsupported)

    @pyqtProperty(bool, notify=busyChanged)
    def busy(self):
        return self._busy > 0

    @pyqtProperty(float, notify=progressChanged)
    def progress(self):
        return self._progress

    @pyqtProperty(str, notify=progressChanged)
    def title(self):
        return self._title

    @pyqtProperty(str, notify=progressChanged)
    def current(self):
        return self._current

    @pyqtProperty(str, notify=progressChanged)
    def speed(self):
        return self._speed

    @pyqtProperty(str, notify=progressChanged)
    def detail(self):
        return self._detail

    @pyqtProperty(bool, notify=undoChanged)
    def canUndo(self):
        return bool(self._undo)

    def _on_started(self, title):
        self._title = title
        self._current = ""
        self._speed = ""
        self._detail = ""
        self._progress = 0.0
        self.progressChanged.emit()

    def _on_progress(self, frac, cur, speed, detail):
        self._progress, self._current, self._speed, self._detail = frac, cur, speed, detail
        self.progressChanged.emit()

    def _on_ended(self, text, ok, undo, notify):
        self._busy = max(0, self._busy - 1)
        if undo:
            self._undo.append(undo)
            self._undo = self._undo[-30:]
            self.undoChanged.emit()
        if self._busy == 0:
            self.busyChanged.emit()
        if text:
            self.toast.emit(text, bool(undo))
        self.changed.emit()

    def _submit(self, fn, *args):
        self._busy += 1
        if self._busy == 1:
            self.busyChanged.emit()
        self._q.put((fn, args))
        if self._thread is None:
            self._thread = threading.Thread(target=self._loop, daemon=True)
            self._thread.start()

    def _loop(self):
        while True:
            fn, args = self._q.get()
            self._cancel.clear()
            self._cancellable = Gio.Cancellable()
            self._policy = None
            self._t0 = time.monotonic()
            self._done = 0
            self._total = 0
            self._items_done = 0
            self._items_total = 0
            self._copied = 0
            text, undo = "", None
            try:
                text, undo = fn(*args)
            except Cancelled:
                text = "Cancelled"
            except Exception as ex:
                text = f"Failed: {getattr(ex, 'message', None) or ex}"
            self._br.ended.emit(text, True, undo, True)

    @pyqtSlot()
    def cancel(self):
        self._cancel.set()
        if self._cancellable:
            self._cancellable.cancel()
        self._answer = ("skip", True)
        self._answer_ev.set()

    @pyqtSlot(str, bool)
    def resolveConflict(self, choice, apply_all):
        self._answer = (choice, apply_all)
        self._answer_ev.set()

    def _check(self):
        if self._cancel.is_set():
            raise Cancelled()

    def _report(self, current_bytes=0, name=None):
        now = time.monotonic()
        if name is not None:
            self._cur_name = name
        if now - getattr(self, "_last_rep", 0) < 0.08 and name is None:
            return
        self._last_rep = now
        done = self._done + current_bytes
        el = max(0.001, now - self._t0)
        frac = 0.0
        if self._total > 0:
            frac = min(1.0, done / self._total)
        elif self._items_total:
            frac = min(1.0, self._items_done / self._items_total)
        sp = f"{human_size(int(done / el))}/s" if self._total > 0 and el > 0.5 else ""
        det = f"{self._items_done} of {self._items_total}" if self._items_total > 1 else ""
        self._br.progress.emit(frac, getattr(self, "_cur_name", ""), sp, det)

    def _conflict(self, dst, isdir):
        if self._policy:
            return self._policy
        self._answer_ev.clear()
        self._answer = None
        self._br.ask.emit(os.path.basename(dst), isdir, os.path.dirname(dst))
        while not self._answer_ev.wait(0.2):
            self._check()
        self._check()
        choice, all_ = self._answer
        if all_:
            self._policy = choice
        return choice

    def _copy_file(self, src, dst, overwrite):
        s, d = Gio.File.new_for_path(src), Gio.File.new_for_path(dst)
        flags = Gio.FileCopyFlags.ALL_METADATA | Gio.FileCopyFlags.NOFOLLOW_SYMLINKS
        if overwrite:
            flags |= Gio.FileCopyFlags.OVERWRITE
        try:
            size = os.lstat(src).st_size
        except OSError:
            size = 0

        def cb(cur, total, *_):
            self._report(cur)
        s.copy(d, flags, self._cancellable, cb, None)
        self._done += size

    def _stash_existing(self, dst, replaced):
        # "Replace" used to overwrite dst in place with no way back. Trash the
        # old item first and remember it, so undo can restore it afterwards.
        try:
            name = self._trash_one(dst)
        except GLib.Error:
            name = None
        if name:
            replaced.append((dst, name))
            return True
        try:
            if os.path.isdir(dst) and not os.path.islink(dst):
                shutil.rmtree(dst)
            else:
                os.unlink(dst)
        except OSError:
            pass
        return False

    def _copy_tree(self, src, dst, move, created, moved, replaced, errors):
        self._check()
        name = os.path.basename(src)
        isdir = os.path.isdir(src) and not os.path.islink(src)
        if os.path.lexists(dst):
            if os.path.abspath(src) == os.path.abspath(dst):
                if move:
                    return
                dst = os.path.join(os.path.dirname(dst), fsutil.unique_name(os.path.dirname(dst), name))
                overwrite = False
            else:
                choice = self._conflict(dst, isdir)
                if choice == "skip":
                    self._items_done += 1
                    return
                if choice == "keep":
                    dst = os.path.join(os.path.dirname(dst), fsutil.unique_name(os.path.dirname(dst), os.path.basename(dst)))
                    overwrite = False
                else:
                    overwrite = True
        else:
            overwrite = False
        self._report(0, name)
        try:
            if isdir:
                if os.path.abspath(dst).startswith(os.path.abspath(src) + os.sep):
                    raise OSError("Can't copy a folder into itself")
                merged = os.path.isdir(dst) and not os.path.islink(dst)
                if overwrite and not merged and os.path.lexists(dst):
                    self._stash_existing(dst, replaced)
                if not merged:
                    os.mkdir(dst)
                    created.append(dst)
                try:
                    shutil.copystat(src, dst)
                except OSError:
                    pass
                # A merge (dst already existed) can't be undone as one unit — it
                # would drag along files that were already there. Let each child
                # register its own undo pair instead of collapsing to this one.
                child_moved = moved if merged else None
                for child in sorted(os.listdir(src)):
                    self._copy_tree(os.path.join(src, child), os.path.join(dst, child), move, [], child_moved, replaced, errors)
                if move:
                    try:
                        os.rmdir(src)
                    except OSError:
                        pass
                if moved is not None and not merged:
                    moved.append((src, dst))
            else:
                if overwrite and os.path.lexists(dst):
                    self._stash_existing(dst, replaced)
                    overwrite = False
                self._copy_file(src, dst, overwrite)
                self._copied += 1
                if dst not in created and not overwrite:
                    created.append(dst)
                if move:
                    os.unlink(src)
                if moved is not None:
                    moved.append((src, dst))
        except Cancelled:
            raise
        except GLib.Error as ex:
            if ex.matches(Gio.io_error_quark(), Gio.IOErrorEnum.CANCELLED):
                raise Cancelled()
            errors.append(f"{name}: {ex.message}")
        except OSError as ex:
            errors.append(f"{name}: {ex.strerror or ex}")
        self._items_done += 1
        self._report(0, name)

    def _job_transfer(self, sources, destdir, move):
        self._br.started.emit("Moving" if move else "Copying")
        total_b, total_i = 0, 0
        for s in sources:
            b, c = _tree_size(s)
            total_b += b
            total_i += 1
        self._total, self._items_total = total_b, total_i
        created, moved, replaced, errors = [], [], [], []
        same_fs = all(fsutil.same_device(s, destdir) for s in sources)
        for src in sources:
            self._check()
            dst = os.path.join(destdir, os.path.basename(src.rstrip("/")))
            if move and os.path.dirname(os.path.abspath(src)) == os.path.abspath(destdir):
                self._items_done += 1
                continue
            if move and same_fs and not os.path.lexists(dst):
                self._report(0, os.path.basename(src))
                try:
                    os.rename(src, dst)
                    moved.append((src, dst))
                    self._items_done += 1
                    self._done += 0
                    continue
                except OSError:
                    pass
            self._copy_tree(src, dst, move, created, moved if move else [], replaced, errors)
            if not move and created:
                pass
        n = len(moved) if move else len(created)
        if errors:
            return f"Couldn't finish: {errors[0]}" + (f" (+{len(errors) - 1} more)" if len(errors) > 1 else ""), \
                ({"kind": "move", "pairs": moved, "replaced": replaced} if move and moved else None)
        if move:
            return ("Moved " + (f"“{os.path.basename(moved[0][1])}”" if len(moved) == 1 else _plural(len(moved), "item"))
                    if moved else ""), ({"kind": "move", "pairs": moved, "replaced": replaced} if moved else None)
        n = max(len(created), self._copied)
        label = f"“{os.path.basename(created[0])}”" if len(created) == 1 and n == 1 else _plural(n, "item")
        return (f"Copied {label}" if n else ""), ({"kind": "copy", "paths": created, "replaced": replaced} if created else None)

    def _trash_one(self, p):
        before = set(fsutil.trash_items())
        Gio.File.new_for_path(p).trash(None)
        new = list(set(fsutil.trash_items()) - before)
        return new[0] if new else None

    def _job_trash(self, paths):
        self._br.started.emit("Moving to Trash")
        self._items_total = len(paths)
        done, errors, nosup = [], [], []
        for p in paths:
            self._check()
            self._report(0, os.path.basename(p))
            try:
                name = self._trash_one(p)
                done.append((p, name))
            except GLib.Error as ex:
                if ex.matches(Gio.io_error_quark(), Gio.IOErrorEnum.NOT_SUPPORTED):
                    nosup.append(p)
                else:
                    errors.append(f"{os.path.basename(p)}: {ex.message}")
            self._items_done += 1
        if nosup:
            self._br.unsupported.emit(nosup)
        if nosup and not done and not errors:
            return "", None
        if errors and not done:
            return f"Couldn't move to Trash: {errors[0]}", None
        msg = "Moved " + (f"“{os.path.basename(done[0][0])}”" if len(done) == 1 else _plural(len(done), "item")) + " to Trash"
        if errors:
            msg += f" ({len(errors)} failed)"
        return msg, {"kind": "trash", "items": [(p, n) for p, n in done if n]}

    def _job_delete(self, paths):
        self._br.started.emit("Deleting")
        self._items_total = len(paths)
        errors = []
        ok = 0
        for p in paths:
            self._check()
            self._report(0, os.path.basename(p))
            try:
                if fsutil.trash_context(p):
                    if not _remove_trash_item(p):
                        raise OSError(None, "Couldn't remove")
                elif os.path.isdir(p) and not os.path.islink(p):
                    shutil.rmtree(p)
                else:
                    os.unlink(p)
                ok += 1
            except OSError as ex:
                errors.append(f"{os.path.basename(p)}: {ex.strerror or ex}")
            self._items_done += 1
        if errors and not ok:
            return f"Couldn't delete: {errors[0]}" + (f" (+{len(errors) - 1} more)" if len(errors) > 1 else ""), None
        msg = "Deleted " + _plural(ok, "item") if ok else "Couldn't delete"
        if errors:
            msg += f" ({len(errors)} failed)"
        return msg, None

    def _job_empty(self):
        self._br.started.emit("Emptying Trash")
        names = fsutil.trash_items()
        self._items_total = len(names)
        failed = 0
        for n in names:
            self._check()
            self._report(0, os.path.basename(n))
            if not _remove_trash_item(n):
                failed += 1
            self._items_done += 1
        if failed:
            return f"Couldn't empty Trash: {_plural(failed, 'item')} left" + (f" (of {len(names)})" if len(names) > failed else ""), None
        return "Trash emptied" if names else "Trash was already empty", None

    def _extract_one(self, src, errors, destdir=None):
        name, kind = archive_info(src)
        if kind is None:
            errors.append(f"{os.path.basename(src)}: not a supported archive")
            return None
        if destdir is None:
            destdir = os.path.dirname(src)
        outdir = os.path.join(destdir, fsutil.unique_name(destdir, name or "Extracted"))
        try:
            os.mkdir(outdir)
        except OSError as ex:
            errors.append(f"{os.path.basename(src)}: {ex.strerror or ex}")
            return None
        try:
            if kind == "zip":
                with zipfile.ZipFile(src) as zf:
                    for m in zf.infolist():
                        self._check()
                        self._report(0, m.filename)
                        zf.extract(m, outdir)
            elif kind == "tar":
                with tarfile.open(src) as tf:
                    tf.extractall(outdir, filter="data")
            elif kind == "rar":
                self._check()
                r = subprocess.run(["unrar", "x", "-o+", "-idq", src, outdir + os.sep],
                                    capture_output=True, text=True)
                if r.returncode != 0:
                    raise OSError(r.stderr.strip() or "unrar failed")
        except Cancelled:
            shutil.rmtree(outdir, ignore_errors=True)
            raise
        except (zipfile.BadZipFile, tarfile.TarError, OSError, EOFError) as ex:
            shutil.rmtree(outdir, ignore_errors=True)
            errors.append(f"{os.path.basename(src)}: {getattr(ex, 'strerror', None) or str(ex)}")
            return None
        return outdir

    def _job_extract(self, paths, destdir=None):
        self._br.started.emit("Extracting")
        self._items_total = len(paths)
        created, errors = [], []
        for p in paths:
            self._check()
            self._report(0, os.path.basename(p))
            outdir = self._extract_one(p, errors, destdir)
            if outdir:
                created.append(outdir)
            self._items_done += 1
        if not created:
            return (f"Couldn't extract: {errors[0]}" + (f" (+{len(errors) - 1} more)" if len(errors) > 1 else "")
                    if errors else ""), None
        msg = "Extracted to " + (f"“{os.path.basename(created[0])}”" if len(created) == 1 else _plural(len(created), "folder"))
        if errors:
            msg += f" ({_plural(len(errors), 'item')} failed)"
        return msg, {"kind": "copy", "paths": created, "replaced": []}

    def _restore_one(self, src):
        orig, _ = fsutil.read_trashinfo(src)
        if not orig:
            raise OSError("Original location unknown")
        d = os.path.dirname(orig)
        os.makedirs(d, exist_ok=True)
        dst = os.path.join(d, fsutil.unique_name(d, os.path.basename(orig)))
        ctx = fsutil.trash_context(src)
        shutil.move(src, dst)
        if ctx:
            try:
                os.unlink(os.path.join(ctx[1], os.path.basename(src) + ".trashinfo"))
            except OSError:
                pass
        return dst

    def _job_restore(self, paths):
        self._br.started.emit("Restoring")
        self._items_total = len(paths)
        pairs, errs = [], []
        for p in paths:
            self._check()
            self._report(0, os.path.basename(p))
            orig, _ = fsutil.read_trashinfo(p)
            try:
                pairs.append((orig, self._restore_one(p)))
            except (OSError, shutil.Error) as ex:
                errs.append(str(ex))
            self._items_done += 1
        if not pairs:
            return f"Couldn't restore: {errs[0]}" if errs else "", None
        return "Restored " + _plural(len(pairs), "item"), {"kind": "restore", "pairs": pairs}

    def _restore_replaced(self, replaced):
        # Files that "Replace" stashed in Trash instead of destroying outright
        # (see _stash_existing) — put them back now the new copy is gone.
        for dst, name in reversed(replaced):
            if os.path.lexists(dst) or not os.path.lexists(name):
                continue
            try:
                self._restore_one(name)
            except (OSError, shutil.Error):
                pass

    def _job_undo(self, u):
        self._br.started.emit("Undoing")
        k = u["kind"]
        if k in ("move", "restore"):
            for src, dst in reversed(u["pairs"]):
                self._check()
                if k == "restore":
                    if os.path.lexists(dst):
                        self._trash_one(dst)
                    continue
                if os.path.lexists(dst) and not os.path.lexists(src):
                    os.makedirs(os.path.dirname(src), exist_ok=True)
                    shutil.move(dst, src)
            if k == "move":
                self._restore_replaced(u.get("replaced") or [])
            return "Undone", None
        if k == "trash":
            n = 0
            for orig, name in reversed(u["items"]):
                try:
                    self._restore_one(name)
                    n += 1
                except (OSError, shutil.Error):
                    pass
            return "Restored " + _plural(n, "item") if n else "Couldn't undo", None
        if k == "copy":
            for p in u["paths"]:
                if os.path.lexists(p):
                    try:
                        self._trash_one(p)
                    except GLib.Error:
                        pass
            self._restore_replaced(u.get("replaced") or [])
            return "Undone", None
        return "", None

    @pyqtSlot(list, str)
    def copy(self, sources, dest):
        self._submit(self._job_transfer, [str(s) for s in sources], dest, False)

    @pyqtSlot(list, str)
    def move(self, sources, dest):
        self._submit(self._job_transfer, [str(s) for s in sources], dest, True)

    @pyqtSlot(list)
    def trash(self, paths):
        self._submit(self._job_trash, [str(p) for p in paths])

    @pyqtSlot(list)
    def deletePermanently(self, paths):
        self._submit(self._job_delete, [str(p) for p in paths])

    @pyqtSlot()
    def emptyTrash(self):
        self._submit(self._job_empty)

    @pyqtSlot(list)
    def restore(self, paths):
        self._submit(self._job_restore, [str(p) for p in paths])

    @pyqtSlot(list)
    def extract(self, paths):
        self._submit(self._job_extract, [str(p) for p in paths])

    @pyqtSlot(list, str)
    def extractTo(self, paths, destdir):
        self._submit(self._job_extract, [str(p) for p in paths], destdir)

    @pyqtSlot()
    def undo(self):
        if not self._undo:
            return
        u = self._undo.pop()
        self.undoChanged.emit()
        if u["kind"] == "rename":
            self.rename(u["new"], os.path.basename(u["old"]), record=False)
            return
        if u["kind"] == "mkdir":
            try:
                os.rmdir(u["path"])
            except OSError:
                pass
            self.toast.emit("Undone", False)
            self.changed.emit()
            return
        self._submit(self._job_undo, u)

    @pyqtSlot(str, str, result=str)
    def rename(self, path, new, record=True):
        new = new.strip()
        if not new or "/" in new or new in (".", ".."):
            return "Invalid name"
        dst = os.path.join(os.path.dirname(path), new)
        if dst == path:
            return ""
        if os.path.lexists(dst):
            return f"“{new}” already exists"
        try:
            os.rename(path, dst)
        except OSError as ex:
            return ex.strerror or str(ex)
        if record:
            self._undo.append({"kind": "rename", "old": path, "new": dst})
            self.undoChanged.emit()
            self.toast.emit(f"Renamed to “{new}”", True)
        else:
            self.toast.emit("Undone", False)
        self.changed.emit()
        return ""

    @pyqtSlot(str, str, bool, result=str)
    def create(self, directory, base, folder):
        name = base
        n = 1
        while os.path.lexists(os.path.join(directory, name)):
            n += 1
            stem, ext = os.path.splitext(base)
            name = f"{stem} {n}{ext}"
        p = os.path.join(directory, name)
        try:
            if folder:
                os.mkdir(p)
            else:
                open(p, "x").close()
        except OSError as ex:
            self.toast.emit(f"Couldn't create: {ex.strerror}", False)
            return ""
        if folder:
            self._undo.append({"kind": "mkdir", "path": p})
            self.undoChanged.emit()
        self.changed.emit()
        return p
