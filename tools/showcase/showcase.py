#!/usr/bin/env python3
"""Records README showcase clips of Obelisk in a hidden nested KWin session.

    showcase.py record <scene> [--size 2560x1440]   -> $OUT/raw/<scene>.mkv + .json
    showcase.py list

Nothing appears on the real screens and nothing touches the real keyboard or mouse:
the shell runs with a throw-away demo home (demo_home.py) inside `kwin_wayland
--virtual` on its own D-Bus, is driven through its IPC by process id, and the screen
is taken from KWin as a PipeWire stream (kwin-screencast) at 60 fps."""
import json
import os
import shutil
import signal
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.realpath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "../.."))
OUT = os.environ.get("SHOWCASE_OUT", "/tmp/claude-1000/obelisk-showcase")
BUILD = os.path.join(OUT, "build")
COVER_TITLE = ("Glass Harbor", "Lumen Fields", "Low Tide Hours", "241")


def build_screencast():
    exe = os.path.join(BUILD, "kwin-screencast")
    src = os.path.join(HERE, "kwin-screencast.c")
    if os.path.exists(exe) and os.path.getmtime(exe) > os.path.getmtime(src):
        return exe
    os.makedirs(BUILD, exist_ok=True)
    xml = "/usr/share/plasma-wayland-protocols/zkde-screencast-unstable-v1.xml"
    h = os.path.join(BUILD, "zkde-screencast-unstable-v1-client-protocol.h")
    c = os.path.join(BUILD, "zkde-screencast-protocol.c")
    subprocess.run(["wayland-scanner", "client-header", xml, h], check=True)
    subprocess.run(["wayland-scanner", "private-code", xml, c], check=True)
    flags = subprocess.run(["pkg-config", "--cflags", "--libs", "wayland-client"], capture_output=True, text=True, check=True).stdout.split()
    subprocess.run(["gcc", "-O2", "-include", "stdlib.h", "-I" + BUILD, src, c, *flags, "-o", exe], check=True)
    return exe


class Session:
    """Runs inside the nested session."""

    def __init__(self, scene):
        self.scene = scene
        self.events = []
        self.t0 = None
        self.procs = []
        self.qs = None
        self.log = open(os.path.join(OUT, "raw", scene + ".log"), "w")

    def now(self):
        return time.monotonic() - self.t0 if self.t0 else 0.0

    def spawn(self, cmd, env=None, **kw):
        p = subprocess.Popen(cmd, stdout=self.log, stderr=self.log, env=env, start_new_session=True, **kw)
        self.procs.append(p)
        return p

    def ipc(self, target, fn, *args):
        r = subprocess.run(["qs", "ipc", "--pid", str(self.qs.pid), "call", target, fn, *map(str, args)],
                           capture_output=True, text=True, timeout=10)
        return r.stdout.strip()

    def sleep(self, s):
        time.sleep(s)

    def key(self, label, dur=1.1):
        self.events.append({"t": round(self.now(), 3), "key": label, "dur": dur})

    def press(self, label, target, fn, *args, dur=1.1, lead=0.06):
        self.ipc(target, fn, *args)
        self.events.append({"t": round(max(0.0, self.now() - lead), 3), "key": label, "dur": dur})

    def caption(self, text, dur=2.0):
        self.events.append({"t": round(self.now(), 3), "caption": text, "dur": dur})

    def type(self, text, per=0.085, base=""):
        for i in range(1, len(text) + 1):
            self.ipc("shell", "search", base + text[:i])
            time.sleep(per)

    def notify(self, app, summary, body="", icon="", urgency="normal"):
        cmd = ["notify-send", "-a", app, "-u", urgency]
        if icon:
            cmd += ["-i", icon]
        subprocess.Popen(cmd + [summary, body], stdout=self.log, stderr=self.log)

    def shortcut(self, component, name):
        subprocess.run(["qdbus6", "org.kde.kglobalaccel", "/component/" + component,
                        "org.kde.kglobalaccel.Component.invokeShortcut", name],
                       stdout=self.log, stderr=self.log)

    def start_shell(self):
        env = dict(os.environ)
        self.qs = self.spawn(["qs", "-p", REPO], env=env)
        for _ in range(120):
            time.sleep(0.25)
            try:
                if self.ipc("shell", "ping").startswith("pong"):
                    return
            except subprocess.TimeoutExpired:
                pass
        raise SystemExit("shell did not start")

    def start_recording(self):
        sc = subprocess.Popen([os.path.join(BUILD, "kwin-screencast"), "1"], stdout=subprocess.PIPE, stderr=self.log, text=True)
        self.procs.append(sc)
        node = sc.stdout.readline().strip()
        if not node:
            raise SystemExit("no screencast node")
        out = os.path.join(OUT, "raw", self.scene + ".mkv")
        enc = ("nvh264enc rc-mode=constqp qp-const-i=10 qp-const-p=12 qp-const-b=12 preset=hq gop-size=60 ! h264parse"
               if os.environ.get("SHOWCASE_ENCODER", "nv") == "nv" else
               "x264enc pass=quant quantizer=8 speed-preset=superfast ! h264parse")
        if os.environ.get("SHOWCASE_ENCODER", "nv") == "nv":
            tail = f"queue max-size-buffers=16 ! {enc}"
        else:
            tail = f"videoconvert n-threads=8 ! video/x-raw,format=I420 ! queue ! {enc}"
        pipe = (f"pipewiresrc name=src path={node} do-timestamp=true always-copy=true ! queue max-size-buffers=16 ! "
                f"videorate ! video/x-raw,framerate=60/1 ! {tail} ! matroskamux ! filesink location={out}")
        import gi
        gi.require_version("Gst", "1.0")
        from gi.repository import Gst
        Gst.init(None)
        self.Gst = Gst
        self.pipeline = Gst.parse_launch(pipe)
        first = {"t": None}

        def probe(pad, info):
            if first["t"] is None:
                first["t"] = time.monotonic()
            return Gst.PadProbeReturn.REMOVE

        self.pipeline.get_by_name("src").get_static_pad("src").add_probe(Gst.PadProbeType.BUFFER, probe)
        self.pipeline.set_state(Gst.State.PLAYING)
        for _ in range(500):
            time.sleep(0.01)
            if first["t"] is not None:
                break
        self.t0 = first["t"] or time.monotonic()

    def stop_recording(self):
        Gst = self.Gst
        self.pipeline.send_event(Gst.Event.new_eos())
        self.pipeline.get_bus().timed_pop_filtered(20 * Gst.SECOND, Gst.MessageType.EOS | Gst.MessageType.ERROR)
        self.pipeline.set_state(Gst.State.NULL)
        with open(os.path.join(OUT, "raw", self.scene + ".json"), "w") as f:
            json.dump({"scene": self.scene, "events": self.events, "length": round(self.now(), 3)}, f, indent=1)

    def finish(self):
        for p in reversed(self.procs):
            try:
                os.killpg(p.pid, signal.SIGTERM)
            except (ProcessLookupError, PermissionError, OSError):
                p.terminate()


