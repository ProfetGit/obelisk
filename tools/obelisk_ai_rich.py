"""Rich cards for the assistant panel: videos, maps, weather, pictures, links, files, timers.

The model writes a small JSON block (```video, ```map, ...); this module finds
the blocks in its answers and fetches what the panel needs to draw them.
Safety rules, same as the shopping cards:
- web pages and pictures are only fetched for addresses that turned up in this
  chat's own search/browse results (or that the user typed);
- YouTube, geocoding and weather only ever talk to their own fixed hosts, and
  only with what the user's own chat already named (a video id, a place name);
- everything the panel opens is a plain picture this module re-drew itself.
"""
import array
import hashlib
import json
import os
import re
import subprocess
import threading
import time
import urllib.parse
import urllib.request
import uuid

from obelisk_ai_model import EXT as MODEL_EXT, take_animations, to_glb
from obelisk_ai_shop import AGENT, fetch, page_facts, IMAGE_LIMIT, PAGE_LIMIT, Shop

BLOCK = re.compile(r"```(video|images|map|weather|links|files|model|audio)\s*\n(.*?)```", re.S)
TIMER = re.compile(r"```timer\s*\n(.*?)```", re.S)
MD_IMAGE = re.compile(r"^\s*!\[([^\]]*)\]\((https://[^\s)]+)\)\s*$", re.M)
VIDEO_ID = re.compile(r"(?:v=|youtu\.be/|embed/|shorts/|live/)([A-Za-z0-9_-]{11})(?![A-Za-z0-9_-])")
BARE_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")
AUDIO_EXT = {".mp3", ".ogg", ".oga", ".opus", ".wav", ".flac", ".m4a", ".aac"}
IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif"}
SENSITIVE = re.compile(r"(\.ssh|\.gnupg|\.aws|\.netrc|credential|secret|token|passw|\.env\b|keyring|kwallet|\.config/gh|\.claude|"
                       r"cookies|login data|logins\.json|key[34]\.db|\.mozilla|\.zen|BraveSoftware|chromium|\.pem$|\.key$|\.kdbx$|/proc/)", re.I)
HOME = os.path.expanduser("~")
GEO_AGENT = "obelisk-assistant/1.0 (desktop assistant; personal use)"


def as_list(v):
    return v if isinstance(v, list) else [v] if isinstance(v, dict) else []


def video_id(item):
    if isinstance(item, str):
        item = {"url": item}
    if not isinstance(item, dict):
        return ""
    for k in ("id", "url"):
        v = str(item.get(k) or "")
        if BARE_ID.match(v):
            return v
        m = VIDEO_ID.search(v)
        if m:
            return m.group(1)
    return ""


def key(kind, item):
    """Must match the panel's key for the same block (AiMessage.qml richKey)."""
    if kind == "video":
        return "video:" + video_id(item)
    if kind == "images":
        return "image:" + str(item.get("url") or item.get("path") or "")
    if kind == "map":
        return "map:" + "|".join(str(p.get("name") or p.get("query") or "") for p in as_list(item.get("places", [])) if isinstance(p, dict))
    if kind == "weather":
        return "weather:" + str(item.get("place") or "").strip().lower()
    if kind == "links":
        return "link:" + str(item.get("url") or "")
    if kind == "model":
        return "model:" + str(item.get("path") or "")
    if kind == "audio":
        return "audio:" + str(item.get("path") or "")
    if kind == "files":
        return "file:" + str(item.get("path") or "")
    return ""


def specs(text):
    """[(kind, item)] for every card block in an answer."""
    out = []
    for kind, body in BLOCK.findall(text or ""):
        try:
            data = json.loads(body)
        except ValueError:
            continue
        if kind == "map":
            if isinstance(data, list):
                data = {"places": data}
            if isinstance(data, dict):
                out.append(("map", data))
        elif kind == "video":
            out += [("video", d) for d in (data if isinstance(data, list) else [data])[:8] if d]
        else:
            out += [(kind, d) for d in as_list(data)[:12] if isinstance(d, dict)]
    for alt, url in MD_IMAGE.findall(text or ""):
        out.append(("images", {"url": url, "caption": alt}))
    return out


def sanitize_label(s):
    return re.sub(r"[^\w .,:;!?()'@#%&+=/-]", "", str(s or "Timer"))[:80] or "Timer"


