# Clipboard: status

[Index](../../STATUS.md)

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

## Clipboard fix: pictures turning into garbled text (2026-12-01)
- Cause: copies offered only as image/webp (Discord/Electron, some browsers) were picked up by `wl-paste --type image` and handed to cliphist, which only recognises PNG/JPEG/GIF/BMP and files anything else as text ("RIFF…WEBPVP8X" cards). Paste-back also ran `wl-copy` without a type, leaving apps to guess.
- Now one watcher, `wl-paste --watch tools/clip-store`: per copy it reads the offered types; text/plain (or UTF8_STRING…) → stored as text; else any image/* → PNG as is, JPEG/GIF/BMP as is, anything else converted to PNG with magick (first frame); skips CLIPBOARD_STATE sensitive/clear and x-kde-passwordManagerHint. Text wins when both are offered.
- `tools/clip copy` sends `wl-copy --type <detected image mime | text/plain;charset=utf-8>`. `clip list` also shows any leftover picture-bytes-stored-as-text as a picture (magic-byte check, converted to PNG for the preview).
- Repaired the 5 broken WebP entries in place (converted to PNG, stored, originals deleted; they now sit at the top).
- Verified: WebP copy → PNG entry, PNG → PNG, text → text, picture pasted back 3 times in a row stays image/png. Test entries removed, clipboard cleared (it was empty before).

## Clipboard: screenshots missing from history (2026-12-02)
- Cause: Spectacle copies and quits at once; `clip-store` asked `wl-paste --list-types`/`--type` afterwards and found the clipboard empty ("Nothing is copied"). With Klipper gone nothing held the data either, so the screenshot couldn't even be pasted.
- Fix: second watcher `wl-paste --type image/png --watch clip-store png` gets the PNG bytes on stdin straight from the copy (skips copies that also offer text: the text watcher has those). The main watcher leaves PNGs to it. On `CLIPBOARD_STATE=nil` (copying app quit) the main watcher waits 0.6 s and, if still empty, puts the newest cliphist entry back with `wl-copy` (Klipper's old behaviour).
- Verified: `spectacle -b -n -a -c` → entry in cliphist and clipboard still offers image/png after Spectacle exits; text copies still stored. Test entries deleted from cliphist.

## UX polish pass (2026-12-28)
- `tools/clip`: deleting the newest entry or "Clear all" also empties the clipboard, and `~/.cache/obelisk/clip-forgot` keeps the watcher from restoring it. Skipped when a password manager's copy is on it or the newest entry is pinned.
- `tools/clip-store`: reads give up after 10 s (text) / 20 s (pictures); before, an app that never answered left a stuck helper behind. The picture limit is untimed.
- The list keeps its place and selection when you delete or pin (ScriptModel, `objectProp: "uid"`).
