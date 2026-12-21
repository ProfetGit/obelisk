#!/bin/sh
# Undo the Obelisk KDE theme (2026-12-04): Darkly widgets + Darkly title bars again.
# Nothing is deleted: the Obelisk files are moved to ~/Projects/Ricing/backups/obelisk-kde-off/.
set -e
B="$HOME/Projects/Ricing/backups"
OFF="$B/obelisk-kde-off"; mkdir -p "$OFF"
kwriteconfig6 --notify --file kdeglobals --group KDE --key widgetStyle Darkly
cp "$B/kwinrc.before-obelisk-kvantum" "$HOME/.config/kwinrc"
cp "$B/kwinrulesrc.before-obelisk-kvantum" "$HOME/.config/kwinrulesrc"
cp "$B/klassyrc.before-obelisk-kvantum" "$HOME/.config/klassy/klassyrc"
cp "$B/kvantum.kvconfig.before-obelisk-kvantum" "$HOME/.config/Kvantum/kvantum.kvconfig"
[ -f "$HOME/.config/environment.d/90-obelisk-qml.conf" ] && mv "$HOME/.config/environment.d/90-obelisk-qml.conf" "$OFF/"
[ -f "$HOME/.local/bin/systemsettings" ] && mv "$HOME/.local/bin/systemsettings" "$OFF/systemsettings-wrapper"
systemctl --user unset-environment QML_IMPORT_PATH
qdbus6 org.kde.KWin /KWin reconfigure
echo "Back to Darkly. Restart open apps to see it everywhere; single-colour Settings icons stay"
echo "(undo those with: python3 $HOME/Projects/Ricing/obelisk/kde/icons/make-settings-icons.py --undo)."