# ---------------------------------------------------------------- scenes
# Each scene: (settings overrides for the demo home, needs music?, function(session)).

def sc_launcher(s):
    s.sleep(1.2)
    s.press("Meta", "shell", "toggle", "launcher")
    s.sleep(1.5)
    s.type("files")
    s.sleep(1.6)
    s.ipc("shell", "search", "")
    s.sleep(0.35)
    s.type("128 * 7 + 4")
    s.sleep(1.8)
    s.ipc("shell", "search", "")
    s.sleep(0.35)
    s.type("blender")
    s.sleep(1.5)
    s.press("Esc", "shell", "toggle", "launcher", dur=0.8)
    s.sleep(1.3)


def sc_control(s):
    s.sleep(1.0)
    s.press("Meta + A", "shell", "toggle", "control")
    s.sleep(2.2)
    s.notify("Calendar", "Design review in 10 minutes", "Room 4 · with Mia and Jonas", "x-office-calendar")
    s.sleep(2.0)
    s.notify("Downloads", "obelisk-wallpapers.zip finished", "48 MB · in Downloads", "folder-download")
    s.sleep(3.0)
    s.press("Esc", "shell", "toggle", "control", dur=0.8)
    s.sleep(1.4)


def sc_wallpaper(s):
    s.sleep(1.4)
    s.press("Meta + Shift + W", "shell", "toggle", "wallpaper")
    s.sleep(2.2)
    s.ipc("wallpaper", "set", "flow:silk-ember")
    s.sleep(2.6)
    s.ipc("wallpaper", "set", "flow:aurora-teal")
    s.sleep(2.6)
    s.ipc("wallpaper", "set", "flow:contour-moss")
    s.sleep(2.4)
    s.press("Esc", "shell", "toggle", "wallpaper", dur=0.8)
    s.sleep(2.2)


def sc_settings(s):
    s.sleep(1.0)
    s.press("Meta + ,", "settings", "open")
    s.sleep(2.0)
    for page in ("panels", "notifications", "wallpaper", "system"):
        s.ipc("settings", "page", page)
        s.sleep(1.6)
    s.ipc("settings", "find", "night")
    s.sleep(2.0)
    s.press("Esc", "settings", "close", dur=0.8)
    s.sleep(1.3)


