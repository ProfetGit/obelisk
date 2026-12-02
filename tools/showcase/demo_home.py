#!/usr/bin/env python3
"""Builds a clean demo home for the showcase recordings: the real Obelisk config
and KDE look, but invented files, a generated cover, no personal apps or history."""
import json
import math
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageFilter

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.realpath(__file__)), "../.."))
REAL = os.path.expanduser("~")
CFG_FILES = ["kdeglobals", "kwinrc", "darklyrc", "kwinrulesrc", "kcminputrc", "kglobalshortcutsrc",
             "gtk-3.0/settings.ini", "gtk-4.0/settings.ini", "gtk-3.0/gtk.css", "gtk-4.0/gtk.css",
             "alacritty/alacritty.toml", "starship.toml", "fish/config.fish",
             "fastfetch/config.jsonc", "fastfetch/obelisk.txt", "fontconfig/fonts.conf",
             "obelisk/colors.json", "obelisk/app-colours.json"]
LINK_DATA = ["icons", "color-schemes", "kwin", "konsole"]
SHOW_APPS = {"obelisk-files", "zen", "firefox", "Alacritty", "org.kde.konsole", "org.kde.kate",
             "org.gnome.TextEditor", "org.kde.gwenview", "mpv", "org.kde.haruna", "obsidian", "blender",
             "org.godotengine.Godot", "steam", "net.lutris.Lutris", "com.obsproject.Studio", "org.kde.ark",
             "org.gnome.Calculator", "org.kde.spectacle", "systemsettings", "org.kde.filelight",
             "org.kde.plasma-systemmonitor", "vscodium-wayland", "org.gnome.Papers", "org.kde.partitionmanager",
             "org.pulseaudio.pavucontrol", "btop", "org.gnome.Loupe", "org.kde.kcalc", "kitty"}


def mirror_share(root):
    """/usr/share as symlinks, except applications/, which only gets SHOW_APPS: the
    launcher sees a tidy, neutral set of apps and nothing from the real machine."""
    if os.path.isdir(root):
        shutil.rmtree(root)
    os.makedirs(os.path.join(root, "applications"))
    for name in os.listdir("/usr/share"):
        if name != "applications":
            os.symlink(os.path.join("/usr/share", name), os.path.join(root, name))
    for fn in os.listdir("/usr/share/applications"):
        if fn.startswith("kcm_") or fn[:-8] in SHOW_APPS or not fn.endswith(".desktop"):
            os.symlink(os.path.join("/usr/share/applications", fn), os.path.join(root, "applications", fn))
    return root


def hidden_apps():
    out = []
    for d in ("/usr/local/share/applications", "/usr/share/applications"):
        if not os.path.isdir(d):
            continue
        for fn in sorted(os.listdir(d)):
            if fn.endswith(".desktop") and fn[:-8] not in SHOW_APPS and not fn.startswith("kcm_"):
                out.append(fn[:-8])
    return out


def field(w, h, seed, warp=2.0):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w] / max(w, h)
    v = np.zeros((h, w))
    for _ in range(6):
        fx, fy = rng.uniform(1.0, 4.5, 2)
        px, py = rng.uniform(0, math.tau, 2)
        v += np.sin((x * fx + np.sin(y * fy * warp + py) * 0.35) * math.tau + px)
    return (v - v.min()) / (v.max() - v.min())


def palette_image(w, h, seed, stops):
    t = field(w, h, seed)
    stops = np.array(stops, dtype=float)
    pos = np.linspace(0, 1, len(stops))
    rgb = np.stack([np.interp(t, pos, stops[:, c]) for c in range(3)], -1)
    grain = np.random.default_rng(seed + 9).normal(0, 2.2, rgb.shape)
    img = Image.fromarray(np.clip(rgb + grain, 0, 255).astype(np.uint8))
    return img.filter(ImageFilter.GaussianBlur(0.6))


PICTURES = [
    ("Harbour at dusk.jpg", [(14, 18, 30), (58, 74, 112), (214, 132, 98), (250, 214, 170)]),
    ("Moss and stone.jpg", [(12, 16, 12), (46, 70, 44), (130, 160, 104), (220, 224, 196)]),
    ("Glacier.jpg", [(8, 14, 22), (34, 82, 110), (112, 176, 196), (234, 244, 248)]),
    ("Ember.jpg", [(14, 8, 8), (90, 30, 24), (208, 110, 70), (252, 206, 150)]),
    ("Violet hour.jpg", [(12, 10, 20), (64, 44, 110), (176, 112, 178), (244, 206, 222)]),
    ("Graphite.jpg", [(10, 10, 12), (44, 46, 54), (122, 126, 138), (214, 216, 222)]),
    ("Dunes.jpg", [(28, 18, 12), (122, 80, 46), (214, 170, 112), (246, 228, 196)]),
    ("Night lake.jpg", [(4, 6, 12), (18, 34, 60), (60, 104, 150), (180, 210, 236)]),
    ("Aurora.jpg", [(6, 10, 14), (24, 92, 84), (92, 196, 160), (196, 240, 214)]),
    ("Copper.jpg", [(20, 12, 8), (98, 56, 30), (190, 122, 72), (238, 196, 150)]),
]

DOCS = {
    "Documents": ["Budget 2026.ods", "Trip plan.md", "Lease agreement.pdf", "Recipes.odt",
                  "Notes.txt", "Invoices", "Taxes", "Manuals"],
    "Music": ["Lumen Fields", "Slow Weather", "Low Tide Hours.flac", "Paper Lanterns.flac",
              "Glass Harbor.flac", "North Window.mp3"],
    "Downloads": ["obelisk-wallpapers.zip", "font-pack.tar.gz", "manual.pdf", "setup-notes.txt"],
    "Videos": ["Holiday 2026.mkv", "Timelapse.mp4", "Screencasts"],
    "Projects": ["obelisk", "website", "notes.md"],
    "Desktop": [],
}


