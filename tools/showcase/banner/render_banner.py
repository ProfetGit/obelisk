#!/usr/bin/env python3
"""Renders Banner.qml frame by frame (exact 60 fps steps, 2x supersampled) inside a
hidden nested KWin, then writes the README banner as an animated WebP and an MP4.

    render_banner.py [--out DIR] [--width 1600] [--quality 82] [--seconds N]"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.realpath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "../../.."))
OUT = os.environ.get("SHOWCASE_OUT", "/tmp/claude-1000/obelisk-showcase")
W, H, SS, FPS = 1600, 480, 2, 60


def inner(master, seconds):
    from PyQt6.QtCore import QUrl, Qt
    from PyQt6.QtGui import QGuiApplication, QImage
    from PyQt6.QtQuick import QQuickView

    from PyQt6.QtGui import QSurfaceFormat
    fmt = QSurfaceFormat.defaultFormat()
    fmt.setSamples(8)
    QSurfaceFormat.setDefaultFormat(fmt)
    app = QGuiApplication(sys.argv)
    view = QQuickView()
    view.setFlags(Qt.WindowType.FramelessWindowHint)
    view.rootContext().setContextProperty("shaderPath", os.path.join(REPO, "wallpaper/shaders/flow.frag.qsb"))
    view.setSource(QUrl.fromLocalFile(os.path.join(HERE, "Banner.qml")))
    if view.status() != QQuickView.Status.Ready:
        for e in view.errors():
            print(e.toString(), file=sys.stderr)
        sys.exit(1)
    view.resize(W, H)
    view.show()
    for _ in range(60):
        app.processEvents()
    root = view.rootObject()
    frames = round(seconds * FPS)
    ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgra",
                           "-s", f"{W * SS}x{H * SS}", "-r", str(FPS), "-i", "-",
                           "-vf", f"scale={W}:{H}:flags=lanczos", "-c:v", "libx264", "-preset", "slow",
                           "-crf", "8", "-pix_fmt", "yuv444p", master], stdin=subprocess.PIPE)
    for i in range(frames):
        root.setProperty("t", i / FPS)
        app.processEvents()
        img = view.grabWindow().convertToFormat(QImage.Format.Format_ARGB32)
        if i == 0:
            print(f"grab {img.width()}x{img.height()} dpr {img.devicePixelRatio()}", file=sys.stderr)
        if img.width() != W * SS:
            img = img.scaled(W * SS, H * SS, Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation)
        ff.stdin.write(img.constBits().asstring(img.sizeInBytes()))
    ff.stdin.close()
    ff.wait()


def main():
    a = sys.argv[1:]
    if a and a[0] == "inner":
        inner(a[1], float(a[2]))
        return
    out = a[a.index("--out") + 1] if "--out" in a else os.path.join(OUT, "media")
    width = int(a[a.index("--width") + 1]) if "--width" in a else W
    quality = a[a.index("--quality") + 1] if "--quality" in a else "82"
    seconds = float(a[a.index("--seconds") + 1]) if "--seconds" in a else 10.0
    os.makedirs(out, exist_ok=True)
    master = os.path.join(OUT, "banner-master.mkv")
    env = {k: v for k, v in os.environ.items() if k not in ("WAYLAND_DISPLAY", "DISPLAY")}
    env.update({"QT_QPA_PLATFORM": "wayland", "KWIN_WAYLAND_NO_PERMISSION_CHECKS": "1", "QT_SCALE_FACTOR": str(SS)})
    cmd = ["timeout", "900", "dbus-run-session", "--", "kwin_wayland", "--virtual", "--width", str(W * SS + 200),
           "--height", str(H * SS + 200),
           "--socket", "obelisk-banner", "--exit-with-session",
           f"python3 {os.path.realpath(__file__)} inner {master} {seconds}"]
    subprocess.run(cmd, env=env, stdout=subprocess.DEVNULL, stderr=open(os.path.join(OUT, "banner.log"), "w"))
    h = round(width * H / W / 2) * 2
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", master, "-vf", f"scale={width}:{h}:flags=lanczos",
                    "-c:v", "libwebp_anim", "-lossless", "0", "-quality", quality, "-compression_level", "6",
                    "-loop", "0", "-r", str(FPS), os.path.join(out, "banner.webp")], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", master, "-vf", f"scale={width}:{h}:flags=lanczos",
                    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                    os.path.join(out, "banner.mp4")], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", "1.0", "-i", master, "-frames:v", "1",
                    os.path.join(out, "banner.png")], check=True)
    for f in ("banner.webp", "banner.mp4", "banner.png"):
        p = os.path.join(out, f)
        print(f"{p}  {os.path.getsize(p) / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
