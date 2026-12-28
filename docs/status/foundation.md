# Foundation, install and media: status

[Index](../../STATUS.md)

## Done — Phase 0 (foundation), 2026-12-01
- Quickshell config `obelisk` (symlink `~/.config/quickshell/obelisk` → this repo). State files in `~/.config/obelisk/` (`settings.json`, `colors.json`, live-reloaded via FileView/JsonAdapter in `services/Config.qml`).
- `theme/Theme.qml`: matte grey palette, accent from `colors.json`, radii, Inter sizes, motion tokens (`Theme.anim.*`, scaled by `settings.animSpeed`). Shared `components/Anim*.qml`, `CAnim.qml`, `StyledText.qml`.
- Windows: `import org.kde.taskmanager` (libtaskmanager) works inside Quickshell → `services/Tasks.qml` (windows, active app, fullscreen). No KWin bridge script needed.
- Commands: KWin script `kwin/obelisk-shortcuts` registers global keys → DBus `org.obelisk.Shell.Toggle(name)` → `tools/obelisk-hub` (python, dbus-python, child of qs) → stdout line → `services/Hub.qml` → `Ui.toggle`. Meta tap → `kwinrc [ModifierOnlyShortcuts] Meta` set by `obelisk on`.
- Keys: Meta launcher, Meta+S launcher, Meta+A control, Meta+V clipboard, Meta+Esc power, Meta+Shift+W wallpaper, Meta+, settings.
- `tools/obelisk install|on|off|status|reload|log` (also `~/.local/bin/obelisk`). `on` stops plasma-plasmashell for this session only; `off` restores it.
- IPC: `qs ipc -c obelisk call shell ping|toggle <name>|open`.

## Gotchas
- QML property names starting with `on` + capital (e.g. `onAccent`) are parsed as signal handlers → "Cannot assign a value to a signal".
- KWin lacks ext-session-lock and wlr-foreign-toplevel (see plan).
- Volume/media keys belong to the `kmix` kglobalaccel component handled inside plasmashell: dead while obelisk is on until Phase 5.

## Untested
- GameMode.sleeping on a real fullscreen game.

## Measurements (2026-12-01, both shells running side by side)
| | obelisk (bar only) | plasmashell |
|---|---|---|
| idle CPU | ~0.15 % (30 ms / 20 s) | ~0.9 % (90 ms / 10 s) |
| private memory | 134 MB | 203 MB |
qs anon memory is mostly the NVIDIA GL context; check again once more parts exist.

## Untested
- Clicks through the gaps between islands (mask), tray menus, music hover with a real mouse.

## Rollout state (2026-12-01)
- Plasma dock (panel 23) removed; backup `../backups/plasma-appletsrc.before-obelisk-dock`, restore with `obelisk restore-plasma-dock`. kwinrc backup `../backups/kwinrc.before-obelisk-dock`.
- Bare Meta: in Plasma 6 it is a normal kglobalaccel shortcut (plasmashell "activate application launcher"), not kwinrc ModifierOnlyShortcuts (that entry is ignored while Meta is bound there). `tools/meta-key obelisk|plasma` moves it between Plasma's launcher and the KWin-script "Obelisk: Launcher" action (Meta + Meta+S); `obelisk on/off/restore-plasma-dock` call it. Verified 2026-12-01: tapping Meta toggles the launcher.
- Plasma still runs for wallpaper, panel 59 (clock/systray/Cadence widget), notifications, OSDs, volume keys.
- obelisk.service enabled at login (user ran `systemctl --user enable obelisk.service`, 2026-12-01).

## README media and public polish (2026-12-02)
- `tools/showcase/`: `showcase.py record <scene>` runs the real shell in a hidden `kwin_wayland --virtual` (1600x900 @1.6 → 2560x1440) on its own D-Bus and its own PipeWire + WirePlumber (null "Speakers"/"Microphone", no hardware), with a throw-away demo home (`demo_home.py`: invented files, generated cover/pictures, curated app list via a mirrored /usr/share, neutral `you@obelisk` fastfetch). Driven by `qs ipc --pid` only; a PATH guard blocks poweroff/reboot/logout verbs. Screen comes from KWin's zkde_screencast (`kwin-screencast.c`) into GStreamer (pipewiresrc → videorate 60 → nvh264enc, no videoconvert: it dropped to ~15 fps at 1440p). Clip clock starts at the first PipeWire buffer (pad probe); file-size sync was seconds off on still screens. `export.py` adds key hints (aligned to motion start), camera crops, trims, and writes 1280x720 60 fps WebP + MP4. Panels are opened once before filming (first-open stutter).
- `tools/showcase/banner/`: Banner.qml (exactly periodic in `t`, 10 s loop) rendered frame by frame at 2x in a nested KWin (QT_SCALE_FACTOR=2, 8x MSAA; CurveRenderer drops shapes at 2x, GeometryRenderer used) → `docs/media/banner.webp` 1600x480.
- Shell changes for other machines: `Config.mainScreen` (setting `mainScreen`, env `OBELISK_MAIN_SCREEN`, else the largest screen) replaces 17 hard-coded "DP-2"; wallpaper fallback is `flow:contour-mono` instead of a file only on this PC; `OBELISK_DEMO_STATS=1` gives calm stats for recordings. `files/install.sh` also binds Meta+E.

## Pointer cursor + unprompted links (2026-12-02)
- A `MouseArea { acceptedButtons: Qt.NoButton; onWheel }` laid over a list forces the arrow cursor on everything under it (reproduced offscreen). Use `Item { WheelHandler { acceptedDevices: Mouse | TouchPad; target: null } }` instead (done in AiPanel, MusicPopout, WallpaperPicker). Clickable areas in menus, dock, launcher and tray got `cursorShape: Qt.PointingHandCursor`.
- Assistant prompt: always give links with the first answer; shopping always searches each item's own product page and shows cards.

## UX polish pass (2026-12-28)
- **Keyboard**: KWin gives a layer window the keyboard when its `keyboardFocus` leaves None, and only gives it back when the window unmaps, and then only to a window on the same screen. So `PopoutHost` unmaps when closed, cards opened by hover never ask for the keyboard (`peek()`), and `Tasks.giveBackKeyboard()` re-activates the last window after any panel closes. New surfaces that take typing must do the same.
- `Tasks.lastActive` is a persistent index; a plain row number pointed "Close" / "Force quit" at another window when the list changed.
- Cards open on the screen whose island was clicked (`Ui.anchorScreen`). Clicking a window on the other screen closes an open card (`Tasks.cardHasKeyboard`).
- Apps opened from the shell live in `obelisk.service`'s cgroup. The unit now has `KillMode=process` and `tools/obelisk-sweep` as `ExecStopPost`, so a restart or crash of the shell keeps the user's apps and only clears the shell's own helpers; at logout it clears everything. Needs a `daemon-reload` once: the Restart button in Settings and `obelisk reload` do it first.
- List animations: a `displaced` or `move` transition that interrupts `add` must also finish opacity / scale / x, or the item stays half faded.
- Saving a file here reloads the live desktop. For anything bigger than a line, work in a copy and test in a hidden KWin. Two quick reloads in a row, or a new inline `component` in a loaded file, can leave IPC stuck ("Not ready to accept queries yet") until a restart.
