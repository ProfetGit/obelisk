"""What the assistant did, and copies of files taken just before it changed them.

Undo is only offered when every file a step could touch was understood and
copied first. Undo never destroys anything: what is there now goes to the Trash.
"""
import glob
import json
import os
import shlex
import shutil
import subprocess
import threading
import time
import uuid

HOME = os.path.expanduser("~")
LIMIT = 1000
MAX_BYTES = 200_000_000
MAX_FILES = 3000
KEEP_BYTES = 600_000_000
KEEP_SECONDS = 30 * 86400

LOOKING = {"ls", "cat", "head", "tail", "grep", "rg", "wc", "echo", "printf", "pwd", "date", "df", "du", "free", "uptime", "sensors",
           "nvidia-smi", "stat", "file", "which", "test", "true", "uniq", "sort", "find", "lscpu", "lsblk", "uname", "id", "whoami"}


class Unknown(Exception):
    pass


def resolve(arg, cwd):
    """The paths an argument means; refuses anything it cannot be sure of."""
    p = os.path.expanduser(arg)
    if not os.path.isabs(p):
        if cwd is None:
            raise Unknown("it uses a short file name and the folder isn't certain")
        p = os.path.join(cwd, p)
    found = glob.glob(p) if glob.has_magic(p) else [p]
    return [os.path.normpath(f) for f in found]


def command_targets(cmd):
    """Files a shell command may change. [] = changes nothing. Raises Unknown otherwise."""
    if any(c in cmd for c in "$`") or "<<" in cmd or "(" in cmd or "{" in cmd:
        raise Unknown("the command is too involved to follow")
    try:
        lex = shlex.shlex(cmd.replace("\n", " ; "), posix=True, punctuation_chars=True)
        lex.whitespace_split = True
        tokens = list(lex)
    except ValueError:
        raise Unknown("the command is too involved to follow")
    segments, seg = [], []
    for t in tokens:
        if t in (";", "&&", "||", "|", "&"):
            segments.append(seg)
            seg = []
        else:
            seg.append(t)
    segments.append(seg)
    cwd, targets = None, []
    for seg in segments:
        words, i = [], 0
        while i < len(seg):
            t = seg[i]
            if t and set(t) <= set("<>&|"):
                if words and words[-1].isdigit():
                    words.pop()
                nxt = seg[i + 1] if i + 1 < len(seg) else ""
                if ">" in t and not t.endswith("&") and nxt != "/dev/null":
                    targets += resolve(nxt, cwd)
                i += 2
                continue
            words.append(t)
            i += 1
        if not words:
            continue
        name, args = os.path.basename(words[0]), words[1:]
        plain = [a for a in args if not a.startswith("-")]
        if name == "cd":
            if len(plain) != 1:
                raise Unknown("it moves to a folder that isn't clear")
            cwd = resolve(plain[0], cwd)[0]
        elif name in LOOKING:
            if (name == "find" and any(a in ("-delete", "-exec", "-execdir", "-ok", "-fprint", "-fls", "-fprintf") for a in args)) \
                    or (name == "sort" and any(a.startswith(("-o", "--output")) for a in args)) \
                    or (name == "date" and any(a.startswith(("-s", "--set")) for a in args)) \
                    or (name == "rg" and any(a.startswith("--pre") for a in args)):
                raise Unknown("the command may change things")
        elif name in ("rm", "rmdir", "touch", "mkdir", "tee", "truncate"):
            if name == "truncate" and any(a in ("-s", "-r") for a in args):
                plain = plain[1:]
            if name == "mkdir" and any(a in ("-m",) for a in args):
                raise Unknown("the command is too involved to follow")
            for a in plain:
                for p in resolve(a, cwd):
                    if name == "mkdir":
                        # -p may create parents: remember the highest one that is new.
                        while not os.path.exists(os.path.dirname(p)) and os.path.dirname(p) != p:
                            p = os.path.dirname(p)
                    targets.append(p)
        elif name in ("mv", "cp"):
            if any(a.startswith(("-t", "--target", "--backup", "-b")) for a in args) or len(plain) < 2:
                raise Unknown("the command is too involved to follow")
            sources = [p for a in plain[:-1] for p in resolve(a, cwd)]
            dest = resolve(plain[-1], cwd)
            if len(dest) != 1:
                raise Unknown("the destination isn't clear")
            dest = dest[0]
            ends = [os.path.join(dest, os.path.basename(s)) for s in sources] if os.path.isdir(dest) else [dest]
            targets += (sources if name == "mv" else []) + ends
        elif name == "gio" and plain[:1] == ["trash"]:
            targets += [p for a in plain[1:] for p in resolve(a, cwd)]
        elif name == "sed":
            if not any(a.startswith(("-i", "--in-place")) for a in args):
                if any(" w " in a or a.startswith("w ") for a in plain):
                    raise Unknown("the command may change things")
                continue
            if any(a in ("-e", "-f") for a in args):
                raise Unknown("the command is too involved to follow")
            targets += [p for a in plain[1:] for p in resolve(a, cwd)]
        else:
            raise Unknown("it runs a program whose changes can't be followed")
    return list(dict.fromkeys(targets))