class Rich:
    def __init__(self, folder):
        self.folder = os.path.join(folder, "rich")
        os.makedirs(self.folder, mode=0o700, exist_ok=True)
        self.geo_lock = threading.Lock()
        self.geo_last = 0.0
        self.shop = Shop(folder)

    # ---- small helpers --------------------------------------------------
    def path(self, name):
        return os.path.join(self.folder, name)

    def hashed(self, s):
        return hashlib.sha1(s.encode()).hexdigest()

    def cache_get(self, k, ttl):
        try:
            with open(self.path(self.hashed(k) + ".json")) as f:
                d = json.load(f)
            if time.time() - d.get("t", 0) < ttl:
                return d
        except (OSError, ValueError):
            pass
        return None

    def cache_put(self, k, d):
        d["t"] = int(time.time())
        tmp = self.path(self.hashed(k) + ".tmp")
        with open(tmp, "w") as f:
            json.dump(d, f)
        os.replace(tmp, self.path(self.hashed(k) + ".json"))
        return d

    def redraw(self, raw_bytes, name, width):
        """Re-draw any picture as a plain PNG of our own."""
        raw = self.path(name + ".raw")
        out = self.path(name + ".png")
        with open(raw, "wb") as f:
            f.write(raw_bytes)
        try:
            r = subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-protocol_whitelist", "file", "-i", raw, "-frames:v", "1",
                                "-vf", "scale='min(%d,iw)':-2" % width, out], timeout=25, capture_output=True)
        finally:
            os.remove(raw)
        return out if r.returncode == 0 and os.path.exists(out) else ""

    def pic_from_url(self, url, name, width):
        url = re.sub(r"^http://", "https://", url)
        data, kind, _ = fetch(url, IMAGE_LIMIT, "image/avif,image/webp,image/jpeg,image/png")
        if not kind.startswith("image/") or kind == "image/svg+xml" or len(data) < 300:
            return ""
        return self.redraw(data, name, width)

    def get_json(self, url, host_ok):
        if urllib.parse.urlsplit(url).hostname not in host_ok:
            raise OSError("host not allowed")
        req = urllib.request.Request(url, headers={"User-Agent": GEO_AGENT, "Accept": "application/json"})
        with urllib.request.urlopen(req, timeout=12) as r:
            return json.loads(r.read(1_000_000))

    # ---- geocoding (Nominatim, 1 request a second, cached for good) -----------
    def geocode(self, query):
        query = " ".join(str(query).split())[:120]
        if not query:
            return None
        k = "geo:" + query.lower()
        hit = self.cache_get(k, 90 * 86400)
        if hit is not None:
            return hit if hit.get("lat") is not None else None
        with self.geo_lock:
            wait = 1.1 - (time.time() - self.geo_last)
            if wait > 0:
                time.sleep(wait)
            self.geo_last = time.time()
            try:
                r = self.get_json("https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&q=" + urllib.parse.quote(query),
                                  {"nominatim.openstreetmap.org"})
            except (OSError, ValueError):
                return None
        if not r:
            self.cache_put(k, {"lat": None, "lon": None})
            return None
        d = {"lat": float(r[0]["lat"]), "lon": float(r[0]["lon"]), "label": str(r[0].get("display_name", ""))[:160]}
        return self.cache_put(k, d)

    # ---- the cards ---------------------------------------------------------
    def video(self, item, seen):
        vid = video_id(item)
        if not vid:
            return {"ok": False}
        cached = self.cache_get("video:" + vid, 14 * 86400)
        if cached and cached.get("file") and os.path.exists(cached["file"]):
            return cached
        d = {"ok": False, "id": vid, "url": "https://www.youtube.com/watch?v=" + vid}
        try:
            o = self.get_json("https://www.youtube.com/oembed?format=json&url=" + urllib.parse.quote("https://www.youtube.com/watch?v=" + vid, safe=""),
                              {"www.youtube.com"})
            d.update(title=str(o.get("title", ""))[:200], author=str(o.get("author_name", ""))[:100], ok=True)
        except (OSError, ValueError):
            return d
        for name in ("maxresdefault", "hqdefault", "mqdefault"):
            try:
                data, kind, _ = fetch("https://i.ytimg.com/vi/%s/%s.jpg" % (vid, name), IMAGE_LIMIT, "image/jpeg")
                if kind.startswith("image/") and len(data) > 2000:
                    f = self.redraw(data, "yt-" + vid, 720)
                    if f:
                        d["file"] = f
                        break
            except (OSError, ValueError):
                continue
        return self.cache_put("video:" + vid, d)

    def local_picture(self, p, name, width):
        p = os.path.realpath(os.path.expanduser(str(p)))
        if not os.path.isfile(p) or SENSITIVE.search(p) or os.path.splitext(p)[1].lower() not in IMAGE_EXT:
            return ""
        if os.path.getsize(p) > 40_000_000:
            return ""
        with open(p, "rb") as f:
            return self.redraw(f.read(), name, width)

    def image(self, item, seen):
        src = str(item.get("url") or item.get("path") or "")
        if not src:
            return {"ok": False}
        k = "image:" + src
        c = self.cache_get(k, 7 * 86400)
        if c and c.get("file") and os.path.exists(c["file"]):
            return c
        name = "img-" + self.hashed(src)[:16]
        try:
            if src.startswith("https://"):
                if not (Shop.seen(src, seen)):
                    return {"ok": False, "why": "not seen"}
                f = self.pic_from_url(src, name, 1400)
            else:
                f = self.local_picture(src, name, 1400)
        except (OSError, ValueError, subprocess.SubprocessError):
            f = ""
        return self.cache_put(k, {"ok": bool(f), "file": f}) if f else {"ok": False}

    def map(self, item, seen):
        out = []
        for p in as_list(item.get("places", []))[:12]:
            if not isinstance(p, dict):
                continue
            name = str(p.get("name") or p.get("query") or "")[:100]
            lat, lon = p.get("lat"), p.get("lon")
            ok = isinstance(lat, (int, float)) and isinstance(lon, (int, float)) and -85 <= lat <= 85 and -180 <= lon <= 180
            label = ""
            if not ok:
                g = self.geocode(p.get("query") or p.get("name") or "")
                if g:
                    lat, lon, label, ok = g["lat"], g["lon"], g.get("label", ""), True
            out.append({"name": name, "lat": lat if ok else None, "lon": lon if ok else None, "label": label, "ok": ok})
        return {"places": out}

    def weather(self, item, seen):
        place = str(item.get("place") or "").strip()
        k = "weather:" + place.lower()
        c = self.cache_get(k, 20 * 60)
        if c:
            return c
        g = self.geocode(place)
        if not g:
            return {"ok": False, "place": place}
        try:
            w = self.get_json("https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&timezone=auto&forecast_days=6"
                              "&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,relative_humidity_2m,is_day"
                              "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"
                              % (g["lat"], g["lon"]), {"api.open-meteo.com"})
        except (OSError, ValueError):
            return {"ok": False, "place": place}
        cur, day = w.get("current", {}), w.get("daily", {})
        days = []
        for i, date in enumerate(day.get("time", [])[:6]):
            days.append({"date": date, "code": day["weather_code"][i], "max": day["temperature_2m_max"][i],
                         "min": day["temperature_2m_min"][i], "rain": (day.get("precipitation_probability_max") or [None] * 6)[i]})
        d = {"ok": True, "place": place, "label": g.get("label", ""), "lat": g["lat"], "lon": g["lon"],
             "now": {"temp": cur.get("temperature_2m"), "feels": cur.get("apparent_temperature"), "code": cur.get("weather_code"),
                     "wind": cur.get("wind_speed_10m"), "humidity": cur.get("relative_humidity_2m"), "day": cur.get("is_day", 1)},
             "days": days, "sunrise": (day.get("sunrise") or [""])[0][-5:], "sunset": (day.get("sunset") or [""])[0][-5:]}
        return self.cache_put(k, d)

    def link(self, item, seen):
        url = str(item.get("url") or "")
        if not url.startswith("https://"):
            return {"ok": False}
        k = "link:" + url
        c = self.cache_get(k, 3 * 86400)
        if c:
            return c
        if not Shop.seen(url, seen):
            return {"ok": False, "why": "not seen"}
        d = {"ok": True, "title": "", "desc": "", "site": "", "file": ""}
        try:
            data, kind, final = fetch(url, PAGE_LIMIT, "text/html")
            if "html" in kind:
                text = data.decode("utf-8", "replace")
                import html as H
                metas = {}
                for tag in re.findall(r"<meta\b[^>]*>", text, re.I):
                    attrs = {a.lower(): H.unescape(x or y) for a, x, y in re.findall(r"""([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')""", tag)}
                    kk = (attrs.get("property") or attrs.get("name") or "").lower()
                    if kk and attrs.get("content"):
                        metas.setdefault(kk, attrs["content"])
                t = re.search(r"<title[^>]*>(.*?)</title>", text, re.S | re.I)
                d["title"] = (metas.get("og:title") or (H.unescape(t.group(1)).strip() if t else ""))[:200]
                d["desc"] = (metas.get("og:description") or metas.get("description") or "")[:300]
                d["site"] = (metas.get("og:site_name") or urllib.parse.urlsplit(final).hostname or "")[:60]
                image, _ = page_facts(text, final)
                if image:
                    try:
                        d["file"] = self.pic_from_url(image, "lk-" + self.hashed(url)[:16], 420)
                    except (OSError, ValueError, subprocess.SubprocessError):
                        pass
        except (OSError, ValueError, UnicodeError):
            d["ok"] = False
            return d
        return self.cache_put(k, d)

    def file(self, item, seen):
        p = os.path.realpath(os.path.expanduser(str(item.get("path") or "")))
        if not os.path.exists(p) or SENSITIVE.search(p):
            return {"ok": False}
        st = os.stat(p)
        d = {"ok": True, "name": os.path.basename(p) or p, "dir": os.path.dirname(p), "path": p, "isdir": os.path.isdir(p),
             "size": 0 if os.path.isdir(p) else st.st_size, "mtime": int(st.st_mtime), "file": ""}
        if not d["isdir"] and os.path.splitext(p)[1].lower() in IMAGE_EXT and st.st_size < 40_000_000:
            try:
                d["file"] = self.local_picture(p, "fl-" + self.hashed(p)[:16], 320)
            except (OSError, subprocess.SubprocessError):
                pass
        return d

    def model(self, item, seen):
        p = os.path.realpath(os.path.expanduser(str(item.get("path") or "")))
        if not os.path.isfile(p) or SENSITIVE.search(p) or os.path.splitext(p)[1].lower() not in MODEL_EXT or os.path.getsize(p) > 200_000_000:
            return {"ok": False}
        out = self.path("m2-" + self.hashed("%s:%s" % (p, os.path.getmtime(p)))[:16] + ".glb")
        anims = out + ".anim.json"
        if not (os.path.exists(out) and os.path.exists(anims)):
            if not to_glb(p, out):
                return {"ok": False}
            found = take_animations(out)
            with open(anims, "w") as f:
                json.dump(found, f)
        with open(anims) as f:
            return {"ok": True, "file": out, "anims": json.load(f)}

    def audio(self, item, seen):
        p = os.path.realpath(os.path.expanduser(str(item.get("path") or "")))
        if not os.path.isfile(p) or SENSITIVE.search(p) or os.path.splitext(p)[1].lower() not in AUDIO_EXT or os.path.getsize(p) > 100_000_000:
            return {"ok": False}
        try:
            # The first ten minutes at most, as plain samples: enough for the length and the waveform.
            r = subprocess.run(["ffmpeg", "-loglevel", "error", "-protocol_whitelist", "file,pipe", "-i", p, "-t", "600", "-ac", "1", "-ar", "4000", "-f", "s16le", "-"],
                               capture_output=True, timeout=30)
        except (OSError, subprocess.SubprocessError):
            return {"ok": False}
        samples = array.array("h", r.stdout[:len(r.stdout) // 2 * 2])
        if not samples:
            return {"ok": False}
        bars = 56
        step = max(1, len(samples) // bars)
        peaks = [max(map(abs, samples[i:i + step])) for i in range(0, step * bars, step) if i < len(samples)]
        top = max(peaks) or 1
        return {"ok": True, "path": p, "seconds": round(len(samples) / 4000, 2), "peaks": [round(x / top, 2) for x in peaks]}

    def look_up(self, kind, item, seen):
        fn = {"video": self.video, "images": self.image, "map": self.map, "weather": self.weather, "links": self.link, "files": self.file, "model": self.model, "audio": self.audio}[kind]
        return fn(item, seen)

    # ---- timers: real systemd user timers, so they survive the shell ----------
    def set_timers(self, text):
        """Schedule every ```timer block that has no end yet. Returns the text with end/unit written in, or None."""
        changed = [False]

        def one(m):
            try:
                d = json.loads(m.group(1))
            except ValueError:
                return m.group(0)
            if not isinstance(d, dict) or d.get("end"):
                return m.group(0)
            try:
                secs = int(float(d.get("minutes", 0)) * 60 + float(d.get("seconds", 0)))
            except (TypeError, ValueError):
                return m.group(0)
            if not 5 <= secs <= 24 * 3600:
                return m.group(0)
            label = sanitize_label(d.get("label"))
            unit = "obelisk-timer-" + uuid.uuid4().hex[:8]
            r = subprocess.run(["systemd-run", "--user", "--quiet", "--on-active=%ds" % secs, "--unit=" + unit, "--description=Assistant timer: " + label,
                                "notify-send", "-a", "Assistant", "-u", "normal", "-i", "alarm-clock", "--", "Timer finished", label],
                               capture_output=True, timeout=10)
            if r.returncode != 0:
                return m.group(0)
            changed[0] = True
            return "```timer\n" + json.dumps({"label": label, "seconds": secs, "end": int(time.time()) + secs, "unit": unit}) + "\n```"
        new = TIMER.sub(one, text)
        return new if changed[0] else None
