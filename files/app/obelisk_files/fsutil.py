import os
import re
import time
from urllib.parse import quote, unquote, urlparse

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

HOME = os.path.expanduser("~")
TRASH_URI = "trash:///"
TRASH_FILES = os.path.join(GLib.get_user_data_dir(), "Trash", "files")

_nat = re.compile(r"(\d+)")


def natural_key(s):
    return [int(t) if t.isdigit() else t for t in _nat.split(s.casefold())]


def human_size(n):
    if n < 1000:
        return f"{n} B"
    n = float(n)
    for unit in ("kB", "MB", "GB", "TB"):
        n /= 1000.0
        if n < 1000 or unit == "TB":
            return f"{n:.1f} {unit}" if n < 100 else f"{n:.0f} {unit}"
    return ""


def fmt_time(ts):
    if not ts:
        return ""
    try:
        t = time.localtime(ts)
    except (OverflowError, OSError, ValueError):
        return ""
    now = time.localtime()
    if t.tm_year == now.tm_year and t.tm_yday == now.tm_yday:
        return time.strftime("Today %H:%M", t)
    if t.tm_year == now.tm_year and now.tm_yday - t.tm_yday == 1:
        return time.strftime("Yesterday %H:%M", t)
    if t.tm_year == now.tm_year:
        return time.strftime("%-d %b %H:%M", t)
    return time.strftime("%-d %b %Y", t)


def fmt_full_time(ts):
    try:
        return time.strftime("%-d %B %Y, %H:%M", time.localtime(ts)) if ts else ""
    except (OverflowError, OSError, ValueError):
        return ""


def path_to_uri(p):
    if "://" in p:
        return p
    return "file://" + quote(p, safe="/!$&'()*+,;=:@")


def uri_to_path(u):
    u = str(u)
    if u.startswith("file://"):
        return unquote(urlparse(u).path)
    if u.startswith("trash://"):
        return u
    return u


TRASH_INFO = os.path.join(GLib.get_user_data_dir(), "Trash", "info")


def trash_dirs():
    out = [(TRASH_FILES, TRASH_INFO, "")]
    if os.environ.get("OBELISK_FILES_HOME_TRASH_ONLY"):
        return out
    uid = os.getuid()
    try:
        with open("/proc/self/mountinfo") as f:
            points = [line.split()[4].replace("\\040", " ") for line in f]
    except (OSError, IndexError):
        points = []
    seen = set()
    for m in points:
        if m == "/" or m in seen or m.startswith(("/proc", "/sys", "/dev", "/run", "/home", "/var", "/tmp", "/boot")):
            continue
        seen.add(m)
        for sub in (f".Trash-{uid}", os.path.join(".Trash", str(uid))):
            d = os.path.join(m, sub)
            if os.path.isdir(os.path.join(d, "files")):
                out.append((os.path.join(d, "files"), os.path.join(d, "info"), m))
                break
    return out


def trash_items():
    items = []
    for files, _, _ in trash_dirs():
        try:
            items.extend(os.path.join(files, n) for n in os.listdir(files))
        except OSError:
            pass
    return items


def trash_context(path):
    d = os.path.dirname(path.rstrip("/"))
    for files, info, top in trash_dirs():
        if d == files:
            return files, info, top
    return None


def read_trashinfo(path):
    ctx = trash_context(path)
    if ctx is None:
        return "", 0
    _, info, top = ctx
    orig, deleted = "", 0
    try:
        with open(os.path.join(info, os.path.basename(path) + ".trashinfo")) as f:
            for line in f:
                if line.startswith("Path="):
                    orig = unquote(line[5:].strip())
                    if top and not os.path.isabs(orig):
                        orig = os.path.join(top, orig)
                elif line.startswith("DeletionDate="):
                    try:
                        deleted = int(time.mktime(time.strptime(line[13:].strip(), "%Y-%m-%dT%H:%M:%S")))
                    except ValueError:
                        pass
    except OSError:
        pass
    return orig, deleted


def is_trash(p):
    return p.startswith("trash:")


_special = None


def special_dirs():
    global _special
    if _special is None:
        _special = {}
        names = {
            GLib.UserDirectory.DIRECTORY_DESKTOP: "user-desktop",
            GLib.UserDirectory.DIRECTORY_DOCUMENTS: "folder-documents",
            GLib.UserDirectory.DIRECTORY_DOWNLOAD: "folder-download",
            GLib.UserDirectory.DIRECTORY_MUSIC: "folder-music",
            GLib.UserDirectory.DIRECTORY_PICTURES: "folder-pictures",
            GLib.UserDirectory.DIRECTORY_VIDEOS: "folder-videos",
            GLib.UserDirectory.DIRECTORY_PUBLIC_SHARE: "folder-publicshare",
            GLib.UserDirectory.DIRECTORY_TEMPLATES: "folder-templates",
        }
        for k, v in names.items():
            p = GLib.get_user_special_dir(k)
            if p:
                _special[p] = v
        _special[HOME] = "user-home"
    return _special


def folder_icon(path):
    n = special_dirs().get(path)
    return f"{n},folder" if n else "folder"


_icon_cache = {}
_desc_cache = {}


def icon_names(ctype):
    r = _icon_cache.get(ctype)
    if r is None:
        names = []
        try:
            ic = Gio.content_type_get_icon(ctype)
            names = [n for n in ic.get_names() if not n.endswith("-symbolic")]
        except Exception:
            pass
        names.append("text-x-generic")
        r = ",".join(names)
        _icon_cache[ctype] = r
    return r


def type_text(ctype, isdir=False):
    if isdir:
        return "Folder"
    r = _desc_cache.get(ctype)
    if r is None:
        try:
            r = Gio.content_type_get_description(ctype) or ctype
        except Exception:
            r = ctype
        r = r[:1].upper() + r[1:] if r else r
        _desc_cache[ctype] = r
    return r


def unique_name(directory, name):
    if not os.path.lexists(os.path.join(directory, name)):
        return name
    stem, ext = os.path.splitext(name)
    if name.startswith(".") and not ext:
        stem, ext = name, ""
    if stem.endswith(".tar"):
        stem, ext = stem[:-4], ".tar" + ext
    n = 1
    while True:
        cand = f"{stem} (copy)" if n == 1 else f"{stem} (copy {n})"
        cand += ext
        if not os.path.lexists(os.path.join(directory, cand)):
            return cand
        n += 1


def stem_len(name):
    if name.startswith(".") and name.count(".") == 1:
        return len(name)
    i = name.rfind(".")
    if i <= 0:
        return len(name)
    if name[:i].endswith(".tar"):
        return i - 4
    return i


def same_device(a, b):
    try:
        return os.stat(a).st_dev == os.stat(b).st_dev
    except OSError:
        return False


def parent_of(p):
    if is_trash(p):
        return None
    d = os.path.dirname(p.rstrip("/")) or "/"
    return d if d != p else None


def match_filter(spec, name, ctype):
    if not spec:
        return True
    low = name.casefold()
    for kind, pat in spec:
        if kind == 0:
            import fnmatch
            if fnmatch.fnmatchcase(low, pat.casefold()):
                return True
        elif ctype and Gio.content_type_is_a(ctype, pat):
            return True
    return False
