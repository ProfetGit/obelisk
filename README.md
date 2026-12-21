<p align="center">
  <img src="docs/media/banner.webp" alt="Obelisk — a calm, matte desktop shell for KDE Plasma 6" width="100%">
</p>

<p align="center">
  <img alt="KDE Plasma 6" src="https://img.shields.io/badge/KDE_Plasma-6-1c1c20?style=flat-square&logo=kde&logoColor=e7e7ea&labelColor=161619">
  <img alt="Wayland" src="https://img.shields.io/badge/Wayland-only-1c1c20?style=flat-square&logo=wayland&logoColor=e7e7ea&labelColor=161619">
  <img alt="Quickshell" src="https://img.shields.io/badge/Quickshell-0.3+-1c1c20?style=flat-square&labelColor=161619">
  <img alt="Qt 6" src="https://img.shields.io/badge/Qt-6-1c1c20?style=flat-square&logo=qt&logoColor=e7e7ea&labelColor=161619">
  <img alt="Licence: GPL-3.0" src="https://img.shields.io/badge/licence-GPL--3.0-1c1c20?style=flat-square&labelColor=161619">
</p>

<p align="center">
  <a href="#highlights">Highlights</a> ·
  <a href="#everything-in-the-box">Everything in the box</a> ·
  <a href="#install">Install</a> ·
  <a href="#keys">Keys</a> ·
  <a href="#obelisk-files">Files</a> ·
  <a href="#assistant">Assistant</a> ·
  <a href="#downloads">Downloads</a> ·
  <a href="#how-its-built">How it's built</a>
</p>