def measure(path):
    if os.path.islink(path) or os.path.isfile(path):
        return os.lstat(path).st_size, 1
    size = count = 0
    for root, dirs, files in os.walk(path):
        for f in files + dirs:
            try:
                size += os.lstat(os.path.join(root, f)).st_size
            except OSError:
                pass
            count += 1
        if count > MAX_FILES or size > MAX_BYTES:
            break
    return size, count


def copy(src, dst):
    if os.path.islink(src):
        os.symlink(os.readlink(src), dst)
    elif os.path.isdir(src):
        shutil.copytree(src, dst, symlinks=True)
    elif os.path.isfile(src):
        shutil.copy2(src, dst)
    else:
        raise OSError("not an ordinary file")


class Journal:
    def __init__(self, folder):
        self.path = os.path.join(folder, "activity.json")
        self.store = os.path.join(folder, "undo")
        os.makedirs(self.store, mode=0o700, exist_ok=True)
        self.lock = threading.RLock()
        try:
            with open(self.path) as f:
                self.entries = json.load(f)
        except (OSError, ValueError):
            self.entries = []
        for e in self.entries:
            if e.get("status") in ("waiting", "running"):
                e["status"] = "stopped"
        self.prune()
        self.save()

    def save(self):
        tmp = self.path + ".tmp"
        with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
            json.dump(self.entries[-LIMIT:], f)
        os.replace(tmp, self.path)

    def find(self, eid):
        return next((e for e in reversed(self.entries) if e["id"] == eid), None)

    def begin(self, eid, tool, label, detail, chat):
        with self.lock:
            e = self.find(eid)
            if not e:
                e = {"id": eid or uuid.uuid4().hex, "t": int(time.time()), "chat": chat, "tool": tool, "label": label,
                     "detail": detail[:2000], "how": "auto", "status": "running"}
                self.entries = self.entries[-LIMIT + 1:] + [e]
                self.save()
            return e

    def mark(self, eid, **kw):
        with self.lock:
            e = self.find(eid)
            if e:
                e.update(kw)
                self.save()

    def protect(self, eid, tool, args):
        """Copy what a step could change. Call just before letting it run."""
        with self.lock:
            e = self.find(eid)
            if not e or "undo" in e:
                return
            try:
                if tool in ("Edit", "Write", "NotebookEdit"):
                    targets = [os.path.abspath(os.path.expanduser(str(args.get("file_path") or args.get("notebook_path"))))]
                elif tool == "Bash":
                    targets = command_targets(str(args.get("command") or ""))
                elif tool.startswith("mcp__claude-in-chrome__"):
                    return
                else:
                    return
                if not targets:
                    return
                total = count = 0
                for p in targets:
                    if p in ("/", HOME) or HOME.startswith(p.rstrip("/") + "/") or p.startswith(self.store):
                        raise Unknown("it touches a whole system or home folder")
                    if os.path.lexists(p):
                        s, c = measure(p)
                        total, count = total + s, count + c
                if total > MAX_BYTES or count > MAX_FILES:
                    raise Unknown("the files are too big to keep a copy of")
                box = os.path.join(self.store, uuid.uuid4().hex[:12])
                os.makedirs(box, mode=0o700)
                items = []
                for i, p in enumerate(targets):
                    existed = os.path.lexists(p)
                    if existed:
                        copy(p, os.path.join(box, str(i)))
                    items.append({"path": p, "existed": existed, "copy": str(i)})
                e["undo"] = {"box": box, "items": items}
            except Unknown as why:
                e["why"] = "Can't be undone: " + str(why)
            except OSError as why:
                e["why"] = "Can't be undone: no copy could be made (%s)" % (why.strerror or why)
            self.save()

    def changed(self, e):
        """Did the step actually alter anything it was copied for?"""
        for it in e.get("undo", {}).get("items", []):
            now = os.path.lexists(it["path"])
            if now != it["existed"]:
                return True
            if not now:
                continue
            kept = os.path.join(e["undo"]["box"], it["copy"])
            try:
                if os.path.isdir(it["path"]) or os.path.islink(it["path"]):
                    if measure(it["path"]) != measure(kept):
                        return True
                else:
                    with open(it["path"], "rb") as a, open(kept, "rb") as b:
                        if a.read() != b.read():
                            return True
            except OSError:
                return True
        return False

    def finish(self, eid, ok):
        with self.lock:
            e = self.find(eid)
            if not e or e["status"] in ("denied", "refused"):
                return None
            e["status"] = "done" if ok else "failed"
            if "undo" in e and not self.changed(e):
                shutil.rmtree(e["undo"]["box"], ignore_errors=True)
                del e["undo"]
            self.save()
            return e

    def stopped(self):
        with self.lock:
            for e in self.entries:
                if e["status"] in ("waiting", "running"):
                    e["status"] = "stopped"
                    if "undo" in e and not self.changed(e):
                        del e["undo"]
            self.save()

    @staticmethod
    def bin(path, box):
        """Out of the way without destroying: Trash, or the undo folder if there's no Trash there."""
        try:
            if subprocess.run(["gio", "trash", "--", path], capture_output=True, timeout=30).returncode == 0:
                return
        except (OSError, subprocess.SubprocessError):
            pass
        shutil.move(path, os.path.join(box, "replaced-" + uuid.uuid4().hex[:8]))

    def undo(self, eid):
        with self.lock:
            e = self.find(eid)
            if not e or "undo" not in e or e.get("undone"):
                return "Nothing to undo there."
            box, items = e["undo"]["box"], e["undo"]["items"]
            if any(it["existed"] and not os.path.lexists(os.path.join(box, it["copy"])) for it in items):
                return "The kept copy is gone, so this can't be undone any more."
            try:
                for it in reversed(items):
                    p = it["path"]
                    if os.path.lexists(p):
                        self.bin(p, box)
                    if it["existed"]:
                        os.makedirs(os.path.dirname(p), exist_ok=True)
                        copy(os.path.join(box, it["copy"]), p)
            except OSError as why:
                return "Undo stopped part way: %s" % why
            e["undone"] = True
            self.save()
            return ""

    def clear(self):
        with self.lock:
            self.entries = []
            shutil.rmtree(self.store, ignore_errors=True)
            os.makedirs(self.store, mode=0o700, exist_ok=True)
            self.save()

    def prune(self):
        total, now = 0, time.time()
        for e in reversed(self.entries):
            u = e.get("undo")
            if not u:
                continue
            total += measure(u["box"])[0] if os.path.isdir(u["box"]) else 0
            if now - e["t"] > KEEP_SECONDS or total > KEEP_BYTES:
                shutil.rmtree(u["box"], ignore_errors=True)
                del e["undo"]
                e["why"] = "The kept copy has expired."

    def listing(self, n=200):
        with self.lock:
            out = []
            for e in self.entries[-n:][::-1]:
                files = [it["path"].replace(HOME, "~", 1) for it in e.get("undo", {}).get("items", [])]
                out.append({"id": e["id"], "t": e["t"], "tool": e["tool"], "label": e["label"], "detail": e["detail"], "how": e["how"],
                            "status": e["status"], "canUndo": "undo" in e and not e.get("undone") and e["status"] not in ("running", "waiting"),
                            "undone": bool(e.get("undone")), "why": e.get("why", ""), "files": files[:20]})
            return out
