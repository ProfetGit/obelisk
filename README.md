# Obelisk

A calm, matte desktop shell for **KDE Plasma 6 on Wayland**, built with [Quickshell](https://quickshell.org).
Obelisk replaces Plasma's panels and desktop. KWin still manages the windows, and KDE's own apps and
System Settings keep working.

Everything is dark grey, with one accent colour taken from your wallpaper. The motion
glides in and settles down, with no bounce.

![Lock screen](docs/screenshots/lock-screen.jpg)

## What's in it

| Part | What it does |
|---|---|
| **Top bar** | "Islands": app launcher and the active app, now playing (cover, title, controls), CPU / GPU / memory with temperatures, tray, clock with calendar, quick status icons |
| **Dock** | Pinned and running apps; hides when a window is in the way and comes back from the bottom edge |
| **Launcher** | Tap the Meta key. Apps (ranked by use), calculator, files, Steam games, web search, lock / sleep / restart |
| **Control center** | Volume and output device, microphone, volume per app, network, night light, do not disturb, now playing, notification history |
| **Notifications and on-screen pop-ups** | Grouped notifications with sound, plus volume, microphone and media pop-ups |
| **Power menu and shutdown** | Lock, sleep, log out, restart, shut down. Shutting down closes your apps politely first, shows any app that wants an answer ("Save changes?") with Show / Close anyway / Cancel, warns about an update still installing, then says goodbye with a calm animation |
| **System updater** | Arch / pacman, AUR (paru) and Flatpak updates in one window: a snapshot first, Arch news warnings, plain-language errors |
| **Wallpaper** | Pictures, GIFs, videos, or slowly moving generated scenes (GLSL). Picker with search, colour search, slideshow. The accent colour follows the wallpaper |
| **Clipboard** | Meta+V history like Windows, with pictures and pinning |
| **Windows** | KWin effect for calm open / close / minimize animations, plus an Alt+Tab switcher with live previews |
| **Startup** | A matching boot screen, then a short welcome after you log in: a greeting while your apps open, and the desktop opens up from the middle |
| **Lock screen** | Your wallpaper, a big clock, now playing; the password card rises in on any key |
| **Settings** | Meta+, opens it. Search, accent colour, clock, dock, notifications, shortcuts, links to KDE's settings, and "About this computer" |

Running a full-screen game puts the shell to sleep: the bar and dock hide, the wallpaper and stats
pause, and notifications wait until you're back.

![Settings](docs/screenshots/settings-look.png)

<p>
<img src="docs/screenshots/settings-wallpaper.png" width="49%">
<img src="docs/screenshots/settings-system.png" width="49%">
</p>

![A generated wallpaper scene](docs/screenshots/wallpaper-contours.jpg)

## A word of warning

This is a personal project, built for one machine (CachyOS, KDE Plasma 6.8, NVIDIA, two monitors).
It works there every day, but:

- The main screen is assumed to be named **`DP-2`** (the dock, power menu, settings and wallpaper colour use it).
  On another setup, change that name in the QML files.
- The updater only knows Arch-based systems (pacman, paru, Flatpak).
- The lock screen relies on how Plasma 6.8 loads its lock screen; a big Plasma update may break it.
  KDE's own lock screen comes back with `obelisk-lock off`.

[`STATUS.md`](STATUS.md) has the build notes, measurements and known gaps for every part.

## Requirements

- KDE Plasma 6 (Wayland session) with KWin
- [Quickshell](https://quickshell.org) 0.3+, Qt 6 (`qt6-shadertools` for the wallpaper shader, `qt6-multimedia` for video wallpapers)
- The Inter font
- `wl-clipboard`, `cliphist`, ImageMagick, Python 3 with `dbus-python`
- For the updater: `pacman-contrib`, `paru`, `flatpak`, polkit

## Install

```bash
git clone https://github.com/ProfetGit/obelisk ~/obelisk
~/obelisk/tools/obelisk install    # links the config, installs the KWin script, effect and switcher
obelisk on                         # stop Plasma's shell, start Obelisk
```

Switch back at any time:

```bash
obelisk off                        # Plasma's own panels and desktop return
```

Optional lock screen:

```bash
~/obelisk/tools/obelisk-lock install   # use the Obelisk lock screen
obelisk-lock preview /tmp/lock         # look at it safely in a hidden test session
obelisk-lock off                       # back to Plasma's lock screen
```

## Keys

| Key | Opens |
|---|---|
| Meta (tap) or Meta+S | Launcher |
| Meta+A | Control center |
| Meta+V | Clipboard history |
| Meta+Esc | Power menu |
| Meta+Shift+W | Wallpaper picker |
| Meta+, | Settings |
| Meta+1 … 9 | Dock apps |

Change them in KDE's System Settings → Shortcuts → KWin (they start with "Obelisk:").

## Licence

GPL-3.0-or-later, see [`LICENSE`](LICENSE). A few lock screen files are adapted from KDE Plasma (GPL-2.0-or-later)
and keep their original headers.
