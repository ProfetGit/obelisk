#!/usr/bin/env python3
"""Turns raw showcase recordings into README media: scaled to WIDTH, with Obelisk
style key hints from the scene's event list, as 60 fps animated WebP and MP4.

    export.py <scene> [<scene> ...] [--width 1280] [--quality 80] [--out DIR]"""
import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAW = os.path.join(os.environ.get("SHOWCASE_OUT", "/tmp/claude-1000/obelisk-showcase"), "raw")
FONT = "/usr/share/fonts/inter/Inter.ttc"
SS = 3

# Camera per scene, in source pixels (2560x1440): crop size, start position, then
# moves (when, seconds, x, y). "when" is a time or the label of a key hint, so a
# pan follows the action. Moves ease in and out.
TRIM = {"welcome": 0.75}
END = {"power": 15.0}
HINT_TOP = {"wallpaper"}
SEARCH = {"files": 4.0}

CAMERA = {
    "launcher": {"size": (1440, 810), "at": (560, 0)},
    "control": {"size": (1440, 810), "at": (1120, 0)},
    "settings": {"size": (1440, 810), "at": (560, 325)},
    "files": {"size": (1440, 810), "at": (560, 335)},
    "power": {"size": (1440, 810), "at": (560, 315)},
}


def camera_expr(cam, events):
    x, y = cam["at"]
    segs = []
    for when, dur, nx, ny in cam.get("moves", []):
        t = when if isinstance(when, (int, float)) else next(e["t"] for e in events if e.get("key") == when)
        segs.append((t, dur, x, y, nx, ny))
        x, y = nx, ny

    def axis(i0, i1, final):
        e = str(final)
        for t, d, *pts in reversed(segs):
            a, b = pts[i0], pts[i1]
            u = f"clip((t-{t:.3f})/{d:.3f}\\,0\\,1)"
            e = f"if(lt(t\\,{t:.3f})\\,{a}\\,if(lt(t\\,{t + d:.3f})\\,{a}+({b - a})*({u})*({u})*(3-2*({u}))\\,{e}))"
        return e
    return axis(0, 2, x), axis(1, 3, y)


def font(size, weight):
    return ImageFont.truetype(FONT, size * SS, index=12 if weight >= 600 else 10)


def keycap_png(label, path, scale):
    """A floating pill like the bar's islands: dark fall, hairline edge, soft shadow,
    each key in its own cap, '+' between them."""
    keys = [k.strip() for k in label.split("+")]
    h = round(44 * scale)
    pad = round(10 * scale)
    gap = round(8 * scale)
    capf = font(round(17 * scale), 600)
    plusf = font(round(15 * scale), 500)
    d0 = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    caps = []
    for k in keys:
        tw = d0.textlength(k, font=capf) / SS
        caps.append((k, max(round(30 * scale), round(tw + 22 * scale))))
    plus_w = round(d0.textlength("+", font=plusf) / SS)
    inner = sum(w for _, w in caps) + (len(caps) - 1) * (plus_w + 2 * gap)
    W = inner + 2 * pad
    margin = round(24 * scale)
    img = Image.new("RGBA", ((W + 2 * margin) * SS, (h + 2 * margin) * SS), (0, 0, 0, 0))
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([margin * SS, (margin + 4 * scale) * SS, (margin + W) * SS, (margin + h + 4 * scale) * SS],
                                         radius=14 * scale * SS, fill=(0, 0, 0, 150))
    img = Image.alpha_composite(img, sh.filter(ImageFilter.GaussianBlur(12 * scale * SS)))
    d = ImageDraw.Draw(img)
    x0, y0 = margin * SS, margin * SS
    d.rounded_rectangle([x0, y0, x0 + W * SS, y0 + h * SS], radius=14 * scale * SS, fill=(22, 22, 25, 236),
                        outline=(255, 255, 255, 26), width=max(1, round(scale * SS)))
    x = x0 + pad * SS
    cy = y0 + h * SS / 2
    ch = round(28 * scale) * SS
    for i, (k, w) in enumerate(caps):
        d.rounded_rectangle([x, cy - ch / 2, x + w * SS, cy + ch / 2], radius=8 * scale * SS, fill=(40, 40, 46, 255),
                            outline=(255, 255, 255, 30), width=max(1, round(scale * SS)))
        d.text((x + w * SS / 2, cy - 1 * SS), k, font=capf, fill=(236, 236, 240, 255), anchor="mm")
        x += w * SS
        if i < len(caps) - 1:
            x += gap * SS
            d.text((x + plus_w * SS / 2, cy - 1 * SS), "+", font=plusf, fill=(140, 140, 150, 255), anchor="mm")
            x += (plus_w + gap) * SS
    img = img.resize((img.width // SS, img.height // SS), Image.LANCZOS)
    img.save(path)
    return img.size, margin


def motion_start(src, t, window=1.6):
    """Seconds after t where the picture starts moving steadily (5 changed frames in a
    row); small ticking things like a progress bar change less often than that."""
    r = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{max(0, t - 0.2):.3f}", "-t", f"{window + 0.2:.3f}", "-i", src,
                        "-f", "framemd5", "-"], capture_output=True, text=True)
    h = [l.split(",")[-1].strip() for l in r.stdout.splitlines() if l and not l.startswith("#")]
    ch = [i for i in range(1, len(h)) if h[i] != h[i - 1]]
    for i in ch:
        if all(j in ch for j in range(i, i + 5)):
            return max(0.0, (i - 1) / 60 - 0.2)
    return None