def sc_files(s):
    home = os.environ["HOME"]
    env = dict(os.environ)
    env["OBELISK_FILES_TEST_ACTIONS"] = json.dumps([
        "wait 1500",
        "mouse move 520 300", "wait 700",
        "mouse move 690 300", "wait 700",
        "select Glacier.jpg", "wait 900",
        "keys right", "wait 500", "keys right", "wait 900",
        "nav " + os.path.join(home, "Documents"), "wait 1500",
        "qml view list", "wait 1500",
        "nav " + os.path.join(home, "Music"), "wait 1300",
        "nav " + os.path.join(home, "Pictures"), "wait 900",
        "qml view grid", "wait 1200",
        "qml search dun", "wait 1600",
        "qml search ", "wait 1400",
    ])
    s.sleep(0.8)
    s.spawn(["obelisk-files", os.path.join(home, "Pictures")], env=env)
    s.sleep(0.3)
    s.key("Meta + E")
    s.sleep(18.7)


def sc_power(s):
    s.sleep(1.0)
    s.press("Meta + Esc", "shell", "toggle", "power")
    s.sleep(2.2)
    s.ipc("power", "preview", "4")
    s.sleep(5.3)
    s.ipc("session", "preview", "shutdown", "")
    s.sleep(9.0)


def sc_probe(s):
    s.sleep(4.0)


def sc_welcome(s):
    s.sleep(0.6)
    s.ipc("welcome", "play")
    s.sleep(1.8)
    s.spawn(["alacritty", "--working-directory", os.environ["HOME"]])
    s.sleep(5.2)


SCENES = {
    "launcher": ({"wallpaper": "flow:aurora-violet"}, True, sc_launcher),
    "control": ({"wallpaper": "flow:silk-tide"}, True, sc_control),
    "wallpaper": ({"wallpaperMotion": True}, True, sc_wallpaper),
    "settings": ({"wallpaper": "flow:contour-mono"}, True, sc_settings),
    "files": ({"wallpaper": "flow:silk-ember"}, True, sc_files),
    "power": ({"wallpaper": "flow:aurora-teal"}, True, sc_power),
    "probe": ({"wallpaperMotion": True, "wallpaper": "flow:aurora-teal"}, False, sc_probe),
    "welcome": ({"welcome": True, "wallpaper": "flow:contour-moss"}, True, sc_welcome),
}


def inner(scene):
    over, music, fn = SCENES[scene]
    subprocess.run(["dbus-update-activation-environment", "WAYLAND_DISPLAY", "QT_QPA_PLATFORM", "XDG_SESSION_TYPE",
                    "XDG_CURRENT_DESKTOP", "HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                    "XDG_STATE_HOME", "XDG_DATA_DIRS", "USER", "PATH", "KDE_FULL_SESSION"])
    s = Session(scene)
    subprocess.run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "0.64"], stdout=s.log, stderr=s.log)
    import re as _re
    st = subprocess.run(["wpctl", "status"], capture_output=True, text=True).stdout
    m = _re.search(r"(\d+)\.\s+Microphone", st)
    if m:
        subprocess.run(["wpctl", "set-default", m.group(1)], stdout=s.log, stderr=s.log)
        subprocess.run(["wpctl", "set-volume", m.group(1), "0.72"], stdout=s.log, stderr=s.log)
    s.log.write(st)
    try:
        if music:
            s.spawn(["python3", os.path.join(HERE, "fakeplayer.py"),
                     os.path.join(os.environ["HOME"], ".cache", "demo-cover.png"), *COVER_TITLE])
            silence = os.path.join(os.environ["HOME"], ".cache", "silence.wav")
            for app, icon, media in (("Music", "audio-x-generic", "Glass Harbor"), ("Zen Browser", "zen-browser", "Video")):
                s.spawn(["pw-play", "--volume", "1.0", "-P",
                         f'{{ application.name = "{app}" application.icon-name = "{icon}" media.name = "{media}" }}', silence])
            time.sleep(0.8)
        s.start_shell()
        if scene == "files":
            env = dict(os.environ, OBELISK_FILES_TEST_ACTIONS=json.dumps(["wait 3500", "quit"]))
            subprocess.run(["obelisk-files", os.path.join(os.environ["HOME"], "Pictures")], env=env,
                           stdout=s.log, stderr=s.log, timeout=60)
        if scene != "welcome":
            time.sleep(2.0)
            for panel in ("launcher", "control", "wallpaper", "power"):
                s.ipc("shell", "toggle", panel)
                time.sleep(1.3)
                s.ipc("shell", "toggle", panel)
                time.sleep(0.6)
            s.ipc("settings", "open")
            time.sleep(1.6)
            s.ipc("settings", "close")
            time.sleep(2.5)
        else:
            time.sleep(0.5)
        s.start_recording()
        fn(s)
        s.stop_recording()
    finally:
        s.finish()


