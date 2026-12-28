# Top bar and music: status

[Index](../../STATUS.md)

## Done — Phase 1 (islands bar), 2026-12-01
- `bar/Bar.qml` PanelWindow per screen (Variants over Quickshell.screens), top layer, exclusive zone 40, input mask = islands only. DP-2 full: App (launcher button + active app name), Music (center), Stats, Tray, Clock (+ control-center button). Other screens: compact music + clock. (DP-1 is currently disabled, so slim bar untested.)
- Services: `Media.qml` (Mpris; Cadence preferred, then any playing), `Stats.qml` (/proc via FileView, k10temp found at runtime, one long-lived `nvidia-smi -lms 2000`; all stop when GameMode.sleeping), `Tasks.activeAppName` (libtaskmanager AppName role).
- Components: `Icon` (Shape+PathSvg glyphs from `Icons.qml`, CurveRenderer), `IconButton`, `Island` (auto width glide, `overlay`), `FadeText` (out-up / in-from-below on change).
- Music island widens on hover to show prev/play/next; 2 px accent progress line; paused = faint pause glyph.
- Sleep: bar content fades/slides up and window unmaps while GameMode.sleeping.

## Polish pass 1 (2026-12-01, user feedback)
- Music island: balanced padding (left 5 / right 12, 4 when controls show); controls width snaps and the island's own width glide reveals them.
- Stats island: glyph icons (cpu/gpu/ram), RAM in %, fixed-width value boxes (TextMetrics "100%"/"100°") so value changes never resize it; click opens the stats card.
- `popouts/Popout.qml`: generic card under the bar (full-screen transparent layer, mask leaves the bar clickable, outside click / Esc close, shadow via MultiEffect, AnimInOut enter/exit). Note: the outside click is consumed.
- `popouts/StatsPopout.qml`: CPU (load, temp, max GHz, 2-min sparkline, per-thread bars), GPU (load, temp, watts, sparkline, VRAM, clock), memory (bar, swap). `components/Sparkline.qml` scrolls smoothly between samples.
- Clock island's control-center button hidden until phase 4.
- Quickshell hot-reloads on file save; `obelisk reload` not needed for QML edits.

