# Obelisk shell — status

Plan: `~/.claude/plans/lets-vibe-code-the-effervescent-harbor-of-48b0c95d-974d-44f4-b7fe-5754f58c5cfd.md`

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

## Measurements (2026-12-01, both shells running side by side)
| | obelisk (bar only) | plasmashell |
|---|---|---|
| idle CPU | ~0.15 % (30 ms / 20 s) | ~0.9 % (90 ms / 10 s) |
| private memory | 134 MB | 203 MB |
qs anon memory is mostly the NVIDIA GL context; check again once more parts exist.

## Untested
- Clicks through the gaps between islands (mask), tray menus, music hover with a real mouse.

## Done — Phase 2 (dock), 2026-12-01
- `dock/Dock.qml`: own TasksModel (grouped by app, brave/curseforge ungrouped like the old Plasma dock, launchers from `settings.pinned`, starts empty because the Plasma dock had none). Layer window full-width x 150 px, exclusion ignored; input mask = 2 px bottom trigger strip (min 360 px wide) while hidden, panel (+ menu) while shown.
- Shows on pointer at bottom edge, when nothing is focused, or while its menu is open; hides after `dockHideDelay` (400 ms). Slide/fade via AnimInOut. Hidden during GameMode.sleeping.
- `dock/DockItem.qml`: Kirigami.Icon from the task's decoration, hover lift 5 px + 1.06 scale, press dip, startup pulse, dots per window (max 3), accent pill for focused app, red for attention, name label above.
- Click: launch / activate / minimise if active / cycle a group's windows. Middle: new window. Right: `dock/DockMenu.qml` (window list, New window, Pin/Unpin, Close).
- Add/remove/displace transitions on the ListView; panel width glides.

## Untested (needs a real mouse)
- Dock hover reveal, hide delay, menu, labels, pin persistence. While Plasma runs, its own dock sits underneath ours.

## Done — Phase 3 (launcher), 2026-12-01
- `launcher/Launcher.qml`: Overlay layer on DP-2, exclusive keyboard while open, dim backdrop, 720x580 card (glide/scale in). Empty query: FREQUENT (usage-ranked, top 12) + ALL APPS grid, 6 columns, gliding highlight, arrows/Tab/Enter. Query: header rows + results list (Apps, Games, Files, Calculator) with gliding highlight; Enter launches, Shift+Enter shows a file in Dolphin, Esc clears then closes.
- `services/Search.qml`: DesktopEntries (noDisplay hidden), word/prefix/contains match, letter-order match on names only, weak matches dropped when strong ones exist, usage boost (`~/.config/obelisk/usage.json`, decays per week). Calculator = `qalc -t` only when the text looks like math. Files = `fd` over $HOME (hidden + git-ignored skipped, depth 7, 60 max) because plocate's DB excludes /home (bind mount pruned). Steam = `tools/steam-games` (appmanifests over all libraries, icon from librarycache; games that already have a .desktop entry are skipped).
- `qs ipc -c obelisk call shell search <text>` opens the launcher pre-filled; `results` dumps the first results.
- Opens with Meta or Meta+S.

## Gotchas (launcher)
- Shell needs `//@ pragma Env QT_QPA_PLATFORMTHEME=kde`, or theme icons (firefox, folder...) aren't found.
- After a Quickshell hot reload (file save) theme icon lookups can fail; `obelisk reload` (full restart) fixes it. Normal use is unaffected.
- Delegates that declare any `required property` don't get `modelData` unless it is declared too (otherwise `modelData` silently resolves to an outer one, e.g. the ShellScreen).
- Some .desktop files point at icon files that don't exist (Antigravity, EA App); cells fall back to a generic icon.

- Memory: an all-apps Repeater cost ~200 MB (≈1 MB per icon via the KDE icon engine, plus delegates). Now a virtualized GridView inside a Loader that exists only while open and for 3 min after (`keepAlive`). Shell private memory: ~160 MB idle, ~240 MB with launcher open. Icons decode at sourceSize 64 (IconImage decodes at 0 = full size first).
- Grid highlight uses delegate x/y (reactive), not mapToItem (not reactive to layout).

## Untested (needs real use)
- Launching from the launcher (apps, games, files), usage ranking over time, mouse hover in grid/list.

## Polish pass 2 (2026-12-01, user feedback)
- Dock hid while hovered: when it revealed, the input region switched from the 2 px edge strip to the panel, which ends 8 px above the edge, so the pointer that revealed it was suddenly outside and the dock hid after 400 ms. Now the shown input region is `hotZone` (panel + 16 px sides + 10 px above, down to the screen edge), and one HoverHandler on a window-filling item decides "pointer in" for trigger, zone and menu alike.
- Launcher favourites: right-click any app (grid or search result) → Open / Add to / Remove from favourites (`components/PopMenu.qml`, shared with the dock). `settings.favourites` (desktop ids). FAVOURITES section (all of them, wraps) above FREQUENT (one row, favourites excluded) above ALL APPS. After toggling, the grid scrolls to the top and selects the favourite.

- Menus have glyph icons (open, star/starFilled, plus, pin/unpin, close, kill). Dock menu: "Force quit" sends SIGKILL to every distinct AppPid of the app's windows; PopMenu entries with `confirm` need a second click (the entry turns red and reads "Click again to force quit"). Dock window is 480 px tall so the menu isn't clipped (input stays masked).

## Favourites arranging (2026-12-01)
- `settings.favourites` items: "app-id" or `{ "name", "apps": [ids] }` (JsonAdapter `var`; arrays come back as non-Array sequences, so use `Array.from`, not `Array.isArray`). Logic in `Search.qml` (`moveFavourite`, `groupFavourites`, `renameGroup`, `ungroup`, `removeFromGroup`, `moveInGroup`); a group left with one app turns back into that app. Tested via IPC.
- `launcher/ArrangeGrid.qml`: drag a tile (8 px threshold) and the others glide to preview the new order; hold over the middle of another tile for 260 ms to group (accent plate); on release the tile glides home, then the change is saved. `dragOutRemoves` (group card): dragging out of the card takes the app out of the group.
- `launcher/GroupTile.qml` (2x2 mini icons). Group pop-up card over the grid: editable title (click, Enter saves, Esc cancels), its own ArrangeGrid (reorder, drag out), dim backdrop click / Esc closes.
- Menus: favourite app (Open, Remove from favourites), group (Open group, Rename, Ungroup, Remove group from favourites), app in group (Open, Take out of group, Remove from favourites).
- Untested: real mouse drags (no input injection allowed).

## Audit: launcher + dock vs everyday expectations (2026-12-01)
| Expected | Status |
|---|---|
| Dock: pinned + running apps, click to open/focus/minimise, window cycling, right-click windows/new/pin/close | had |
| Dock: force quit | had (confirm twice) |
| Dock: drag icons to reorder (pins saved via `syncLaunchers`) | added (live `TasksModel.move`, untested with a mouse) |
| Dock: Meta+1..9 opens Nth app (dock flashes, icon lifts) | added; keys moved from plasmashell "activate task manager entry N" by `tools/meta-key` |
| Dock: scroll on icon steps through that app's windows | added (untested) |
| Dock: unread count bubble, progress bar, urgent pulse | added: hub listens to `com.canonical.Unity.LauncherEntry.Update` → `services/Badges.qml`; verified with a fake signal; Spectacle already sends progress |
| Dock: window thumbnails on hover | NOT possible yet (needs screencopy of toplevels; KWin lacks the protocol Quickshell uses) |
| Dock: trash, show desktop | not done (no desktop icons by design) |
| Launcher: search apps/files/games/math, favourites, groups, frequent | had |
| Launcher: categories (Internet, Games, Media, Graphics, Office, Development, System, Utilities) | added as chips above the grid; only categories with apps show |
| Launcher: System Settings pages in search (bluetooth, mouse, display...) | added: `tools/settings-pages` lists kcm_*.desktop, `DesktopEntries.byId` resolves them (applications list omits NoDisplay) |
| Launcher: lock / sleep / restart / shut down / log out by typing | added; restart, shut down and log out need a second Enter |
| Launcher: "Search the web for …" | added (`settings.webSearch`, Google by default) |
| Launcher: app's own actions in right-click (New private window...) | added (`DesktopEntry.actions`, max 6) |
| Launcher: Pin to dock from right-click | added (writes `settings.pinned`; dock re-syncs) |
| Launcher: hide an app (still findable by search, "Show in launcher" undoes) | added (`settings.hiddenApps`) |
| Launcher: recent files, "new app" marker | not done |