def record(scene, size):
    w, h = size.split("x")
    exe = build_screencast()
    os.makedirs(os.path.join(OUT, "raw"), exist_ok=True)
    home = os.path.join(OUT, "home-" + scene)
    sys.path.insert(0, HERE)
    import demo_home
    demo_home.build(home, SCENES[scene][0])
    share = demo_home.mirror_share(os.path.join(OUT, "share"))
    env = {k: v for k, v in os.environ.items() if k not in ("WAYLAND_DISPLAY", "DISPLAY", "WAYLAND_SOCKET")}
    env.update({
        "HOME": home, "XDG_CONFIG_HOME": home + "/.config", "XDG_DATA_HOME": home + "/.local/share",
        "XDG_CACHE_HOME": home + "/.cache", "XDG_STATE_HOME": home + "/.local/state",
        "XDG_DATA_DIRS": share, "USER": "obelisk-demo",
        "XDG_SESSION_TYPE": "wayland", "XDG_CURRENT_DESKTOP": "KDE", "KDE_FULL_SESSION": "true",
        "KWIN_WAYLAND_NO_PERMISSION_CHECKS": "1", "QT_QPA_PLATFORM": "wayland", "OBELISK_DEMO_STATS": "1",
        "PATH": os.path.expanduser("~/.local/bin") + ":/usr/local/bin:/usr/bin", "SHELL": "/bin/fish",
    })
    env.pop("SESSION_MANAGER", None)
    guard = os.path.join(OUT, "guard")
    os.makedirs(guard, exist_ok=True)
    stub = ('#!/bin/sh\nfor a in "$@"; do case "$a" in poweroff|reboot|halt|suspend|hibernate|hybrid-sleep|kexec|'
            'terminate-user|terminate-session|kill-user|kill-session) echo "showcase guard blocked: $0 $*" >&2; exit 0;; esac; done\n'
            'exec /usr/bin/$(basename "$0") "$@"\n')
    for name in ("systemctl", "loginctl"):
        with open(os.path.join(guard, name), "w") as f:
            f.write(stub)
        os.chmod(os.path.join(guard, name), 0o755)
    for name in ("poweroff", "reboot", "shutdown", "halt"):
        with open(os.path.join(guard, name), "w") as f:
            f.write('#!/bin/sh\necho "showcase guard blocked: $0" >&2\n')
        os.chmod(os.path.join(guard, name), 0o755)
    env["PATH"] = guard + ":" + env["PATH"]
    for f in ("mkv", "json"):
        p = os.path.join(OUT, "raw", f"{scene}.{f}")
        if os.path.exists(p):
            os.remove(p)
    scale = os.environ.get("SHOWCASE_SCALE", "1.6")
    pw = os.path.join(OUT, "pw-" + scene)
    os.makedirs(pw, exist_ok=True)
    env["PIPEWIRE_RUNTIME_DIR"] = pw
    nested = os.path.join(OUT, "nested-" + scene + ".sh")
    with open(nested, "w") as f:
        f.write("#!/bin/bash\n"
                "pipewire > \"$OUT_LOG.pipewire\" 2>&1 &\n"
                "sleep 0.6\n"
                "wireplumber > \"$OUT_LOG.wireplumber\" 2>&1 &\n"
                "sleep 1.2\n"
                f"kwin_wayland --virtual --width {w} --height {h} --scale {scale} --socket obelisk-showcase-{scene} "
                f"--exit-with-session 'python3 {os.path.realpath(__file__)} inner {scene}'\n"
                "kill %1 %2 2>/dev/null\n")
    os.chmod(nested, 0o755)
    env["OUT_LOG"] = os.path.join(OUT, "raw", scene)
    cmd = ["timeout", "240", "dbus-run-session", "--", nested]
    with open(os.path.join(OUT, "raw", scene + ".kwin.log"), "w") as log:
        subprocess.run(cmd, env=env, stdout=log, stderr=log, cwd=OUT)
    out = os.path.join(OUT, "raw", scene + ".mkv")
    print(out if os.path.exists(out) else "FAILED: see " + os.path.join(OUT, "raw", scene + ".log"))


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a or a[0] == "list":
        print(" ".join(SCENES))
    elif a[0] == "inner":
        inner(a[1])
    elif a[0] == "record":
        size = a[a.index("--size") + 1] if "--size" in a else "1600x900"
        for sc in [x for x in a[1:] if x in SCENES] or list(SCENES):
            record(sc, size)
