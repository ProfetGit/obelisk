# Notifications and OSD: status

[Index](../../STATUS.md)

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

## Notification repeats fixed (2026-12-02)
Cause: `keepOnReload` re-delivers kept notifications on every hot reload (`n.lastGeneration`) and `services/Notifs.qml` popped, chimed and re-timed them. Now restored quietly; times/unread survive reloads (`PersistentProperties`). Identical resend (app, title, text, image) replaces the old copy, silent within 15 s; transient ones aren't kept; history capped at 100. Reproduced on the old code and verified fixed in hidden KWin by touching a file to reload.

## UX polish pass (2026-12-28)
- Pop-ups are only mapped while there is a card, never take the keyboard except for a quick reply, and give it back after. They sit beside the assistant instead of over its text box.
- Quick reply checked with `notify-send -A "inline-reply=Reply"`: typing, Enter, focus back, also with a second card showing.