## Rollout state (2026-12-01)
- Plasma dock (panel 23) removed; backup `../backups/plasma-appletsrc.before-obelisk-dock`, restore with `obelisk restore-plasma-dock`. kwinrc backup `../backups/kwinrc.before-obelisk-dock`.
- Bare Meta: in Plasma 6 it is a normal kglobalaccel shortcut (plasmashell "activate application launcher"), not kwinrc ModifierOnlyShortcuts (that entry is ignored while Meta is bound there). `tools/meta-key obelisk|plasma` moves it between Plasma's launcher and the KWin-script "Obelisk: Launcher" action (Meta + Meta+S); `obelisk on/off/restore-plasma-dock` call it. Verified 2026-12-01: tapping Meta toggles the launcher.
- Plasma still runs for wallpaper, panel 59 (clock/systray/Cadence widget), notifications, OSDs, volume keys.
- obelisk.service enabled at login (user ran `systemctl --user enable obelisk.service`, 2026-12-01).

## Done — Phase 4 (control center), 2026-12-01
- `popouts/ControlPopout.qml` (Meta+A → right edge; clock island sliders button → under the clock). Tiles: Wi-Fi (only with a Wi-Fi device) / Network (wired status, opens kcm_networkmanagement), Bluetooth (only with an adapter; this PC has none → harmless bluez warning in the log), Night light, Do not disturb, Keep awake. (Power profile control removed on request: desktop gaming PC, profile must never change; no battery/brightness either.) Output + mic sliders with mute, device name, fold-out device picker (Pipewire preferredDefault*). Per-app volume for playing streams. Now-playing card. Footer: System Settings, lock, power (opens launcher prefilled "shut down" until the power menu exists).
- `services/Audio.qml` (Pipewire + PwObjectTracker), `services/Sys.qml` (Networking, Bluetooth, night light, DND, keep awake, profile), `components/Slider.qml`.
- Night light: `kwriteconfig6 --notify --file kwinrc --group NightColor --key Active` (verified via KWin NightLight DBus `enabled`); without `--notify` KWin ignores it, `reconfigure` doesn't help.
- DND: plasmanotifyrc [DoNotDisturb] Until (with --notify) while Plasma still owns notifications. Untested: no DBus property exposes Plasma's DND state and test popups didn't show either way.
- Keep awake: IdleInhibitor on the primary bar window.
- Popouts opened without an anchor (keyboard) sit at the right edge (`Ui.toggle` resets the anchor).

## Hover polish (2026-12-01, "hover looks flickery")
- `Theme.anim.hoverIn/hoverOut` (90 / 280 ms) + `components/HoverAnim.qml`, `HoverColor.qml`: hover feedback reacts fast and fades out slowly, so grazing an edge no longer blinks. Used by IconButton, tray, PopMenu rows, stats island, control tiles/device rows, launcher chips, dock lift/scale.
- Dock name labels: appear after the pointer rests 380 ms on an icon, then follow instantly between icons; reset 250 ms after leaving icons (was: a label popped for every icon swept over).
- Slider: fixed 5 px track (was 4→6 jump), knob always visible small and grows on hover (was popping from nothing).
- Music island: collapses 450 ms after the pointer leaves (no open/close oscillation at its edges).
- Launcher card, group card, dock labels: layered while fading/scaling so text glides instead of stepping per pixel; unlayered when settled (crisp).
- Caution for testing: the launcher grabs the keyboard; opening it from scripts while the user types eats their keys.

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

## Pop-up motion rework (2026-12-01, "pop-up animations feel bad")
- Was: every pop-up was its own full-screen layer window, mapped on open and unmapped on close (first frames of the motion lost to surface creation), whole card incl. a blur shadow re-rendered as one layer (hover changes redid the blur), scale from the card top, close + reopen when switching.
- Now: `popouts/PopoutHost.qml`, one always-mapped window per screen (input mask empty when closed, everything below the bar when open). Pages (`Popout.qml` is now a plain Item page: name, cardWidth, content) live inside one card.
  - Open: card grows from the point under the clicked island (Scale origin = anchor centre), drops 10 px, fades; page content fades in 70 ms later. Close: content first, then card, faster.
  - Switching pop-ups while one is open: card morphs size/place, old content out, new in. Content growing (device list) animates the height.
  - Shadow is its own layered rectangle; the card is layered only while moving (text glides, crisp when settled).

## Done — Phase 5 (notifications + OSD), 2026-12-01
- Notifications were owned by **swaync** (user unit), not Plasma. User approved: `systemctl --user disable --now swaync.service` (undo: `systemctl --user enable --now swaync`). Now `services/Notifs.qml` (Quickshell NotificationServer, tracked = history until dismissed) owns org.freedesktop.Notifications.
- Pop-ups `notifs/NotificationPopups.qml`: bottom-right of DP-2, Overlay layer, newest in the corner (ListModel insert at 0, BottomToTop), max 4, slide in from the right, older glide up, leave right. Hidden while the control center (which lists them) is open.
- `notifs/NotificationCard.qml`: app icon/name/age, close on hover, picture, title, markup body (links open), action buttons, countdown hairline (6.5 s or app timeout, paused on hover, fresh on update), critical = red border and no timeout, click = default action, middle-click/× = dismiss, swipe right to dismiss. Compact mode for history.
- Sound: `pw-play` ocean message-new-instant at 60 % unless low urgency, DND or gaming. DND = `settings.dnd` (control tile). Gaming: nothing shown, one "N notifications arrived" card after the game.
- Control center: NOTIFICATIONS list (scrolls past 260 px) + Clear all; accent dot on the bar's control button for unread.
- OSD `osd/Osd.qml`: pill above the dock, rises in, live bar + %, sinks after 1.4 s; volume, mic, output-device switch. Shown for keys, bar-icon scroll and changes from other apps; not for our own sliders (`Audio.fromUi`).
- Volume keys: kglobalaccel "kmix" actions moved to KWin-script "Obelisk: Volume up/down/... Microphone ..." by `tools/meta-key` (also on `obelisk on/off`). App volume rows grouped per app (java ×3).
- Gotcha: `property real left` in an Item → "Cannot override FINAL property"; a missing import in one page takes the whole shell down (service failed → `systemctl --user reset-failed obelisk`).

## Notifications/OSD audit (2026-12-01)
- Double volume pop-up: Plasma's kded module `audioshortcutsservice` calls org.kde.osdService.volumeChanged on every volume change. Disabled (`setModuleAutoloading false` → `~/.config/kded5rc [Module-audioshortcutsservice] autoload=false`, unloaded); `obelisk on/off` toggles it.
- Added: timed Do not disturb (right-click tile: 1 h, 3 h, until tomorrow 08:00, until off; `settings.dndUntil`, auto-ends; bar tooltip shows the end time); mute an app's notifications (bell button on a card or group header; `settings.mutedApps`; muted chips in the control center unmute); history grouped per app (2 shown, "Show N more", clear per app); quick reply field for apps that support inline reply (popup layer has OnDemand keyboard focus); progress bar for the `value` hint; media keys (mediacontrol component moved to "Obelisk: Play or pause/Next track/..." by `tools/meta-key`) with a now-playing pop-up (cover, title, artist, state).
- Not done: keeping the list across restarts, caps-lock pop-up.
- Untested by hand: quick reply (needs a chat app that offers it), real media/volume keys, DND menu clicks.