def write_files(home):
    pics = os.path.join(home, "Pictures")
    os.makedirs(pics, exist_ok=True)
    for i, (name, stops) in enumerate(PICTURES):
        palette_image(1600, 1000, 11 + i * 7, stops).save(os.path.join(pics, name), quality=90)
    os.makedirs(os.path.join(pics, "Wallpapers"), exist_ok=True)
    os.makedirs(os.path.join(pics, "Screenshots"), exist_ok=True)
    for folder, names in DOCS.items():
        d = os.path.join(home, folder)
        os.makedirs(d, exist_ok=True)
        for n in names:
            p = os.path.join(d, n)
            if "." in n:
                with open(p, "w") as f:
                    f.write("Obelisk demo file\n" * 40)
            else:
                os.makedirs(p, exist_ok=True)
                for k in range(3):
                    open(os.path.join(p, f"item {k + 1}.txt"), "w").close()
    cover = palette_image(600, 600, 404, [(16, 22, 40), (40, 88, 130), (230, 150, 110), (252, 232, 200)])
    cover.save(os.path.join(home, ".cache", "demo-cover.png"))


def build(home, settings_over=None):
    if os.path.isdir(home):
        shutil.rmtree(home)
    cfg = os.path.join(home, ".config")
    data = os.path.join(home, ".local", "share")
    for d in (cfg, data, os.path.join(home, ".cache"), os.path.join(home, ".local", "state"),
              os.path.join(cfg, "quickshell")):
        os.makedirs(d, exist_ok=True)
    for rel in CFG_FILES:
        src = os.path.join(REAL, ".config", rel)
        if os.path.exists(src):
            dst = os.path.join(cfg, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(src, dst)
    os.symlink(REPO, os.path.join(cfg, "quickshell", "obelisk"))
    ff = os.path.join(cfg, "fastfetch", "config.jsonc")
    if os.path.exists(ff):
        t = open(ff).read()
        t = t.replace("{user-name}", "you").replace("{host-name}", "obelisk")
        t = "\n".join(l for l in t.split("\n") if '"type": "memory"' not in l and '"type": "disk"' not in l)
        with open(ff, "w") as f:
            f.write(t)
    for rel in LINK_DATA:
        src = os.path.join(REAL, ".local", "share", rel)
        if os.path.exists(src):
            os.symlink(src, os.path.join(data, rel))
    apps = os.path.join(data, "applications")
    os.makedirs(apps, exist_ok=True)
    shutil.copy2(os.path.join(REPO, "files", "data", "obelisk-files.desktop"), apps)
    with open(os.path.join(cfg, "mimeapps.list"), "w") as f:
        f.write("[Default Applications]\ninode/directory=obelisk-files.desktop\n")

    s = json.load(open(os.path.join(REAL, ".config", "obelisk", "settings.json")))
    s.update({
        "favourites": ["obelisk-files", "Alacritty", "zen"],
        "pinned": ["applications:" + a + ".desktop" for a in ("obelisk-files", "zen", "Alacritty", "org.kde.kate", "org.kde.gwenview", "obsidian", "blender")],
        "hiddenApps": [], "mutedApps": [], "silencedApps": [], "silencedKinds": [],
        "wallpaper": "flow:silk-graphite", "wallpaperRecent": [], "wallpaperScreens": {},
        "wallpaperSlideshow": 0, "wallpaperSlideshowFolder": "", "wallpaperMotion": False,
        "welcome": False, "dnd": False, "dndUntil": 0, "notifSound": False,
        "sleepWhenGaming": False, "appsFollowAccent": True, "accentFromWallpaper": True,
        "webSearch": "https://duckduckgo.com/?q=%s",
    })
    if settings_over:
        s.update(settings_over)
    with open(os.path.join(cfg, "obelisk", "settings.json"), "w") as f:
        json.dump(s, f, indent=4)
    for fn in ("usage.json", "files.json"):
        with open(os.path.join(cfg, "obelisk", fn), "w") as f:
            f.write("{}")
    write_audio(cfg, home)
    write_files(home)
    return home


PIPEWIRE_CONF = """context.objects = [
    { factory = adapter
      args = { factory.name = support.null-audio-sink node.name = "demo-speakers"
               node.description = "Speakers" media.class = "Audio/Sink"
               audio.position = [ FL FR ] monitor.channel-volumes = true } }
    { factory = adapter
      args = { factory.name = support.null-audio-sink node.name = "demo-mic"
               node.description = "Microphone" media.class = "Audio/Source"
               audio.position = [ FL FR ] monitor.channel-volumes = true } }
]
"""
WIREPLUMBER_CONF = """wireplumber.profiles = {
  main = {
    hardware.audio = disabled
    hardware.bluetooth = disabled
    hardware.video-capture = disabled
  }
}
wireplumber.settings = {
  device.restore-routes = false
  node.stream.restore-props = false
}
"""


def write_audio(cfg, home):
    """A private PipeWire graph for the demo: one "Speakers", one "Microphone", no
    real devices (so nothing of the real machine's audio shows up)."""
    for rel, text in (("pipewire/pipewire.conf.d/obelisk-demo.conf", PIPEWIRE_CONF),
                      ("wireplumber/wireplumber.conf.d/obelisk-demo.conf", WIREPLUMBER_CONF)):
        p = os.path.join(cfg, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(text)
    import subprocess
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-t", "300",
                    os.path.join(home, ".cache", "silence.wav")], check=True)


if __name__ == "__main__":
    print(build(sys.argv[1], json.loads(sys.argv[2]) if len(sys.argv) > 2 else None))