**Obelisk** replaces Plasma's panels and desktop with a quiet, matte shell built on
[Quickshell](https://quickshell.org). KWin still manages your windows, and KDE's own apps and
System Settings keep working as before. Everything is dark grey with one accent colour taken
from your wallpaper. Motion glides in and settles, with no bounce.

<p align="center">
  <img src="docs/media/welcome.webp" alt="Logging in: a short greeting while apps open, then the desktop opens from the middle" width="100%">
  <br><sub>Logging in: a short greeting while your apps open, then the desktop opens up from the middle.</sub>
</p>

## Highlights

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/media/launcher.webp" alt="Launcher" width="100%">
      <h3>Launcher</h3>
      Tap <kbd>Meta</kbd> and type. Apps ranked by how often you use them, a calculator,
      files, Steam games, System Settings pages and web search, all in one list.
    </td>
    <td width="50%" valign="top">
      <img src="docs/media/control.webp" alt="Control center and notifications" width="100%">
      <h3>Control center</h3>
      <kbd>Meta</kbd> + <kbd>A</kbd>. Network, night light, do not disturb, output and
      microphone, volume per app, now playing and your notification history.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/media/wallpaper.webp" alt="Wallpaper picker and accent colour" width="100%">
      <h3>Wallpaper sets the colour</h3>
      Pictures, GIFs, videos or slowly moving generated scenes. Pick one and the whole
      desktop takes on its colour, KDE and GTK apps and the terminal included.
    </td>
    <td width="50%" valign="top">
      <img src="docs/media/settings.webp" alt="Settings" width="100%">
      <h3>Settings that explain themselves</h3>
      <kbd>Meta</kbd> + <kbd>,</kbd>. Every option says in plain words what it does,
      with search, live preview and links to KDE's own settings.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/media/files.webp" alt="Obelisk Files" width="100%">
      <h3>Files</h3>
      <kbd>Meta</kbd> + <kbd>E</kbd>. A file manager in the same style that is also the
      open / save window of your apps, so there is only ever one.
    </td>
    <td width="50%" valign="top">
      <img src="docs/media/power.webp" alt="Power menu and shutdown" width="100%">
      <h3>A kind shutdown</h3>
      <kbd>Meta</kbd> + <kbd>Esc</kbd>. Apps are closed politely first; anything that wants
      an answer ("Save changes?") is shown to you before the PC turns off.
    </td>
  </tr>
</table>

## Everything in the box

| Part | What it does |
|---|---|
| **Top bar** | Floating "islands": launcher and the active app, now playing (cover, title, controls), CPU / GPU / memory with temperatures, tray, clock and calendar, quick status icons. When a window touches the top, the islands settle into one solid strip |
| **Dock** | Pinned and running apps; hides when a window is in the way and comes back from the bottom edge. Hovering an icon shows [live window previews](#dock-previews) |
| **Assistant** | An AI side panel that can answer, look things up and work on the PC, see [Assistant](#assistant) |
| **Downloads** | A download manager with live progress in the top bar, see [Downloads](#downloads) |
| **Launcher** | Apps ranked by use, calculator, files, Steam games, settings pages, web search, lock / sleep / restart |
| **Control center** | Volume and output device, microphone, volume per app, network, night light, do not disturb, keep awake, now playing, notification history |
| **Notifications and pop-ups** | Grouped notifications with sound, plus volume, microphone and media pop-ups |
| **Power menu and shutdown** | Lock, sleep, log out, restart, shut down. Shutting down closes apps politely, shows any app that wants an answer with *Show / Close anyway / Cancel*, warns about an update still installing, then says goodbye |
| **System updater** | Arch / pacman, AUR (paru) and Flatpak updates in one window: a snapshot first, Arch news warnings, plain-language errors |
| **Wallpaper** | Pictures, GIFs, videos, or generated GLSL scenes. Picker with search, colour search and slideshow |
| **Accent everywhere** | The wallpaper's colour reaches KDE apps, GTK apps, the terminal and the prompt |
| **Clipboard** | <kbd>Meta</kbd> + <kbd>V</kbd> history with pictures and pinning; screenshots land in it too |
| **Files** | File manager and system-wide file picker, see [Obelisk Files](#obelisk-files) |
| **Windows** | A KWin effect for calm open / close / minimize animations and an Alt+Tab switcher with live previews |
| **Startup** | A matching boot screen, then a short welcome while your apps open |
| **Lock screen** | Your wallpaper, a big clock and now playing; the password card rises in on any key |
| **Settings** | Search, accent colour, clock, dock, notifications, shortcuts, links to KDE's settings, "About this computer" |
| **Game mode** | A full-screen game puts the shell to sleep: bar and dock hide, wallpaper and stats pause, notifications wait until you're back |

<p align="center">
  <img src="docs/screenshots/lock-screen.jpg" alt="Lock screen" width="100%">
  <br><sub>The lock screen, on the generated "Contours" wallpaper.</sub>
</p>

## Install

### Requirements

- KDE Plasma 6 in a **Wayland** session, with KWin
- [Quickshell](https://quickshell.org) 0.3 or newer and Qt 6 (`qt6-shadertools` for the
  generated wallpapers, `qt6-multimedia` for video wallpapers)
- The [Inter](https://rsms.me/inter/) font
- `wl-clipboard`, `cliphist`, ImageMagick, Python 3 with `dbus-python`
- For Files: PyQt6 and PyGObject (`python-pyqt6`, `python-gobject`), `ffmpegthumbnailer` for video thumbnails
- For the updater: `pacman-contrib`, `paru`, `flatpak`, polkit
- For dock previews: `kpipewire` and `plasma-workspace` (part of a normal Plasma install)
- For the assistant: [Claude Code](https://code.claude.com) signed in; the rest is optional, see [Assistant](#assistant)

### Steps

```bash
git clone https://github.com/ProfetGit/obelisk ~/obelisk
~/obelisk/tools/obelisk install    # links the config, installs the KWin parts and preview permission
obelisk on                         # stops Plasma's shell and starts Obelisk
```

Plasma's own panels come back at any time:

```bash
obelisk off
```

Optional parts:

```bash
~/obelisk/files/install.sh         # Obelisk Files as the only file manager and file picker
~/obelisk/tools/obelisk-lock install   # the Obelisk lock screen (obelisk-lock off undoes it)
~/obelisk/tools/obelisk-idm/install.sh  # the download manager for the Zen browser
~/obelisk/tools/obelisk install-root-helper   # root-owned copy of the updater's root half (asks for sudo)
```

### Screens

The dock, launcher, settings and pop-ups live on your **main screen**: the largest one, unless
you choose another in `~/.config/obelisk/settings.json`:

```json
{ "mainScreen": "DP-2" }
```

(`OBELISK_MAIN_SCREEN=HDMI-A-1` works too.) Screen names are listed by `kscreen-doctor -o`.

## Keys

| Key | Opens |
|---|---|
| <kbd>Meta</kbd> (tap) or <kbd>Meta</kbd> + <kbd>S</kbd> | Launcher |
| <kbd>Meta</kbd> + <kbd>A</kbd> | Control center |
| <kbd>Meta</kbd> + <kbd>E</kbd> | Files (with `files/install.sh`) |
| <kbd>Meta</kbd> + <kbd>V</kbd> | Clipboard history |
| <kbd>Meta</kbd> + <kbd>Z</kbd> | Assistant |
| <kbd>Meta</kbd> + <kbd>Shift</kbd> + <kbd>Z</kbd> | Ask about a part of the screen |
| <kbd>Meta</kbd> + <kbd>X</kbd> | Ask about highlighted text |
| <kbd>Meta</kbd> + <kbd>Esc</kbd> | Power menu |
| <kbd>Meta</kbd> + <kbd>Shift</kbd> + <kbd>W</kbd> | Wallpaper picker |
| <kbd>Meta</kbd> + <kbd>,</kbd> | Settings |
| <kbd>Meta</kbd> + <kbd>1</kbd> … <kbd>9</kbd> | Dock apps |

Change them in System Settings → Shortcuts → KWin; they all start with "Obelisk:".

## Obelisk Files

A file manager and file picker in the same style as the shell (`files/`, PyQt6 + QML, with
Gio underneath). `files/install.sh` makes it the only one on the system:

- it opens folders for every app (`inode/directory`) and answers "show in folder"
  (`org.freedesktop.FileManager1`);
- it is the open / save window of apps that use the desktop portal (most browsers and
  Electron apps right away; KDE and GTK apps after the next login);
- <kbd>Meta</kbd> + <kbd>E</kbd> opens it;
- other file managers stay installed but are hidden from menus;
- `files/install.sh --uninstall` puts everything back as it was.

Grid and list views with thumbnails, a sidebar with places, drives and bookmarks, full
keyboard navigation, drag and drop between apps, copy / move with progress and undo, trash
with restore, and a custom title bar. It starts in about a third of a second and lists a
folder of 10,000 files in about a tenth.

## Assistant

<kbd>Meta</kbd> + <kbd>Z</kbd> opens a side panel for talking to an AI, and it can stay pinned next
to your windows. Answers keep coming while the panel is closed; a dot on the bar button tells you.

- **Brains:** Claude, plus Codex, Antigravity and a local [Ollama](https://ollama.com) model when
  they are installed. Private chats stay on the local model, which can only talk.
- **It shows things:** maps, weather, web pictures, videos, charts, timers, shopping cards, files,
  sounds and 3D models appear as cards in the chat.
- **You stay in charge:** looking is allowed, changes ask with *Allow / No*, and commands that need
  root are refused. An activity log lists every step, and most file changes can be undone.
  *Full access* turns the questions off; it is off until you switch it on.
- **Run button:** shell commands in an answer open in a terminal window with one click, and the window
  stays open afterwards. Nothing runs without the click.
- **Memory:** short notes about you between chats, all visible and removable, or switched off.
- **Connections:** add your own MCP servers, each with its own on / off and trust.
- **Voice:** typing by voice (`whisper.cpp` with the `small.en` model) and reading aloud (`espeak-ng`).

The questions, activity log, undo, connections and browser control work with Claude. Codex and
Antigravity can't ask step by step, so they run in a `bubblewrap` fence that hides your home folder
(*Full access* removes it). Chats are kept in `~/.local/state/obelisk/ai/`; what you send to Claude,
Codex or Antigravity goes to that company's service.

## Downloads

Obelisk has its own download manager, set up for the [Zen](https://zen-browser.app) browser. A small
extension hands each download to a background service, which fetches it in up to 8 parts at once,
picks up where it left off after a crash or restart, and saves to `~/Downloads`. The top bar shows
live progress; hover it for the list.

`tools/obelisk-idm/install.sh` sets up the service and prints the last steps for your browser
profile. The extension is unsigned, so the profile has to allow unsigned extensions, and it passes
the cookies of the site you download from to the service on your own PC, so that downloads behind a
login work.

## Dock previews

Rest the pointer on a dock icon to see live pictures of that app's windows, minimized ones marked.
Click one to switch to it, middle-click or press its cross to close it. The pictures are only
streamed while the card is open. KWin versions that restrict window capture need to be told that
Quickshell may use it; `obelisk install` adds the two small files for that.

## How it's built

```
shell.qml        entry point: one bar, dock, wallpaper … per screen
bar/ dock/ launcher/ popouts/ notifs/ osd/ power/ session/ settings/ wallpaper/ …
services/        singletons: audio, media, stats, tasks, notifications, wallpaper, config
components/      shared building blocks (islands, menus, icons, motion)
theme/Theme.qml  every colour, size and animation curve
kwin/            KWin script (shortcuts), window effect, Alt+Tab switcher
lockscreen/      Plasma lock screen package
files/           Obelisk Files and its portal / file-manager service
tools/           command-line helpers (install, updater, recolour, clipboard, showcase …)
```

The shell talks to KWin through a small D-Bus hub, follows the accent from
`~/.config/obelisk/colors.json`, and keeps every setting in `~/.config/obelisk/settings.json`,
which it watches and saves live. [`STATUS.md`](STATUS.md) lists the known limits
and links to the build notes and measurements of every part in [`docs/status/`](docs/status).

The clips on this page are recorded by [`tools/showcase`](tools/showcase): the real shell runs
in a hidden nested KWin session with a throw-away demo home, private audio and invented
files, is driven through its IPC, and is captured from KWin at 60 fps. The banner is a QML
scene rendered frame by frame.

## A word of warning

This is a personal project, built for and used every day on one machine (CachyOS, Plasma 6.8,
NVIDIA, two monitors). It should work elsewhere, but:

- the updater only knows Arch-based systems (pacman, paru, Flatpak);
- the lock screen relies on how Plasma 6.8 loads its lock screen; a big Plasma update may
  break it, and `obelisk-lock off` brings KDE's back;
- Quickshell is young and moves fast; if a part stops loading after an update,
  `obelisk log` shows why.

Issues and pull requests are welcome.

## Licence

GPL-3.0-or-later, see [`LICENSE`](LICENSE). A few lock screen files are adapted from KDE Plasma
(GPL-2.0-or-later) and keep their original headers.