## Audit: bar islands + control center (2026-12-01)
| Expected | Status |
|---|---|
| Clock: click for a calendar | added `popouts/CalendarPopout.qml` (Monday first, ISO week numbers, month glide, back-to-today) |
| Volume in the bar: icon by level, scroll ±5 %, middle-click mute, tooltip with level + device | added (clock island) |
| Status icons only when notable: microphone in use (red, names the apps), headset battery ≤ 20 %, Do not disturb, Keep awake, network down | added (clock island); mic = Pipewire capture streams |
| Hover tooltips (tray items, bar buttons, control footer) | added `components/Tooltip.qml` (PopupWindow under the item, 450 ms delay); IconButton has `tooltip` |
| Focused app name: click for window actions (minimise, maximise/restore, full screen, keep on top, close, force quit) | added `popouts/WindowPopout.qml`, `Tasks.windowAction` on the last real window (popouts steal focus) |
| Stats card: what is using the PC + full monitor | added "Busiest apps" (top, LC_ALL=C, grouped by name, share of whole PC, while open only) + "Open Vantage" |
| Control tiles: right-click opens the matching System Settings page | added |
| Screenshot button | added tile (spectacle -r) |
| Per-app mute | added (click the app icon) |
| Wireless headset battery | added next to the output device when it is the headset (`/sys/class/power_supply/*` with scope Device) |
| Seek in the now-playing card | added (Slider when the player can seek) |
| Power button | opens launcher with "power" → lock / sleep / restart / shut down / log out (all tagged "power") until the power menu exists |
| Notifications list / bell | phase 5 |
| Brightness, battery, power profiles | left out on purpose (desktop PC) |
- Untested by hand: window actions (would act on the user's windows), tooltips, scroll volume, seek, per-app mute, screenshot tile.
- DP-1 got enabled 2026-12-01: screenshots are now 6000 px wide, DP-2 starts at x=2560.

## Old tray removed + quiet options (2026-12-01)
- Plasma panel 59 (bottom: clock, system tray, Cadence widget, minivolume) removed via scripting; backup `../backups/plasma-appletsrc.before-obelisk-tray`. No Plasma panels left. Tray items still register (StatusNotifierWatcher lives in kded) and show in the Obelisk tray island. `obelisk restore-plasma-dock` restores the pre-dock layout (both panels).
- (Replaced the same day, user found the chips too big:) one speaker button on a card toggles "no sound from <app>" with a 2 s header confirmation ("Sound off for X" / "Sound back on"); right-click a pop-up for: hide pop-ups from app, sound per app, sound per kind, dismiss, clear all from app.
- BUG FIXED: pop-ups took no input at all (no hover, buttons like Spectacle's "Annotate" dead). The input mask used `list.contentItem`, but with a BottomToTop ListView the contentItem rect sits below the drawn cards. Mask now uses `cardsArea` computed from list height − contentHeight.
- PopMenu width now follows its longest entry (FontMetrics), menus no longer truncate.
- Old (superseded) quiet options: speaker button on a notification opened chips: "No sound from <app>" (`settings.silencedApps`), "No sound for <kind>" from the `category` hint prefix (`settings.silencedKinds`, e.g. transfer → "downloads and transfers"), "Hide pop-ups from <app>" (`settings.mutedApps`). Control center group headers have the same sound/pop-up toggles; a "Quiet:" chip row lists everything silenced, click to undo.

## Bar polish pass 3 (2026-12-02, "don't like how the top bar looks")
- `components/Island.qml` is now an Item: RectangularShadow (Qt 6.9+, no layer), top-to-bottom gradient fill (`Theme.color.islandTop/Bottom`, 94 % opaque), hairline white edge, faint top highlight line, inner clip. `lit` replaces setting `color`/`border.color` from outside. Bar sizes in `Theme.bar` (island 34, top 6, edge 10, gap 8); bar window is 20 px taller for the shadows (exclusive zone unchanged, input still masked).
- Stats: load right-aligned in a fixed "00%" box (no more wide gaps), temperature smaller and faint on the same baseline, icons faint unless hot.
- Tray: icons desaturated (MultiEffect saturation −0.88, 82 % opacity), full colour on hover or NeedsAttention.
- Clock island: alert statuses (mic in use, headset low, no network) on a faint red plate; volume glyph dimmed; divider; date then time.
- App island: divider + active window's icon (`Tasks.activeIcon`, DecorationRole) before the name.
- Untested: hover states, music island look (nothing was playing), slim bar on DP-1.
- Docked bar (same day, "don't like seeing wallpaper and gaps above a maximized browser"): when any non-minimized window on that screen and desktop reaches the bar (top ≤ exclusive zone + 2 px: maximized, snapped halves/corners, dragged up), `bar.docked` → full-width solid strip (`Theme.color.strip`, hairline bottom), islands `flat` (shadow/gradient/edge fade out, faint plate stays) and move to y 3 (centred in 40 px). Auto-hide was rejected: a top-edge reveal fights browser tabs at the same edge. Live check via a debounced scan of a screen+desktop-filtered TasksModel (`TasksModel.filterNotMaximized` missed snapped windows).
- Untested: the undock fade when the last such window goes away (no window was moved during testing).
- Music island idle state (2026-12-02, "island for Cadence so I can easily start listening"): with nothing playing (and Cadence installed) the centre island shows the Cadence icon + "Play music". Click → `Media.startListening()`: starts `cadence --hidden` (tray, no window) or tells a running one `ctl play`, then re-sends `play` every 1.5 s until its MPRIS player has a track and plays (Cadence's launch guard pauses YTM's own resume otherwise); gives up after 40 s (launch) / 8 s (already running), opening the window if no track ever showed. Right-click opens Cadence. Icon pulses and the label reads "Starting Cadence…" meanwhile.
- Verified by the user 2026-12-02: click started Cadence hidden and music played after ~4 s (the later pause was the user).

## Music island redesign (2026-12-02)
`bar/MusicIsland.qml`: title + dim artist, small equaliser while playing (stops when paused, hovered or gaming), scroll = player volume (shown in the artist spot), middle-click = play/pause. `popouts/MusicPopout.qml`: hero card lit by the blurred cover, big cover (click = play/pause, shrinks when paused), `FatSlider` volume, album shelf scrolls with the wheel and fades at the edges. Old files in `../backups/*.before-redesign`. Verified in hidden showcase KWin with a fake Cadence player; wheel/click untested by hand.

## Top bar editor (2026-12-02)
Settings → Top bar (`settings/PageTopBar.qml`): map of the bar (drag pieces between Left/Middle/Right, or Move buttons), add/remove pieces, switches per piece, hide single tray icons, "My buttons" piece (`bar/QuickIsland.qml`: apps + quick actions). Model and actions in `services/BarLayout.qml`; settings `barLayout` (empty = standard) + `bar*` keys; `bar/Bar.qml` builds the zones from it. Right-click an empty spot on an island, or launcher "Customize the top bar", opens it. Each piece at most once; other screens only show music + clock. Backup: `../backups/obelisk-before-topbar-editor/`. Verified in hidden KWin via temporary IPC; drag and clicks with a real mouse untested.

## UX polish pass (2026-12-28)
- Tooltips, hover and pointer shapes made the same on every island. The music and download cards that open by hover leave the keyboard with your window; a click pins them.
