# Control center and pop-ups: status

[Index](../../STATUS.md)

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

## Pop-up motion rework (2026-12-01, "pop-up animations feel bad")
- Was: every pop-up was its own full-screen layer window, mapped on open and unmapped on close (first frames of the motion lost to surface creation), whole card incl. a blur shadow re-rendered as one layer (hover changes redid the blur), scale from the card top, close + reopen when switching.
- Now: `popouts/PopoutHost.qml`, one always-mapped window per screen (input mask empty when closed, everything below the bar when open). Pages (`Popout.qml` is now a plain Item page: name, cardWidth, content) live inside one card.
  - Open: card grows from the point under the clicked island (Scale origin = anchor centre), drops 10 px, fades; page content fades in 70 ms later. Close: content first, then card, faster.
  - Switching pop-ups while one is open: card morphs size/place, old content out, new in. Content growing (device list) animates the height.
  - Shadow is its own layered rectangle; the card is layered only while moving (text glides, crisp when settled).

## Control center redesign (2026-12-02)
`popouts/ControlPopout.qml`: wide Network/DND pills + compact toggle row (DND moves there when Bluetooth exists), sound card with `components/FatSlider.qml` (glyph = mute, device name = picker) and app volumes, media card tinted by blurred cover with seek times, notifications as one card per app (`popouts/NotifGroup.qml`; list height follows screen height), silenced/hidden chips folded into an "N quieted" footer pill. Old file: `../backups/ControlPopout.qml.before-redesign`. Verified in the hidden showcase KWin (copy of the repo, own scene); clicks/hover untested by hand.
- Laptop leftovers removed (2026-12-02): Wi-Fi and Bluetooth tiles, their code in `services/Sys.qml`, the Bluetooth settings entry and search words. Desktop PC without either. Kept: Sleep, headset battery (wireless headset).
- Never `obelisk reload` from a Claude session: the app can sit in the service's cgroup and gets closed.
