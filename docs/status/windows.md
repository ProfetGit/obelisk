# Windows and Alt+Tab: status

[Index](../../STATUS.md)

## Done — Phase 9 (window side), 2026-12-01
- Backups: `../backups/{kwinrc,kdeglobals,darklyrc}.before-phase9-20261201-1749`.
- `kwin/obelisk-windows` (KWin scripted effect, category toplevel-open-close-animation; installed to ~/.local/share/kwin/effects): open = fade + scale 0.94→1 + rise 14 px, OutQuint 320 ms; close = fade + 0.96 + sink 6 px, InQuad 200 ms; dialogs/transients smaller and faster; minimize = shrink to a small card (keeps shape) + glide to the dock icon (`iconGeometry`) or, without one, to the bottom middle of the window's screen, InOutCubic 380 ms; restore = backwards, OutQuint; interrupted minimize/restore reverse via `redirect`. Skips full-screen windows, popups, notifications, lock screen, quickshell, logout/splash, Spectacle's region picker. All durations go through `animationTime()` (global AnimationDurationFactor 0.75). Stock `scale` and `squash` disabled + unloaded; `slide` (desktops) and `maximize` stay.
- Dock now publishes icon spots (`tasks.requestPublishDelegateGeometry`) 600 ms after it shows and when its icons change; KWin computes the spot from the item's place in the dock surface (transforms included), so it only publishes while shown; KWin keeps the last spot.
- `kwin/obelisk-switcher` (KWin/WindowSwitcher, Id obelisk; `kwinrc [TabBox] LayoutName=obelisk`): PlasmaCore.Dialog with `backgroundHints: NoBackground` and our own card (#161619 at 97 %, radius 16, border, shadow), grid of live `KWin.WindowThumbnail`s (260 px, smaller past 8/12 windows, max 3 rows then scrolls), app icon + title under each, gliding highlight plate with a soft ring, hover plate, ✕ on hover, minimized windows dimmed with a "Minimized" tag, arrow keys, click to pick. A plain `Window` root doesn't show in `kwin-tabbox-preview`; the Dialog does. Preview: `/usr/lib/kwin-tabbox-preview kwin/obelisk-switcher/contents/ui/main.qml` (sample windows, safe).
- Snapping: KWin defaults kept (edges = halves, corners = quarters, Shift+drag = the existing 25/50/25 custom layout with 4 px padding).
- Title bars (Darkly): already seamless with app backgrounds (30,30,30) and ~10 px corners; set `CornerRadius=10` in darklyrc [Common] and [Windeco] explicitly (barely visible change). Colours untouched.
- `obelisk install` now installs/enables the effect and switcher too.
- Untested by hand: the animations on real windows (no errors in the KWin log so far, but nothing confirmed opened/closed since), the switcher on real Alt+Tab, minimize flying to the right dock icon.
