"""Product pictures and live prices for shopping cards.

Only addresses that turned up in this chat's own search or browsing results (or
that the user typed) are ever fetched, so an address made up to carry private
data out is never requested. Public https only; the panel shows local copies.
"""
import hashlib
import html
import ipaddress
import json
import os
import re
import socket
import subprocess
import time
import urllib.parse
import urllib.request

AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36"
BLOCK = re.compile(r"```products\s*\n(.*?)```", re.S)
PAGE_LIMIT = 2_500_000
IMAGE_LIMIT = 6_000_000


def products(text):
    out = []
    for body in BLOCK.findall(text or ""):
        try:
            items = json.loads(body)
        except ValueError:
            continue
        out += [p for p in items if isinstance(p, dict) and str(p.get("url", "")).startswith("https://")] if isinstance(items, list) else []
    return out[:12]


def public(url):
    """https to an ordinary internet address, nothing on this machine or network."""
    u = urllib.parse.urlsplit(url)
    if u.scheme != "https" or not u.hostname or u.username or u.port not in (None, 443):
        return False
    try:
        found = socket.getaddrinfo(u.hostname, 443, proto=socket.IPPROTO_TCP)
    except OSError:
        return False
    return bool(found) and all(ipaddress.ip_address(a[4][0].split("%")[0]).is_global for a in found)


class Checked(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not public(newurl):
            raise OSError("redirected somewhere private")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def fetch(url, limit, accept):
    if not public(url):
        raise OSError("not a public web address")
    url = urllib.parse.quote(url, safe=":/?&=%#+,;@!$'()*[]~-._")
    req = urllib.request.Request(url, headers={"User-Agent": AGENT, "Accept": accept, "Accept-Language": "fi,en;q=0.8"})
    with urllib.request.build_opener(Checked).open(req, timeout=12) as r:
        return r.read(limit), r.headers.get_content_type(), r.geturl()


def page_facts(text, base):
    """(picture address, price text) a shop page states about itself."""
    metas = {}
    for tag in re.findall(r"<meta\b[^>]*>", text, re.I):
        attrs = {k.lower(): html.unescape(a or b) for k, a, b in re.findall(r"""([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')""", tag)}
        key = (attrs.get("property") or attrs.get("name") or attrs.get("itemprop") or "").lower()
        if key and attrs.get("content"):
            metas.setdefault(key, attrs["content"])
    image = metas.get("og:image") or metas.get("og:image:secure_url") or metas.get("twitter:image") or metas.get("image")
    price = metas.get("product:price:amount") or metas.get("og:price:amount") or metas.get("price")
    currency = metas.get("product:price:currency") or metas.get("og:price:currency") or metas.get("pricecurrency")

    def walk(node):
        nonlocal image, price, currency
        if isinstance(node, list):
            for n in node:
                walk(n)
        elif isinstance(node, dict):
            kind = str(node.get("@type", ""))
            if "Product" in kind:
                pic = node.get("image")
                pic = pic[0] if isinstance(pic, list) and pic else pic
                pic = pic.get("url") if isinstance(pic, dict) else pic
                image = image or (pic if isinstance(pic, str) else None)
                offers = node.get("offers")
                offers = offers[0] if isinstance(offers, list) and offers else offers
                if isinstance(offers, dict):
                    price = price or offers.get("price") or offers.get("lowPrice")
                    currency = currency or offers.get("priceCurrency")
            for v in node.values():
                if isinstance(v, (dict, list)):
                    walk(v)

    for body in re.findall(r"""<script[^>]+application/ld\+json[^>]*>(.*?)</script>""", text, re.S | re.I):
        try:
            walk(json.loads(body.strip()))
        except ValueError:
            pass
    shown = ""
    if price not in (None, ""):
        p = str(price).replace(",", ".").strip()
        if re.fullmatch(r"\d{1,7}(\.\d{1,2})?", p) and float(p) > 0:
            shown = p.replace(".00", "") + " " + {"EUR": "€", "USD": "$", "GBP": "£", None: "€"}.get(currency, str(currency)[:4])
    return (urllib.parse.urljoin(base, image) if image else ""), shown


class Shop:
    def __init__(self, folder):
        self.folder = os.path.join(folder, "thumbs")
        os.makedirs(self.folder, mode=0o700, exist_ok=True)

    def key(self, url):
        return hashlib.sha1(url.encode()).hexdigest()

    def cached(self, url):
        try:
            with open(os.path.join(self.folder, self.key(url) + ".json")) as f:
                d = json.load(f)
        except (OSError, ValueError):
            return None
        # Prices go stale; pictures stay.
        if time.time() - d.get("t", 0) > 6 * 3600:
            d["price"] = ""
        return d

    @staticmethod
    def seen(url, text):
        trimmed = url.rstrip("/")
        return bool(trimmed) and re.search(re.escape(trimmed) + r"/?(?=$|[\s\"'<>)\]},\\|])", text) is not None

    def picture(self, url, name):
        url = re.sub(r"^http://", "https://", url)
        data, kind, _ = fetch(url, IMAGE_LIMIT, "image/avif,image/webp,image/jpeg,image/png")
        if not kind.startswith("image/") or kind == "image/svg+xml" or len(data) < 500:
            return ""
        raw = os.path.join(self.folder, name + ".raw")
        out = os.path.join(self.folder, name + ".png")
        with open(raw, "wb") as f:
            f.write(data)
        # Re-drawn small, so the panel only ever opens a plain picture we made.
        try:
            r = subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-protocol_whitelist", "file", "-i", raw, "-frames:v", "1",
                                "-vf", "scale='min(360,iw)':'min(360,ih)':force_original_aspect_ratio=decrease", out],
                               timeout=20, capture_output=True)
        finally:
            os.remove(raw)
        return out if r.returncode == 0 else ""

    def look_up(self, item, seen):
        """Fetch one product's picture and price. Returns what the panel needs, or None if nothing may be fetched."""
        url, hint = str(item.get("url", "")), str(item.get("image", ""))
        old = self.cached(url)
        if old and old.get("file") and old.get("price"):
            return old
        page_ok, hint_ok = self.seen(url, seen), hint.startswith("https://") and self.seen(hint, seen)
        if not page_ok and not hint_ok:
            return old
        image, price = "", ""
        if page_ok:
            try:
                data, kind, final = fetch(url, PAGE_LIMIT, "text/html")
                if "html" in kind:
                    image, price = page_facts(data.decode("utf-8", "replace"), final)
            except (OSError, ValueError, UnicodeError):
                pass
        file = ""
        for candidate in [image] + ([hint] if hint_ok else []):
            if candidate and not file:
                try:
                    file = self.picture(candidate, self.key(url))
                except (OSError, ValueError, subprocess.SubprocessError):
                    pass
        d = {"t": int(time.time()), "file": file or (old or {}).get("file", ""), "price": price}
        with open(os.path.join(self.folder, self.key(url) + ".json"), "w") as f:
            json.dump(d, f)
        return d
