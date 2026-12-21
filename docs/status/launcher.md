# Launcher: status

[Index](../../STATUS.md)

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
| Dock: window thumbnails on hover | added: `dock/DockPreview.qml` |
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

## Launcher selection snappier (2026-12-02, "not as snappy as I'd like")
- Before: grid highlight plate glided with `Anim` (240 ms, standard curve), icon pop 240 ms, search list used ListView's smoothed highlight (240 ms).
- Now: `Theme.anim.snap` 140 ms / `snapOut` 200 ms with `snapCurve` [0.16, 1, 0.3, 1] (most of the move in the first frames), via `components/SnapAnim.qml`. Grid plate and the search list's own highlight (ListView `highlightFollowsCurrentItem: false`) glide with it; they appear in place (fade + 0.94→1) instead of sliding in from an old spot. Icons pop to 1.07 on select (snap in, gentler out), labels brighten in 90 ms. Same for group tiles and the result row hint.
- Verified: log clean, highlight shown on grid and search results (screenshots). Feel of the motion: user to judge.