## Old tray removed + quiet options (2026-12-01)
- Plasma panel 59 (bottom: clock, system tray, Cadence widget, minivolume) removed via scripting; backup `../backups/plasma-appletsrc.before-obelisk-tray`. No Plasma panels left. Tray items still register (StatusNotifierWatcher lives in kded) and show in the Obelisk tray island. `obelisk restore-plasma-dock` restores the pre-dock layout (both panels).
- (Replaced the same day, user found the chips too big:) one speaker button on a card toggles "no sound from <app>" with a 2 s header confirmation ("Sound off for X" / "Sound back on"); right-click a pop-up for: hide pop-ups from app, sound per app, sound per kind, dismiss, clear all from app.
- BUG FIXED: pop-ups took no input at all (no hover, buttons like Spectacle's "Annotate" dead). The input mask used `list.contentItem`, but with a BottomToTop ListView the contentItem rect sits below the drawn cards. Mask now uses `cardsArea` computed from list height − contentHeight.
- PopMenu width now follows its longest entry (FontMetrics), menus no longer truncate.
- Old (superseded) quiet options: speaker button on a notification opened chips: "No sound from <app>" (`settings.silencedApps`), "No sound for <kind>" from the `category` hint prefix (`settings.silencedKinds`, e.g. transfer → "downloads and transfers"), "Hide pop-ups from <app>" (`settings.mutedApps`). Control center group headers have the same sound/pop-up toggles; a "Quiet:" chip row lists everything silenced, click to undo.

## Done — Phase 6 (power menu), 2026-12-01
- `power/PowerMenu.qml`: Overlay layer on DP-2, exclusive keyboard, 0.62 scrim. Five 112 px tiles (Lock, Sleep, Log out, Restart, Shut down) rise in with a 28 ms stagger; uptime under them; "Restart to BIOS" pill (`systemctl reboot --firmware-setup`, shown only when `bootctl reboot-to-firmware` says supported).
- Lock/Sleep run at once. Log out/Restart/Shut down/BIOS arm a 5 s countdown (accent ring drains around a seconds digit, status line "Shutting down in 4 s · click again to go now · Esc to cancel"); click again = now, Esc / click outside / arrow keys cancel. Log out/restart/shut down go through `org.kde.Shutdown` (ksmserver), like the launcher entries.
- Keys: Left/Right/Tab move, Down/Up to the BIOS pill, Enter/Space, Esc. Default selection Shut down.
- Opened by Meta+Esc and the control center's power button (was: launcher prefilled "power").
- `qs ipc -c obelisk call power preview <n>` opens it with tile n pressed in dry mode (nothing runs, reset on close); `power state` dumps JSON. Screenshots verified idle + armed.
- Untested: real clicks/keys, the actual log out/restart/shut down/BIOS commands while Plasma's shell is off.
- Seen while testing: an open Claude Desktop dropdown stayed drawn above the Overlay layer (that app's popup, not ours).

## Done — System updater, 2026-12-01 (replaces CachyOS "arch-update" in Konsole)
- Files: `tools/obelisk-updates` (user side: check/run/cancel/ack/clean-cache/history, python), `tools/obelisk-update-root` (root side, run only via `pkexec`, fixed commands, no free-form args), `services/Updates.qml`, `updater/*.qml`, `popouts/UpdatesPopout.qml`. Shared files touched: `popouts/PopoutHost.qml` (page list + instance), `bar/ClockIsland.qml` (import + `UpdatesStatus` line), `services/Search.qml` ("Update the system" system action), `components/Icons.qml` (glyphs update/refresh/history/warning).
- State: `~/.local/state/obelisk/updates/` (`check.json`, `progress.json` live run, `history.json` last 40 runs with every package change from pacman.log, `acks.json`, `aur-maintainers.json`, `logs/`). Prefs: `~/.config/obelisk/updates.json` (includeAur, snapshot, autoCheck, checkHours=4, dismissed).
- Check (no root, ~4 s): `checkupdates` (temp db), download size via `pacman -Sup --dbpath <checkupdates db> --print-format`, `paru -Qua --nodevel`, `flatpak remote-ls --updates` per installation, launcher entries → "Apps" group with icons, Arch news RSS (manual-intervention items newer than the last update that name an installed package block the button until "I've read it"), disk space (2.5× download + 2 GB), pacman lock, AUR maintainer watch (package that changed maintainer or got orphaned since first seen is held back: hijacked AUR packages spread malware; "Trust and update" acks it), paccache -dk1/-duk0 freeable size. Background check 90 s after start then every 4 h, skipped while gaming.
- Run: started as its own user unit `systemd-run --user --unit=obelisk-update` wrapped in `systemd-inhibit --what=shutdown:sleep`, so a shell restart never interrupts an install and the PC won't sleep/shut down mid-update. One `pkexec` → root helper: read-only btrfs snapshot of / in `/.obelisk-snapshots/pre-update-*` (keeps 2) → private copy of the sync dbs (real ones untouched) → keyrings first if outdated → download everything (`-Suw`, cancellable: "cancel" on the helper's stdin → SIGINT) → `pacman -Syu --noconfirm` from cache (not cancellable) → `flatpak update --system`. Then user flatpaks, then AUR: `paru -S --noconfirm --skipreview --batchinstall --sudo pkexec <names>` (second password prompt; AUR apps must be built as the user). If kwin was updated, `kwin-effects-better-blur-dx` is always rebuilt in that step.
- `--noconfirm` safety: pacman's default answers refuse removals/conflicts, so such a transaction aborts before changing anything; the output is classified into plain explanations (clash → "Open in a terminal", files in the way, deps not fitting yet → wait, download, signature, lock, disk). No partial upgrades: never `-Sy` on the real db without `-u` in the same step.
- After: pacman.log changes → history, new `.pacnew` files (diff vs before), restart reasons (kernel incl. missing `/usr/lib/modules/$(uname -r)`, NVIDIA driver, desktop, core) → "Restart to finish" with a two-click Restart now; bar icon turns into a restart glyph until the next boot. notify-send at the end.
- Bar: `updater/UpdatesStatus.qml` in the clock island, only when updates wait (hidden during games), progress ring while running, restart/failed states. Launcher: type "update". IPC: `qs ipc -c obelisk call updates open|check|state|demo|dismiss`.
- Testing without root: `obelisk-updates run --demo` (or IPC `demo`) replays a realistic run (snapshot, 486 downloads, installs, hooks, AUR builds) through the real parser and UI; nothing is installed and no history is written. Cancel + classify unit-tested with fake pacman output.
- Restore point rollback (manual, systemd-boot can't boot snapshots): from a live USB mount the top-level subvolume, `btrfs subvolume snapshot @/.obelisk-snapshots/<name> @new`, swap `@` and `@new`. Delete old ones with `btrfs subvolume delete`.
- pkexec runs the helper from this (user-writable) repo. Fine while every run asks for the password; before ever adding a passwordless polkit rule, install the helper root-owned (e.g. /usr/local/lib/obelisk/) and point the rule at that path only.
- Untested: a full real run (the first one, 2026-12-01, stopped at the sync step, bug above). pkexec from the systemd-run unit DID work (password prompt shown, root helper ran). Still untested: pkexec from the `systemd-run --user` unit (polkit 128 falls back to the user's display session, should work), paru with `--sudo pkexec` without a tty, real pacman output parsing. 
- Old CachyOS updater off (user asked, 2026-12-01): `systemctl --user mask arch-update.timer` (it is enabled globally in /etc, so disable alone doesn't stick; undo: `systemctl --user unmask arch-update.timer`) and tray autostart hidden with `~/.config/autostart/arch-update-tray.desktop` (Hidden=true; delete it to undo).
- BUG FIXED (first real run, 2026-12-01): sync of the private db copy failed with "Permission denied" on `*.db.part`: pacman 7 downloads as the sandbox user `alpm` (`DownloadUser = alpm`) and `mkdtemp` made the dir 0700 root. Now chmod 0755. Permission errors are now explained as an updater fault, not "download failed". Nothing was changed by that run except one restore point (`/.obelisk-snapshots/pre-update-2026-12-01_164954`).
- Gotchas: `font.pixelSize` must be an int (10.5 took the whole shell down); a Flow with `visible: visibleChildren.length > 0` never shows (children of an invisible item are invisible).

## Done — Phase 7 (wallpaper), 2026-12-01
- `wallpaper/Wallpaper.qml`: Background-layer window per screen (empty input mask) → `WallpaperView` (two `WallLayer` slots, new one crossfades in over 700 ms once loaded). Stacks above plasmashell's own desktop windows (checked via KWin stackingOrder), so Plasma's wallpaper is hidden but still drawn while plasmashell runs.
- `WallLayer.qml` kinds: image (PreserveAspectCrop, decoded at screen size), gif (AnimatedImage), video (QtMultimedia MediaPlayer, muted, looped; **untested**, no videos in the folder), flow (generated). Everything pauses while GameMode.sleeping.
- Generated scenes: `wallpaper/shaders/flow.frag` → `flow.frag.qsb` (`/usr/lib/qt6/bin/qsb --qt6 -o flow.frag.qsb flow.frag`; recompile after edits, then `obelisk reload`, the .qsb isn't hot-reloaded). Modes silk / aurora / contours; 7 presets in `services/Wallpaper.qml` (each with its own accent). Drawn at 1/3 size, scaled ×3, 24 fps.
- Cost (DP-2 + DP-1): picture ≈ 0.7 % of one core, GPU idle clock; silk ≈ 3 % of a core, GPU 19 % at 510 MHz (stays in low clocks). Before the 1/3-size change silk was 42 % GPU.
- `tools/wallpapers list|thumbs|palette|accent`: thumbs 384x216 in `~/.cache/obelisk/wallthumbs/` (sha1 of path+mtime+size; 400 pictures ≈ 11 s first run, started niced at shell start). Palette: magick 14-colour histogram, scores count^0.6·sat^1.4·(1−|L−0.5|), tamed to S 0.28–0.58 / L 0.58–0.70; no colourful colour → neutral #8c9099. Writes `colors.json` atomically.
- Theme accent now animates (900 ms) whenever `colors.json` changes, so a new wallpaper recolours the shell with one fade.
- Settings: `wallpaper` ("" = Lucid Aurora 07), `wallpaperDir` ("" = ~/Pictures/Wallpapers), `accentFromWallpaper` (true).
- Picker `wallpaper/WallpaperPicker.qml` (Meta+Shift+W): Overlay on DP-2 shows the wallpaper itself full screen over the windows, bottom sheet with folder chips (Generated first, "Other" last; wheel scrolls them), horizontal strip of 288 px tiles (hover lift, accent ring + check on the current one, play mark on gif/video, generated tiles are live mini shaders that move on hover), "Colours follow wallpaper / Colours fixed" chip, open-folder button. Click / Enter applies with the crossfade; ←/→ move, Tab/↓ ↑ change folder, Esc or click on the picture closes.
- IPC: `qs ipc -c obelisk call wallpaper set <path|flow:id>`, `wallpaper grab <file.png>` (half-size PNG of DP-2's wallpaper, no windows involved).
- Gotcha: the picker's window is 0 wide on its first frame, so positioning the strip there silently fails; it re-centres on width change.
- Untested by hand: mouse clicks/wheel in the picker, gif and video wallpapers on screen.

- Picker strip: tiles sit 10 px down (6 px when hovered) with 4 px side margins, so the hover lift and the 3 px ring no longer get clipped by the strip.
- Plasma's shell stopped 2026-12-01 (user's OK). `obelisk on` now also **masks** plasma-plasmashell (stays off at login; it's only Wanted by plasma-core.target, so login doesn't break); `obelisk off` / `restore-plasma-dock` unmask first. User ran `obelisk on` 2026-12-01: plasma-plasmashell is masked now.
- With plasmashell gone, Klipper (clipboard history, lives inside plasmashell in Plasma 6) is gone too until phase 8.

- Generated wallpapers now advance every screen frame (FrameAnimation, 165 Hz on both monitors) unless `wallpaperFps` > 0 (then a Timer at that rate). `wallpaperMotion` false freezes them. Picker mini previews also use FrameAnimation.
- 2026-12-01 17:00: a system update moved NVIDIA userspace to 620.73 while the loaded kernel module stays 620.70 until reboot. The shell restarted after that fell back to Mesa llvmpipe (software): ~10 cores busy with the silk/contour shader. `wallpaperMotion` set false until the reboot; turn it back on and measure 165 Hz cost after (24 fps baseline: silk ≈ 3 % of a core, GPU 19 % at 510 MHz). Check with `grep -c gallium /proc/$(systemctl --user show -p MainPID --value obelisk.service)/maps` (0 = on the GPU).

- After the reboot (driver 620.73 matched): `wallpaperMotion` back on, shell on NVIDIA again (qs in nvidia-smi, 259 MiB). 165 Hz cost, measured with Sunshine streaming in the background (noisy): still picture ~99 W / 832 MHz; contours 165 Hz 106–144 W; silk 165 Hz ~214 W / 1971 MHz (full boost); silk at 60 fps ~106 W. The shader renders even when windows cover the desktop.

- 120 fps (user's pick, now the default `wallpaperFps`): one FrameAnimation at screen rate that only advances the shader when ~1/120 s has built up (carry kept, so 120 updates/s on average; on 165 Hz frames alternate 1 and 2 refreshes). Measured same conditions (no Sunshine): frozen 63 W / 302 MHz, shell 0.9 % of a core; 120 fps 122 W / 1463 MHz, shell ~23 %; 165 Hz 142 W / 1631 MHz, shell ~17 %. kwin ~20 % of a core either way.
- Pause when covered (`wallpaper/Wallpaper.qml`): per-screen TasksModel (filterByScreen, current desktop, no minimized/hidden). Covered = any maximized/fullscreen window, or a 32x14 sample grid ≥ 97 % inside window rects (tiled windows with thin gaps count). Re-checked 150 ms after model changes and every 2 s. Logs "wallpaper DP-x covered, paused / visible, moving". `qs ipc -c obelisk call wallpaper covered` shows DP-2's state. Detection matched KWin's real window list (DP-2 50 %, 1 window). **Untested:** the actual pause with a covering window (didn't open test windows over the user's screens). Translucent/blurred windows still count as covering.

## Done — Phase 8 (clipboard, Windows Win+V style), 2026-12-01
- Recording: `services/Clipboard.qml` runs `wl-paste --type text|image --watch cliphist -max-items 500 store` as shell children (restart after 2 s if they die). KWin has ext-data-control, wl-clipboard 2.3 uses it. Existing cliphist DB (~/.cache/cliphist/db) kept. Password-manager copies (x-kde-passwordManagerHint → CLIPBOARD_STATE=sensitive) are skipped by cliphist (untested).
- `tools/clip list|copy|pin|unpin|delete|clear` (uid = sha1 of the cliphist preview line). Text decoded once to `~/.cache/obelisk/clip/<id>.txt` (1500 chars), pictures to `<id>.<ext>`; cache pruned to live entries. Gotcha: `cliphist decode` needs "id<TAB>…" on stdin, a bare "id\n" fails.
- Pins live in `~/.local/share/obelisk/clip-pinned/` (index.json + raw bytes), so they survive "Clear all" (= cliphist wipe) and the 500 limit; a pinned entry gone from cliphist still lists in its old place and copies from the store. Verified by deleting a pinned entry from cliphist.
- Panel `clipboard/ClipboardPanel.qml`: Overlay window on the screen under the pointer; 372 px card just below-right of the pointer (flips up near the bottom edge). Header "Clipboard" + "Clear all" (only when unpinned entries exist). Cards: text up to 4 lines (word wrap), pictures up to 150 px tall with rounded corners; hover/selected → "…" (Pin/Unpin, Delete), right-click same; pinned mark at top right. Click / Enter copies and closes, ↑/↓, Del, Esc; click outside closes. Empty state "Nothing copied yet".
- Meta+V: `tools/meta-key` moves it from Klipper (plasmashell "show-on-mouse-pos") to "Obelisk: Clipboard"; the KWin script sends `Command("clipboard", "x,y")` with `workspace.cursorPos`, `Ui.clipboardAt` toggles. Verified via kglobalaccel invokeShortcut (opened at the pointer, second press closed).
- Auto-paste (user OK'd ydotool for this, 2026-12-01; setting `clipAutoPaste`, default true): the shell runs `ydotoold -m` (keyboard only, EV_KEY, no virtual mouse) on its own socket `$XDG_RUNTIME_DIR/obelisk-ydotool.socket`. Picking an entry closes the panel, `tools/clip paste <uid> normal|terminal` copies (wl-copy, waits until it owns the clipboard), sleeps 220 ms for focus to return, then sends Ctrl+V, or Ctrl+Shift+V when the last focused app is a terminal (list in Clipboard.qml). Off → click only copies.
- Everyday extras (user asked for "what a non-technical user expects"): search field (focused on open, typing filters, Esc clears then closes, "No matches"), item count ("12 of 40" while searching), thin scrollbar that widens on hover and can be dragged, "Clear all" asks for a second click (forgets it after 3 s, tooltip "Pinned items stay"), menu Paste / Copy only / Open link (web addresses get a link icon and accent colour) / Pin / Delete, middle-click pins, picture caption "Picture · W × H", PageUp/PageDown/Home/End/Menu keys, hover tooltip "Click to paste · right-click for more", footer hint line. Blank lines collapse in previews.
- No emoji/GIF/symbol tabs.
- Untested by hand: the actual auto-paste into an app (didn't inject keys into the user's windows; helper connection and keyboard-only device verified), mouse use in the panel, the menu, Clear all on the real history, scrollbar drag.

## Wallpaper polish (2026-12-01, "features a non-technical user would expect")
- Picker sheet (322 px): search field (focused on open; matches names and folder names across everything, names show "· folder" while searching), folder chips with fade edges, "Recent" chip (last 12 used, incl. pictures from anywhere), "Surprise me" (random from the folder), "Browse…" (closes the picker, kdialog file chooser for any picture/video, reopens the picker on the result). Horizontal scrollbar under the strip. Tiles: pulse until the preview loads, "Moving" badge on gif/video/generated, "…" on hover + right-click menu: use on all screens / only on the left / right screen, slideshow from this folder, show in file manager, remove from Recent. In-use tiles show a check plus "Left screen"/"Right screen" when only on one. Bottom row: Fit (Fill / Fit / Stretch / Center / Tile, each with a one-line explanation), Slideshow (off, 5/15/30 min, hourly, daily; uses the open folder; skips while a game is full screen and catches up after), Motion on/paused, colours follow wallpaper, Undo (back to how it was when the picker opened; also Ctrl+Z), hint line, tooltips on every option.
- Settings: `wallpaperScreens` (per-screen override map; "all screens" clears it), `wallpaperFit`, `wallpaperSlideshow` (minutes) + `wallpaperSlideshowFolder`, `wallpaperRecent` ([{path,name,thumb}]). The shell's colours come from the main screen's (DP-2) wallpaper.
- Fit / Center fill the empty sides with `wallpaper/Backdrop.qml`: the picture blurred at 1/32 size and scaled up smoothly (blurring at full size left pixel-art blocks).
- `tools/wallpapers thumb <file>` makes the preview for a picture outside the folder.
- IPC: `wallpaper setOn <src> <screen>`, `wallpaper shuffle <folder>`, `wallpaper state`.
- Verified via IPC + grabs: Fill/Fit/Center/Tile render, per-screen override, shuffle, slideshow changed the wallpaper after 1 min, outside picture gets a Recent preview. User's setup restored afterwards (Contours · Mono, Fill, slideshow off, Recent cleared).
- BUG FIXED: settings changed by one action in several fields got reverted within a second (FileView wrote asynchronously, the file watcher then reloaded an older write). `Config.qml` settings FileView now has `blockWrites: true`.
- Gotcha: inline `component X: …` declarations fail in this Quickshell ("X is not a type"); put reusable pieces in their own file (`components/Chip.qml`, `wallpaper/Backdrop.qml`).
- WARNING in the log since the 6.12.1 update: "Quickshell was built against Qt 6.12.0 … likely to cause crashes … must be rebuilt". Needs a quickshell rebuild/update (user decision, needs sudo).
- Untested by hand: mouse use of the new chips/menus, Browse… dialog, scrollbar drag, Undo button.

## Wallpaper: wheel + colour search (2026-12-01)
- Mouse wheel did nothing on the strip/folder chips: the horizontal ListView swallows wheel events before a WheelHandler on it. Now a MouseArea with `acceptedButtons: Qt.NoButton` over each list (z 5; clicks and hover pass through) calls `win.glide()`: wheel up/down or sideways, 260 ms OutCubic glide, steps add up; touchpads (pixelDelta) scroll directly. **Untested with a real mouse.**
- Colours: `tools/wallpapers colours` (also run after `thumbs`) classifies each thumbnail (64x36, 10-colour histogram) into red/orange/yellow/green/teal/blue/purple/pink/brown/white/grey/black with its share; vivid colours weigh 1.6x; kept if ≥ 6 % (≥ 25 % for black/grey/white). Cached in `~/.cache/obelisk/wallthumbs/colours.json` (400 in < 1 s); `list` adds `colours`. Presets carry hand-set colours.
- Picker: 12 colour dots after the search field (click = all wallpapers with that colour, most of it first; click again or Esc = back), and typing a colour word (red, gray/grey, dark, cyan, violet, magenta, …) does the same; colour + name words combine. Spot-checked a contact sheet: red/yellow/teal/pink right; "orange" also catches peach/cream.
- IPC for tests: `picker colour <name>`, `picker search <text>` (return the result count).

## Done — Phase 9 (window side), 2026-12-01
- Backups: `../backups/{kwinrc,kdeglobals,darklyrc}.before-phase9-20261201-1749`.
- `kwin/obelisk-windows` (KWin scripted effect, category toplevel-open-close-animation; installed to ~/.local/share/kwin/effects): open = fade + scale 0.94→1 + rise 14 px, OutQuint 320 ms; close = fade + 0.96 + sink 6 px, InQuad 200 ms; dialogs/transients smaller and faster; minimize = shrink to a small card (keeps shape) + glide to the dock icon (`iconGeometry`) or, without one, to the bottom middle of the window's screen, InOutCubic 380 ms; restore = backwards, OutQuint; interrupted minimize/restore reverse via `redirect`. Skips full-screen windows, popups, notifications, lock screen, quickshell, logout/splash, Spectacle's region picker. All durations go through `animationTime()` (global AnimationDurationFactor 0.75). Stock `scale` and `squash` disabled + unloaded; `slide` (desktops) and `maximize` stay.
- Dock now publishes icon spots (`tasks.requestPublishDelegateGeometry`) 600 ms after it shows and when its icons change; KWin computes the spot from the item's place in the dock surface (transforms included), so it only publishes while shown; KWin keeps the last spot.
- `kwin/obelisk-switcher` (KWin/WindowSwitcher, Id obelisk; `kwinrc [TabBox] LayoutName=obelisk`): PlasmaCore.Dialog with `backgroundHints: NoBackground` and our own card (#161619 at 97 %, radius 16, border, shadow), grid of live `KWin.WindowThumbnail`s (260 px, smaller past 8/12 windows, max 3 rows then scrolls), app icon + title under each, gliding highlight plate with a soft ring, hover plate, ✕ on hover, minimized windows dimmed with a "Minimized" tag, arrow keys, click to pick. A plain `Window` root doesn't show in `kwin-tabbox-preview`; the Dialog does. Preview: `/usr/lib/kwin-tabbox-preview kwin/obelisk-switcher/contents/ui/main.qml` (sample windows, safe).
- Snapping: KWin defaults kept (edges = halves, corners = quarters, Shift+drag = the existing 25/50/25 custom layout with 4 px padding).
- Title bars (Darkly): already seamless with app backgrounds (30,30,30) and ~10 px corners; set `CornerRadius=10` in darklyrc [Common] and [Windeco] explicitly (barely visible change). Colours untouched.
- `obelisk install` now installs/enables the effect and switcher too.
- Untested by hand: the animations on real windows (no errors in the KWin log so far, but nothing confirmed opened/closed since), the switcher on real Alt+Tab, minimize flying to the right dock icon.

## Clipboard fix: pictures turning into garbled text (2026-12-01)
- Cause: copies offered only as image/webp (Discord/Electron, some browsers) were picked up by `wl-paste --type image` and handed to cliphist, which only recognises PNG/JPEG/GIF/BMP and files anything else as text ("RIFF…WEBPVP8X" cards). Paste-back also ran `wl-copy` without a type, leaving apps to guess.
- Now one watcher, `wl-paste --watch tools/clip-store`: per copy it reads the offered types; text/plain (or UTF8_STRING…) → stored as text; else any image/* → PNG as is, JPEG/GIF/BMP as is, anything else converted to PNG with magick (first frame); skips CLIPBOARD_STATE sensitive/clear and x-kde-passwordManagerHint. Text wins when both are offered.
- `tools/clip copy` sends `wl-copy --type <detected image mime | text/plain;charset=utf-8>`. `clip list` also shows any leftover picture-bytes-stored-as-text as a picture (magic-byte check, converted to PNG for the preview).
- Repaired the 5 broken WebP entries in place (converted to PNG, stored, originals deleted; they now sit at the top).
- Verified: WebP copy → PNG entry, PNG → PNG, text → text, picture pasted back 3 times in a row stays image/png. Test entries removed, clipboard cleared (it was empty before).

## Done — Phase 10 (lock screen), 2026-12-01
- How Plasma 6.8 picks it: kscreenlocker_greet loads `lockscreen/LockScreen.qml` from a **Plasma/Shell** package (not look-and-feel; `kscreenlockerrc [Greeter] Theme` is gone). Which one: `plasmashellrc [Shell] ShellPackage`, else org.kde.plasma.desktop. plasmashell itself ignores that key, so selecting our package changes nothing else on the desktop. Package needs `X-Plasma-APIVersion` ≥ 2; KPackage rejects files that resolve outside the package dir (no symlinks into the repo), so it is a real copy.
- Source `lockscreen/` (LockScreen.qml root keeps the greeter's interface: viewVisible, notification, clearPassword, notificationRepeated; LockScreenUi.qml; LockBackground.qml; MediaCard/MediaButton/Pill/Glyph; stock PasswordSync + qmldir, LockOsd, config.xml/qml; `flow.frag.qsb` symlink → wallpaper shader, copied as a file on install). Installed to `~/.local/share/plasma/shells/org.obelisk.lock` by `tools/obelisk-lock install` (also `~/.local/bin/obelisk-lock`). **Re-run `obelisk-lock install` after editing `lockscreen/` or recompiling flow.frag.**
- Look: Obelisk wallpaper of DP-2 behind (generated scene = same shader at 1/3 size, ~30 updates/s, motion stops after 3 min idle; picture = sharp at rest, blurred 0.75 when awake; video = its thumbnail; none/software rendering = base colour), light scrim + vignette. Idle: Inter Display Light clock (15 % of height) + date, now-playing card at the bottom (Mpris.MultiplexerModel; prev/play-pause/next). Any key, click or mouse move: clock glides up and shrinks to 0.62, card rises 18 px + fades in (Obelisk enter curve), avatar (face icon or initial), name, password field (accent focus ring, accent arrow once typed), status line (wrong password / caps lock / PAM messages / fingerprint hint), footer pills: keyboard layout (only with >1 layout), Switch user, Sleep (only when available). Wrong password: calm decaying 9 px nudge + red border + message, field cleared after 1.6 s. Hides again after 12 s with an empty field; Esc hides and clears. Cursor hidden while idle.
- Wallpaper/accent hand-over: `services/LockState.qml` (instantiated from shell.qml) writes `~/.config/obelisk/lock-state.qml` (kind, image url, preset colours/mode, motion, accent) 1.5 s after a change; the lock screen Loader reads it, defaults if missing.
- Ignores `kscreenlockerrc [Greeter][LnF][General] showMediaControls=false` on purpose (music card is part of the design).
- Backups: `../backups/{plasmashellrc,kscreenlockerrc}.before-obelisk-lock` (kscreenlockerrc not changed).
- **Undo: `obelisk-lock off`** (removes the ShellPackage key → Plasma's own lock screen; package stays on disk). `obelisk-lock status` shows the pick.
- Safe preview: `obelisk-lock preview <out> [shell-id|-] [seconds]` runs the greeter in `--testing` inside a hidden nested `kwin_wayland --virtual` (own D-Bus, 3440x1440) and screenshots it; nothing appears on the real screens or takes the keyboard. `obelisk-lock dev [awake]` makes a test copy `org.obelisk.lockdev` (awake = card already up). `PREVIEW_PRE="cmd"` starts e.g. a fake MPRIS player inside the nested session first.
- Verified (nested previews): idle + awake on Contours · Mono, picture wallpaper idle/awake, wrong-password look (forced message), music card with a fake player, loads by default (no --shell) after install, no QML errors; password box holds keyboard focus while idle (probe: activeFocus true, so the first key wakes and is typed).
- Stock Plasma lock screen was broken by today's plasma 6.8.3 update: `/etc/pacman.d/hooks/95-login-premium.hook` → `/usr/share/plasma-login-premium/refresh.sh` re-patched the shell lockscreen from stale August `.premium-orig` copies (`VirtualKeyboardLoader is not a type` → plain built-in fallback). FIXED 2026-12-01 by `../fixes/fix-plasma-lockscreen.sh` (user ran with sudo): plasma-desktop's own LockScreenUi.qml + MainBlock.qml restored from the pacman cache (`pacman -Qkk plasma-desktop` clean), and refresh.sh step 3 (lock screen patch) disabled; its login-screen parts are untouched (patch-lockscreen.py can't patch 6.8.3 anyway). Backups `../backups/plasma-lockscreen-before-fix/`, undo `sudo bash ../fixes/undo-fix-plasma-lockscreen.sh`. Verified: `lock-preview <out> org.kde.plasma.desktop` loads without errors. So `obelisk-lock off` now gives the normal Plasma lock screen.
- Untested: a real lock + unlock with the password (never locked the session; a deliberate wrong password was skipped because faillock counts it toward the 3-try lockout); real key presses (no safe way to inject keys into the nested session); Sleep / Switch user buttons; keyboard layout pill (one layout here); DP-1 (screen disabled); the volume OSD while locked; fingerprint (no reader).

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

## Launcher selection snappier (2026-12-02, "not as snappy as I'd like")
- Before: grid highlight plate glided with `Anim` (240 ms, standard curve), icon pop 240 ms, search list used ListView's smoothed highlight (240 ms).
- Now: `Theme.anim.snap` 140 ms / `snapOut` 200 ms with `snapCurve` [0.16, 1, 0.3, 1] (most of the move in the first frames), via `components/SnapAnim.qml`. Grid plate and the search list's own highlight (ListView `highlightFollowsCurrentItem: false`) glide with it; they appear in place (fade + 0.94→1) instead of sliding in from an old spot. Icons pop to 1.07 on select (snap in, gentler out), labels brighten in 90 ms. Same for group tiles and the result row hint.
- Verified: log clean, highlight shown on grid and search results (screenshots). Feel of the motion: user to judge.

## Done — Phase 12 (gaming sleep), 2026-12-02
- Already in place before this phase: bar + dock hide, wallpaper motion pauses, stats (incl. nvidia-smi) and music progress stop, overlays can't open, OSDs skipped, slideshow and update checks wait, notifications held and summed up in one pop-up afterwards.
- Added: borderless "windowed full screen" games count (active window exactly its screen's geometry and not maximized — maximized windows grow to full screen once the bar hides, so they must never count); wallpaper cover re-check (every 2 s), headset battery poll and the bar clock stop while sleeping; urgent (critical) notifications still pop up during games, like Do not disturb; Settings pages unload while Settings is closed (the Look page's speed demo kept animating in the background, ~45 wakeups/s all the time).
- Test switch: `qs ipc -c obelisk call shell gamemode on|off|auto` (`GameMode.force`; `detected` shows the real detection).
- Measured (20 s each, desktop idle, wallpaper partly covered): normal 3.95 % of one core / 782 wakeups/s → game mode 0.05 % / 6 wakeups/s (before this phase game mode was 0.25 % / 52 wakeups/s). Memory unchanged (~490 MB).
- Untested: a real game (borderless detection especially), a critical notification during a game.

## Shutdown sequence (2026-12-02, "screen just freezes; apps can block it")
- Found in the journal (shutdown 2026-12-02 00:25): `org.kde.Shutdown.logoutAndShutdown` stopped plasma-workspace-wayland.target 50 ms after the call. Apps were stopped by systemd without a chance to ask "Save changes?", and the screen kept the last desktop frame until power-off (the "freeze").
- New `services/Session.qml` + `session/SessionOverlay.qml`. Power menu (log out / restart / shut down / BIOS, after its 5 s countdown), launcher entries and the updater's "Restart now" all go through `Session.start(action)`:
  1. Every window gets a polite close request (TasksModel `requestClose`), grouped per app (pid).
  2. KWin script `obelisk-shortcuts` now reports modal transient dialogs (`workspace.windowAdded`, `transient && modal`) as `Command("dialog", pid)` → `Session.dialogFrom(pid)`: that app is "Needs your answer". Needed because TasksModel hides such dialogs.
  3. After 2.5 s (or at once when an app asks) the screen lists what's left: card per app with Show (screen steps aside to a pill at the top: "… is waiting for X. Answer it, then: Continue / Cancel"; comes back by itself when that app closes), Ask again, Close anyway (TERM, KILL after 3 s); "Close all and shut down"; Cancel / Esc. Apps not closing after 6 s: "Isn't closing. It may be busy or stuck."
  4. Blockers: logind `block` inhibitors on shutdown (`systemd-inhibit --list --json=short`, ours excluded) and Obelisk's own running update ("continues by itself when the update is done"; no "anyway" button for it).
  5. All clear → goodbye ("See you soon" / "Back in a moment" / "Bye for now"), ring closes to a full circle, veil to fully dark, 1.4 s later `org.kde.Shutdown.*` (BIOS: `systemctl reboot --firmware-setup`). The last frame left on screen is the dark goodbye.
  6. Still alive 25 s after that: "… didn't finish" with Try again / "Shut down anyway" (`systemctl poweroff|reboot`, logout: `loginctl terminate-user`) / Cancel.
- Look: veil #0b0b0e 0.95 fading in 700 ms, soft accent radial halo breathing, 128 px ring with a turning accent arc (fast while closing, slow + dim while waiting), Inter Display Light title, app icons in a row that shrink away (0.5, fade, sink) one by one as apps close; other screens just go dark.
- IPC: `qs ipc -c obelisk call session preview <shutdown|restart|logout|firmware> <closing|waiting|aside|blocked|ending|stuck>` (fake apps, nothing happens), `session test <action> <pid,pid>` (really closes only those processes' windows, stops before ending the session), `session forceAll`, `session cancel`, `session state`. `session start <action>` is REAL.
- Verified: every stage screenshotted (dry); real test with throwaway kwrite (unsaved text) + kdialog: kdialog closed by itself, kwrite's "Save changes?" detected as "Needs your answer", Close all → killed, sequence reached "would shutdown now (test)". KWin script reloaded (`unloadScript` + reconfigure), shortcuts script still loaded.
- Untested: a real shutdown/restart/log out end to end, "Show" with a real dialog, logind blockers from other programs, the 25 s "didn't finish" case for real, how long KWin keeps the final dark frame on screen.

## Hand-test pass (2026-12-02, user: "all fine", tested earlier)
- Log evidence: real lock screen 2026-12-01 23:59 (non-testing greeter, session went on afterwards → unlock worked); launcher used 09:08; real full-screen window 09:08:50–09:09:28 and from 09:09:34 → game mode on, wallpaper paused, then woke again.
- Not yet seen for real: a restart/shutdown/log out through the new sequence (no reboot since it was built; last shutdown 00:25 was the old way).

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

## Clipboard: screenshots missing from history (2026-12-02)
- Cause: Spectacle copies and quits at once; `clip-store` asked `wl-paste --list-types`/`--type` afterwards and found the clipboard empty ("Nothing is copied"). With Klipper gone nothing held the data either, so the screenshot couldn't even be pasted.
- Fix: second watcher `wl-paste --type image/png --watch clip-store png` gets the PNG bytes on stdin straight from the copy (skips copies that also offer text: the text watcher has those). The main watcher leaves PNGs to it. On `CLIPBOARD_STATE=nil` (copying app quit) the main watcher waits 0.6 s and, if still empty, puts the newest cliphist entry back with `wl-copy` (Klipper's old behaviour).
- Verified: `spectacle -b -n -a -c` → entry in cliphist and clipboard still offers image/png after Spectacle exits; text copies still stored. Test entries deleted from cliphist.

## Startup sequence (2026-12-02)
- Today: autologin (plasmalogin `--autologin`) → Plymouth theme "minimal" (pulsing dot) → no KDE splash at all (`plasma-ksplash.service` never ran this boot) → the desktop built itself piece by piece.
- Welcome (`services/Welcome.qml`, `session/WelcomeOverlay.qml`): once per login (marker `$XDG_RUNTIME_DIR/obelisk-welcomed`, so `obelisk reload` doesn't replay it; setting `welcome`, Settings → Look → Starting up, with "Play it now"). Opaque #0b0b0e cover on every screen (Overlay layer), accent halo, 128 px ring that draws itself over 2.6 s with the obelisk mark rising in, "Good morning/afternoon/evening, <name>" + time · date. Reveal when ≥ 2.6 s passed and no new window for 1.2 s (autostarted apps settled), at most 7 s; any key/click skips. Reveal: a round hole opens from the ring (OddEvenFill Shape, 1.15 s, [0.65,0,0.2,1]) with the ring riding its edge outwards and fading. Bar islands (`Welcome.done` gates `bar.entered`) and the dock (`wantShown`) glide in after it.
- IPC: `qs ipc -c obelisk call welcome play|skip|state`.
- Boot screen: Plymouth theme `boot/plymouth/obelisk` (script module; same background, halo, ring track, turning accent arc, mark at 42 % height as the welcome; fades/rises in; plain message + password prompt). Images drawn with ImageMagick from the accent at build time (#9aa0ad). Install: `sudo tools/obelisk-boot install` (copies to /usr/share/plymouth/themes/obelisk, `plymouth-set-default-theme -R obelisk` → mkinitcpio rebuild); undo `sudo tools/obelisk-boot off` (back to the remembered theme, "minimal").
- Verified: welcome hold / reveal / after screenshotted, bar + dock come back after. Boot screen: only a static composite preview (no safe way to run plymouthd inside the Wayland session).
- Untested: a real login (first start of a session), the Plymouth theme on a real boot, multiple monitors at boot (Plymouth draws on the first).

## Whole-desktop recolour (2026-12-02, plan: "accent recolours everything")
- `tools/recolour apply <#hex> | restore | show`, run by `services/AppColours.qml` 2.5 s after the accent settles (setting `appsFollowAccent`, Settings → Look → "Apps use the colour too"; off = restore). Last applied palette in `~/.config/obelisk/app-colours.json` (skips if unchanged; `--force` to redo).
- Shades from the shell accent (HLS, same hue): deep L 0.40 (app highlights with white text), soft L 0.22 sat ≤ 0.45 (terminal selection), bright L 0.72 (GTK accent text/links).
- KDE: `plasma-apply-colorscheme --accent-color <deep>` (live; GraphiteDark's Selection colours recomputed) + kdeglobals [General] AccentColor/LastUsedCustomAccentColor. GTK 3/4: `accent_color` (bright), `accent_bg_color` (deep), `accent_fg_color` #fff lines in ~/.config/gtk-{3,4}.0/gtk.css (GTK apps on next start). Alacritty: cursor, selection background, focused search match, hint start → accent/soft (live reload); the 16 ANSI colours untouched. Browsers, Discord, Electron apps not touched.
- Backups: `../backups/{kdeglobals,gtk-3.0_gtk.css,gtk-4.0_gtk.css,alacritty_alacritty.toml}.before-recolour`. `recolour restore` puts GTK/Alacritty files back and the KDE accent to 92,92,92 (kdeglobals itself is not overwritten: it holds much more than colours).
- Verified: with #9aa0ad → deep #5b6271 (KDE selection 73,78,89); IPC accent #a0bf84 → kdeglobals 100,134,70, GTK + Alacritty green within ~3 s; back to wallpaper accent → restored values. Untested: seeing it in a running KDE app (screenshot caught the wrong window), GTK 4 apps.

## Obelisk Files (2026-12-02)
Own file manager + file picker replacing Nautilus and the KDE open/save dialog. App: `files/app/` (PyQt6 + QML, Gio backend), launcher `tools/obelisk-files`. Integration: `files/portal/obelisk-files-service` (owns `org.freedesktop.impl.portal.desktop.obelisk` FileChooser + `org.freedesktop.FileManager1`), `files/data/`, `files/install.sh` (`--uninstall` restores; mimeapps backup in `backups/mimeapps.list.before-obelisk-files`).
- xdg-desktop-portal 1.22 reads both `.portal` files and `*-portals.conf` only from `XDG_DESKTOP_PORTAL_DIR` when set, so `~/.local/share/obelisk-files/portals/` holds symlinks to the system portals + `obelisk.portal` + `kde-portals.conf`; drop-in `~/.config/systemd/user/xdg-desktop-portal.service.d/obelisk-files.conf`.
- `~/.config/environment.d/obelisk-files.conf` (PLASMA_INTEGRATION_USE_PORTAL, GTK_USE_PORTAL, GDK_DEBUG=portals) only applies after re-login. Electron apps use the portal already.
- Nautilus hidden via NoDisplay override, still installed. User dbus service dir beats /usr/share for FileManager1 (needed `dbus-broker` reload once).
- Cold start ~370 ms, 10k-file folder listed in ~125 ms (headless). Untested on the real session: drag and drop across apps, real trash on home, eject, "Set as default". Test hooks: `OBELISK_FILES_TEST_ACTIONS`, `OBELISK_FILES_CONFIG`, `OBELISK_CONFIG_DIR`.
- Custom title bar (2026-12-02): Darkly window exception (`darklyrc [Windeco Exception N]`, pattern `obelisk-files`, HideTitleBar) keeps KWin shadow + resize edges; the app draws its own min/max/close (`qml/WindowButtons.qml`, picker: close only) and drag/double-click-maximize (`qml/MoveArea.qml`) in the header and sidebar title. Window is transparent with a 10 px rounded base (0 when maximized). Pattern must not be anchored: Darkly matches "resourceName resourceClass". install.sh adds/disables the exception; backup `backups/darklyrc.before-obelisk-files-titlebar`.
- Meta+E (2026-12-02): moved from `[services][org.gnome.Nautilus.desktop]` to `[services][obelisk-files.desktop] _launch` via kglobalaccel DBus (doRegister + setForeignShortcutKeys); desktop file carries `X-KDE-Shortcuts=Meta+E`. Verified with `invokeShortcut _launch`. Remove Nautilus with plain `pacman -R nautilus`: `-Rs` would also take gvfs (USB/drive detection, Gio) and graphviz.
- Crash fix (2026-12-02): a file with an out-of-range mtime made `fmt_time` raise inside `data()`; PyQt6 aborts on exceptions in virtual overrides, so the window died (core dump). Dates are now guarded and `sys.excepthook` logs instead of aborting.

## Obelisk look for KDE apps and the terminal (2026-12-02)
- KDE colour scheme `~/.local/share/color-schemes/Obelisk.colors` (Window/Header #161619, View #0e0e10, Button #1c1c20, WM bars #161619, text #e7e7ea, negative #d0605e). Fonts Inter 10 / JetBrains Mono 10 in kdeglobals, GTK settings.ini, gtkrc-2.0 and gsettings. Running apps need a restart for the font.
- Terminal: alacritty Obelisk greys + JetBrainsMono Nerd Font 11.5, opacity 1.0, font offset y 0; starship palette `obelisk`; fish/fzf/less/eza colours; fastfetch logo `~/.config/fastfetch/obelisk.txt` (kurenai.txt kept). Backups `backups/*.before-obelisk-theme`, `kdeglobals.before-obelisk-scheme`; `alacritty_alacritty.toml.before-recolour` was refreshed to the Obelisk version so `recolour restore` no longer brings back kurenai red.
- `tools/recolour` now also sets the accent in starship (`accent =`), fastfetch (`"3"`, keys), fish keyword/operator/host, fzf, less, eza `di`; `restore` puts #9aa0ad back. apply→apply(default) round-trip verified byte-identical.
- KDE windows solid (2026-12-02): kwinrulesrc rule 7cc316f3 ("systemsettings blur", 85/75 %) set to 100/100 and renamed "systemsettings solid". Backup `backups/kwinrulesrc.before-solid-settings`. Alacritty opacity 1.0 too.
- Terminal obelisk (2026-12-02): drawn by `tools/art/obelisk-logo.py` -> `~/.config/fastfetch/obelisk.txt`. Cap = Nerd powerline triangles drawn inverted (fg = terminal bg on a coloured bg) so glyph-edge gaps show stone, not black; shaft taper = left-eighth blocks (left edge via the same inverse trick); every row starts/ends with `$1` (`;49`) so backgrounds never leak. Needs Alacritty `font.offset.y = 0` (with 2 the font triangles were 1-2 px short and left slivers). Colours $1-$8 in fastfetch config; recolour updates `"3"` and `"6"` (cap) with the accent. Renders checked at 4x zoom.

## README media and public polish (2026-12-02)
- `tools/showcase/`: `showcase.py record <scene>` runs the real shell in a hidden `kwin_wayland --virtual` (1600x900 @1.6 → 2560x1440) on its own D-Bus and its own PipeWire + WirePlumber (null "Speakers"/"Microphone", no hardware), with a throw-away demo home (`demo_home.py`: invented files, generated cover/pictures, curated app list via a mirrored /usr/share, neutral `you@obelisk` fastfetch). Driven by `qs ipc --pid` only; a PATH guard blocks poweroff/reboot/logout verbs. Screen comes from KWin's zkde_screencast (`kwin-screencast.c`) into GStreamer (pipewiresrc → videorate 60 → nvh264enc, no videoconvert: it dropped to ~15 fps at 1440p). Clip clock starts at the first PipeWire buffer (pad probe); file-size sync was seconds off on still screens. `export.py` adds key hints (aligned to motion start), camera crops, trims, and writes 1280x720 60 fps WebP + MP4. Panels are opened once before filming (first-open stutter).
- `tools/showcase/banner/`: Banner.qml (exactly periodic in `t`, 10 s loop) rendered frame by frame at 2x in a nested KWin (QT_SCALE_FACTOR=2, 8x MSAA; CurveRenderer drops shapes at 2x, GeometryRenderer used) → `docs/media/banner.webp` 1600x480.
- Shell changes for other machines: `Config.mainScreen` (setting `mainScreen`, env `OBELISK_MAIN_SCREEN`, else the largest screen) replaces 17 hard-coded "DP-2"; wallpaper fallback is `flow:contour-mono` instead of a file only on this PC; `OBELISK_DEMO_STATS=1` gives calm stats for recordings. `files/install.sh` also binds Meta+E.
