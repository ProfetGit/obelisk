# Downloads: status

[Index](../../STATUS.md)

## Obelisk IDM (2026-12-08)
- `tools/obelisk-idm/daemon.py` (`obelisk-idm.service`, systemd --user, Python standard library only): downloads to `~/Downloads` in up to 8 parts (Boost: 16), JSON lines over `$XDG_RUNTIME_DIR/obelisk-idm.sock`, state in `~/.local/state/obelisk-idm/state.json`, resumes unfinished downloads after a crash or reboot, notification and sound at the end. `ctl.py` is the command line (add, pause, resume, cancel, retry, remove, boost, list, watch).
- `extension/` cancels every http(s) download in Zen and passes address, referrer and that site's cookies to the daemon through `native_host.py`. `blob:` and `data:` downloads stay with the browser.
- Shell: `services/Downloads.qml` mirrors `ctl.py watch`; `bar/DownloadIsland.qml` shows progress, `popouts/DownloadsPopout.qml` the list. The popout updates rows in place through a ListModel; rebuilding them on every tick made it flicker.
- `install.sh` (2026-12-21): writes the native messaging manifest and the service with this checkout's path and prints the remaining steps for each Zen profile. Tested with a throw-away home; starts nothing itself.
- Limits: only Zen has been set up; the unsigned extension needs `xpinstall.signatures.required = false`; if the daemon isn't running the browser's own download has already been cancelled.

## UX polish pass (2026-12-28)
- The card opened by hover no longer takes the keyboard; a click on the island pins it (`Ui.downloadsPinned`).