def export(scene, width, quality, out_dir):
    src = os.path.join(RAW, scene + ".mkv")
    meta = json.load(open(os.path.join(RAW, scene + ".json")))
    trim = TRIM.get(scene, 0.0)
    for ev in meta["events"]:
        if "key" in ev:
            d = motion_start(src, ev["t"], SEARCH.get(scene, 0.8))
            if d is not None and d >= 0.05:
                ev["t"] = round(ev["t"] + d - 0.12, 3)
                print(f"  {scene}: '{ev['key']}' hint moved {d:+.2f}s to {ev['t']:.2f}s")
    tmp = os.path.join(RAW, "overlays")
    os.makedirs(tmp, exist_ok=True)
    os.makedirs(out_dir, exist_ok=True)
    height = round(width * 9 / 16 / 2) * 2
    scale = width / 1280
    inputs = ["-ss", f"{trim:.3f}", "-i", src]
    for ev in meta["events"]:
        ev["t"] = round(ev["t"] - trim, 3)
    meta["length"] = round(min(meta["length"], END.get(scene, 1e9)) - trim, 3)
    cam = CAMERA.get(scene)
    if cam:
        cx, cy = camera_expr(cam, meta["events"])
        cw, ch = cam["size"]
        chains = [f"[0:v]crop=w={cw}:h={ch}:x='{cx}':y='{cy}':exact=1,scale={width}:{height}:flags=lanczos,setsar=1[v0]"]
    else:
        chains = [f"[0:v]scale={width}:{height}:flags=lanczos,setsar=1[v0]"]
    last = "v0"
    n = 0
    for ev in meta["events"]:
        if "key" not in ev:
            continue
        n += 1
        png = os.path.join(tmp, f"{scene}-{n}.png")
        (w, h), margin = keycap_png(ev["key"], png, scale)
        t, dur = ev["t"], ev["dur"]
        inputs += ["-loop", "1", "-framerate", "60", "-t", f"{dur + 0.5:.3f}", "-i", png]
        chains.append(f"[{n}:v]format=rgba,fade=t=in:st=0:d=0.16:alpha=1,"
                      f"fade=t=out:st={dur + 0.26:.3f}:d=0.24:alpha=1,setpts=PTS+{t:.3f}/TB[k{n}]")
        x = round(28 * scale) - margin
        y_end = (round(64 * scale) - margin) if scene in HINT_TOP else height - h - round(28 * scale) + margin
        rise = round(10 * scale)
        chains.append(f"[{last}][k{n}]overlay=x={x}:y='{y_end}+{rise}*max(0\\,1-(t-{t:.3f})/0.22)':"
                      f"eval=frame:eof_action=pass[o{n}]")
        last = f"o{n}"
    graph = ";".join(chains)
    base = os.path.join(out_dir, scene)
    common = ["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", graph, "-map", f"[{last}]", "-r", "60",
              "-t", f"{meta['length']:.3f}"]
    subprocess.run(common + ["-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
                             "-movflags", "+faststart", base + ".mp4"], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", base + ".mp4", "-c:v", "libwebp_anim", "-lossless", "0",
                    "-quality", str(quality), "-compression_level", "6", "-preset", "default", "-loop", "0",
                    "-r", "60", base + ".webp"], check=True)
    for ext in ("mp4", "webp"):
        p = f"{base}.{ext}"
        print(f"{p}  {os.path.getsize(p) / 1e6:.1f} MB")


if __name__ == "__main__":
    a = sys.argv[1:]
    width = int(a[a.index("--width") + 1]) if "--width" in a else 1280
    quality = int(a[a.index("--quality") + 1]) if "--quality" in a else 80
    out = a[a.index("--out") + 1] if "--out" in a else os.path.join(RAW, "..", "media")
    skip = {a[i + 1] for i, x in enumerate(a) if x.startswith("--")}
    for scene in [x for x in a if not x.startswith("--") and x not in skip]:
        export(scene, width, quality, out)
