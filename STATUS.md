# Obelisk shell: status

Build notes, measurements, decisions and gaps, one file per area. New notes go into the area's
file; this page is the index and the short list of known limits.

| Area | Notes |
|---|---|
| Foundation, install, measurements, README media | [foundation](docs/status/foundation.md) |
| Top bar, music, tray, top bar editor | [bar](docs/status/bar.md) |
| Dock and window previews | [dock](docs/status/dock.md) |
| Launcher (also the launcher + dock checklist) | [launcher](docs/status/launcher.md) |
| Control center, pop-up motion, hover | [control-center](docs/status/control-center.md) |
| Notifications and volume pop-ups | [notifications](docs/status/notifications.md) |
| Power menu, shutdown, startup, lock screen, game mode | [power-and-session](docs/status/power-and-session.md) |
| System updater | [updater](docs/status/updater.md) |
| Wallpaper, accent colour everywhere | [wallpaper-and-colour](docs/status/wallpaper-and-colour.md) |
| Clipboard history | [clipboard](docs/status/clipboard.md) |
| Window animations, Alt+Tab | [windows](docs/status/windows.md) |
| Settings | [settings](docs/status/settings.md) |
| Obelisk Files | [files](docs/status/files.md) |
| KDE apps, title bars, terminal | [kde-apps](docs/status/kde-apps.md) |
| Assistant | [assistant](docs/status/assistant.md) |
| Download manager and island | [downloads](docs/status/downloads.md) |

## Known limits

- **Automated checks first:** the user went through the parts built by 2026-12-02 by hand. Later parts
  were mostly checked in a hidden KWin or through IPC; each file lists its own "Untested" points,
  which may since have been covered by daily use.
- **Quickshell and Qt:** Quickshell must be rebuilt when Qt changes version; `obelisk log` warns about it.
- **Main screen only:** dock, launcher, settings and pop-ups live there; other screens show music and clock.
- **Desktop PC:** no Wi-Fi, Bluetooth, brightness, battery or power profile controls.
- **Notifications** are not kept across restarts of the shell.
- **Updater** is for Arch-based systems, and snapshots are restored by hand from a live USB.
  Two real runs finished (430 and 486 packages), but both times the AUR part stopped with "two packages clash".
- **Assistant:** Allow / No, the activity log with undo, connections and the browser work with Claude
  only; Codex and Antigravity run inside a fence instead.
- **Downloads:** set up for the Zen browser only.
- **Hot reload:** new QML folders and some icons need a full restart of the shell.
