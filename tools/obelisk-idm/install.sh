#!/usr/bin/env bash
# Installs the download daemon's user service and the browser's native messaging
# host for Obelisk IDM. Starts nothing by itself. Safe to re-run.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST_DST="$HOME/.mozilla/native-messaging-hosts/org.obelisk.idm.json"
UNIT_DST="$HOME/.config/systemd/user/obelisk-idm.service"
EXTENSION_DIR="$DIR/extension"

# Both files carry the full path of this checkout.
fill() { local s; s=$(<"$1"); mkdir -p "$(dirname "$2")"; printf '%s\n' "${s//@DIR@/$DIR}" > "$2"; }

chmod +x "$DIR/native_host.py"
fill "$DIR/extension/native-host-manifest.json" "$MANIFEST_DST"
fill "$DIR/obelisk-idm.service" "$UNIT_DST"
systemctl --user daemon-reload

echo "Installed $MANIFEST_DST"
echo "Installed $UNIT_DST"
echo
echo "Start the daemon, now and at every login:"
echo
echo "  systemctl --user enable --now obelisk-idm.service"
echo
echo "Side-load the extension (unsigned, survives restarts) into a Zen profile:"
echo
found=0
for p in "$HOME"/.zen/*/; do
    [ -f "$p/prefs.js" ] || continue
    found=1
    echo "  mkdir -p \"${p}extensions\" && echo -n \"$EXTENSION_DIR\" > \"${p}extensions/idm@obelisk\""
done
[ "$found" = 1 ] || echo "  (no Zen profile found in ~/.zen)"
echo
echo "Then set xpinstall.signatures.required = false in that profile's about:config"
echo "and fully restart Zen."
