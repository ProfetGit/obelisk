# Settings: status

[Index](../../STATUS.md)

## Done — Phase 11 (settings), 2026-12-02
- `settings/SettingsWindow.qml`: Overlay-layer card (980x680, DP-2) over the scrim; Meta+, (already bound; `Ui.open === "settings"`), launcher entry "Obelisk settings" (`services/Search.qml` systemActions), sliders button in the control center footer. Sidebar with a gliding accent plate; pages load in a Loader with a short rise + fade from the direction you moved; Esc / ✕ / click outside closes; ↑/↓ or Tab change page, PgUp/PgDn scroll. "More in System Settings" opens KDE's.
- Pages (`settings/Page*.qml`, rows via `Group.qml` + `SettingRow.qml`, new `components/Switch.qml`, glyphs `keyboard` + `palette` in Icons.qml):
  - Look: accent follows wallpaper (switch) or 10 fixed swatches; animation speed Slower 0.75 / Normal 1 / Faster 1.4 (`animSpeed`); lock screen note.
  - Wallpaper: current name + "Change wallpaper…" (opens picker), fit chips, motion switch, smoothness 30/60/120/Max (`wallpaperFps`, 0 = every frame), slideshow chips.
  - Bar, dock and games: music island, stats island, dock hide delay slider 0–2 s in 0.1 s steps, gaming quiet mode.
  - Notifications: Do not disturb (off / 1 h / until tomorrow 08:00 / until off), sound, quieted apps with "Back to normal".
  - Launcher and clipboard: web search engine (Google, DuckDuckGo, Brave, Startpage, Bing), hidden apps with "Show again", clipboard auto-paste.
  - Shortcuts: read live from `~/.config/kglobalshortcutsrc` ([kwin] "Obelisk: …", Walk Through Windows, [ksmserver] Lock Session; KConfig escapes `\\`, `\t`, then `\,`), button opens `systemsettings kcm_keys`.
- New setting `accentColor` (fixed accent remembered while following the wallpaper). `Wallpaper.setAccent(hex)` / `followWallpaper(on)` run `tools/wallpapers accent`.
- IPC: `qs ipc -c obelisk call settings open|close|page <look|wallpaper|panels|notifications|launcher|shortcuts>|state|accent <#hex|wallpaper>`.
- Verified: every page screenshotted on DP-2 (log clean, no QML warnings); accent: fixed #a0bf84 → colors.json + lock-state.qml followed, back to wallpaper → #9aa0ad restored.
- Untested by hand (no input injection): clicking switches/chips/slider/swatches, scrolling, the launcher entry and the control-center button. They only set `Config.settings.*` fields the shell already reads live.

## Settings polish (2026-12-02, "features a non-technical user would expect")
- Search (sidebar, focused on open; typing anywhere lands there): static index in `SettingsWindow.qml` (row title, page, extra words such as "wifi", "resolution", "dnd"); results replace the section list; ↑/↓ + Enter or click → switches page, scrolls the row into view (`SettingsUi.reveal`) and glows it twice (`SettingRow.flashed`). Esc clears the search first, then closes. Row titles in the index must match `SettingRow.title` exactly.
- `services/SettingsUi.qml` (singleton): open page kept while the shell runs, `set(key, v)` + `saved()` → "✓ Saved" pill next to the page title, per-page factory values + `reset(page)` (favourites, pinned, hidden/quieted lists and wallpaper choice are never reset). `settings/ResetRow.qml` at the bottom of each page: hidden when already default ("Everything here is as it came"), asks once ("Yes, reset", 4 s).
- Look: "Custom" swatch opens a rainbow hue strip + Soft↔Bold slider with an "Aa" preview (lightness fixed at 0.64 so dark text stays readable), applied 0.28 s after you stop; live animation-speed demo bar.
- Wallpaper: big preview of the current wallpaper (picture thumb, or the generated scene drawn by the same shader), click or "Change wallpaper…" opens the picker.
- Bar: clock options `clock24h`, `clockSeconds`, `clockDate` (bar `ClockIsland.qml`; lock screen follows 24-hour via lock-state.qml → reinstalled with `obelisk-lock install`), live preview line.
- Notifications: "Send a test notification" (notify-send -a Obelisk).
- New "Other settings" page (`PageSystem.qml`): tiles opening KDE System Settings pages: Displays, Night light, Sound devices, Lock screen timing, Network, Bluetooth, Mouse, Keyboard, Game controllers, Date and time, Language and region, Apps at start-up, Users, Default apps. Power management deliberately left out (desktop, no power-profile UI).
- New "About this computer" (`PageAbout.qml` + `tools/sysinfo`): name, OS + Plasma version, uptime, CPU, GPU + VRAM, RAM (rounded up to the size on the box: 31.3 GiB usable → 32 GB), screens, drive bars (warm at 80 %, red at 90 %), Copy details (wl-copy), Check for updates, Restart the desktop (asks once; `systemctl --user restart obelisk.service`).
- IPC additions: `settings find <text>`, `settings pick` (opens the selected result), `state` shows query + results.
- Fixed: page content could scroll over the page title (Flickable wasn't clipped); `property bool right` clashed with Item.right (FINAL).
- Verified by screenshots: all 8 pages, search "sound" → Sound devices + Play a sound, pick "seconds"/"dock" → page switch + scroll + glow; log clean.
- Untested by hand: clicks on the new controls (custom colour strip, reset, copy, restart, test notification, KDE tiles), typing into search with a real keyboard.

## UX polish pass (2026-12-28)
- About > Restart the desktop reloads the service file first and keeps apps open (see foundation). Texts shortened and corrected.
