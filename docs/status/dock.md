# Dock: status

[Index](../../STATUS.md)

## Done — Phase 2 (dock), 2026-12-01
- `dock/Dock.qml`: own TasksModel (grouped by app, brave/curseforge ungrouped like the old Plasma dock, launchers from `settings.pinned`, starts empty because the Plasma dock had none). Layer window full-width x 150 px, exclusion ignored; input mask = 2 px bottom trigger strip (min 360 px wide) while hidden, panel (+ menu) while shown.
- Shows on pointer at bottom edge, when nothing is focused, or while its menu is open; hides after `dockHideDelay` (400 ms). Slide/fade via AnimInOut. Hidden during GameMode.sleeping.
- `dock/DockItem.qml`: Kirigami.Icon from the task's decoration, hover lift 5 px + 1.06 scale, press dip, startup pulse, dots per window (max 3), accent pill for focused app, red for attention, name label above.
- Click: launch / activate / minimise if active / cycle a group's windows. Middle: new window. Right: `dock/DockMenu.qml` (window list, New window, Pin/Unpin, Close).
- Add/remove/displace transitions on the ListView; panel width glides.

## Untested (needs a real mouse)
- Dock hover reveal, hide delay, menu, labels, pin persistence. While Plasma runs, its own dock sits underneath ours.

## Dock window previews (2026-12-02)
`dock/DockPreview.qml`: hover an icon with windows (330 ms, then follows instantly) → live thumbnails of all that app's windows (also ones the dock keeps as separate icons, e.g. Brave), max 12 in two rows; click = switch, middle-click / ✕ = close, "Minimized" tag. Uses `org.kde.taskmanager` ScreencastingRequest + `org.kde.pipewire`; KWin versions that restrict it allow it through `~/.local/share/applications/{org.,}quickshell.desktop` (X-KDE-Wayland-Interfaces); `obelisk install` creates these since 2026-12-21. KWin 6.8.4 offers the interface to every program, also without the files (checked in a hidden KWin). Streams only exist while the card is up. Verified in hidden KWin via a temporary IPC; real-mouse hover/clicks untested.

## UX polish pass (2026-12-28)
- Window previews always match the icon under the pointer. Apps that are not running have "Open" in their menu. Icons no longer stay half faded after quick changes.
