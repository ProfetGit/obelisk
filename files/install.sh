#!/usr/bin/env bash
set -eu

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
OBELISK=$(cd "$HERE/.." && pwd)
APP=$OBELISK/tools/obelisk-files
SERVICE=$HERE/portal/obelisk-files-service
DATA=$HERE/data

BIN=$HOME/.local/bin
APPS=$HOME/.local/share/applications
DBUS=$HOME/.local/share/dbus-1/services
PORTALS=$HOME/.local/share/obelisk-files/portals
DROPIN_DIR=$HOME/.config/systemd/user/xdg-desktop-portal.service.d
DROPIN=$DROPIN_DIR/obelisk-files.conf
PCONF=$PORTALS/kde-portals.conf
OLD_PCONF_DIR=$HOME/.config/xdg-desktop-portal
OLD_PCONF=$OLD_PCONF_DIR/kde-portals.conf
ENVD=$HOME/.config/environment.d/obelisk-files.conf
MIMEAPPS=$HOME/.config/mimeapps.list
BACKUPS=$HOME/Projects/Ricing/backups
MARK="# managed by obelisk-files install.sh"
NAUTILUS=org.gnome.Nautilus.desktop

backup() {
    local src=$1 dst=$2
    mkdir -p "$BACKUPS"
    if [ -e "$src" ] && [ ! -e "$dst" ]; then cp -p "$src" "$dst"; fi
}

link_to() {
    local target=$1 link=$2
    mkdir -p "$(dirname "$link")"
    ln -sfn "$target" "$link"
}

unlink_ours() {
    local target=$1 link=$2
    if [ -L "$link" ] && [ "$(readlink "$link")" = "$target" ]; then rm -f "$link"; fi
}

is_ours() { [ -f "$1" ] && grep -qF "$MARK" "$1"; }

mime_edit() {
    python3 - "$MIMEAPPS" "$1" "${2:-}" <<'PY'
import sys, re
path, mode, backup = sys.argv[1], sys.argv[2], sys.argv[3]
KEY = "inode/directory"
OURS = "obelisk-files.desktop"

def sections(lines):
    cur, out = None, {}
    for i, l in enumerate(lines):
        m = re.match(r"\[(.+)\]\s*$", l)
        if m:
            cur = m.group(1)
        elif cur and l.startswith(KEY + "="):
            out.setdefault(cur, []).append(i)
    return out

lines = open(path).read().split("\n")
idx = sections(lines)
if mode == "install":
    for sec in ("Added Associations", "Default Applications"):
        if sec in idx:
            for i in idx[sec]:
                lines[i] = f"{KEY}={OURS}"
        else:
            for j, l in enumerate(lines):
                if l.strip() == f"[{sec}]":
                    lines.insert(j + 1, f"{KEY}={OURS}")
                    break
            else:
                if lines and lines[-1] != "":
                    lines.append("")
                lines += [f"[{sec}]", f"{KEY}={OURS}", ""]
            idx = sections(lines)
else:
    orig = {}
    try:
        olines = open(backup).read().split("\n")
        for sec, ii in sections(olines).items():
            orig[sec] = olines[ii[0]]
    except OSError:
        pass
    drop = []
    for sec, ii in idx.items():
        for i in ii:
            if lines[i] == f"{KEY}={OURS}":
                if sec in orig:
                    lines[i] = orig[sec]
                else:
                    drop.append(i)
    for i in sorted(drop, reverse=True):
        del lines[i]
open(path, "w").write("\n".join(lines))
PY
}

reload_portal() {
    systemctl --user daemon-reload
    systemctl --user reload dbus-broker.service 2>/dev/null || busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
    systemctl --user restart xdg-desktop-portal.service
}

shortcut() {
    python3 - "$1" <<'PY' >/dev/null 2>&1 || echo "note: could not set Meta+E (kglobalaccel not reachable)"
import sys, dbus
g = dbus.Interface(dbus.SessionBus().get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
keys = lambda *c: dbus.Array([dbus.Struct((dbus.Array([dbus.Int32(x), 0, 0, 0], signature="i"),)) for x in c], signature="(ai)")
ours = ["obelisk-files.desktop", "_launch", "Files", "Launch Files"]
if sys.argv[1] == "install":
    for comp in ("org.gnome.Nautilus.desktop", "org.kde.dolphin.desktop"):
        try:
            g.setForeignShortcutKeys([comp, "_launch", "", ""], keys())
        except dbus.DBusException:
            pass
    g.doRegister(ours)
    g.setForeignShortcutKeys(ours, keys(0x10000000 + 0x45))
else:
    g.setForeignShortcutKeys(ours, keys())
PY
}

titlebar_group() {
    local i=0
    while [ "$(kreadconfig6 --file darklyrc --group "Windeco Exception $i" --key ExceptionPattern)" != "" ]; do
        [ "$(kreadconfig6 --file darklyrc --group "Windeco Exception $i" --key ExceptionPattern)" = "obelisk-files" ] && { echo "$i"; return; }
        i=$((i + 1))
    done
    echo "new:$i"
}

titlebar() {
    local g; g=$(titlebar_group)
    if [ "$1" = install ]; then
        g=${g#new:}
        for kv in Enabled=true ExceptionType=0 ExceptionPattern=obelisk-files HideTitleBar=true Mask=0 BorderSize=0; do
            kwriteconfig6 --file darklyrc --group "Windeco Exception $g" --key "${kv%%=*}" "${kv#*=}"
        done
    elif [ "${g#new:}" = "$g" ]; then
        kwriteconfig6 --file darklyrc --group "Windeco Exception $g" --key HideTitleBar --delete
        kwriteconfig6 --file darklyrc --group "Windeco Exception $g" --key Enabled false
    fi
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
}

install() {
    [ -x "$APP" ] || echo "note: $APP not present or not executable yet"
    chmod +x "$SERVICE"

    link_to "$APP" "$BIN/obelisk-files"
    link_to "$SERVICE" "$BIN/obelisk-files-service"

    mkdir -p "$APPS" "$DBUS"
    cp "$DATA/obelisk-files.desktop" "$APPS/obelisk-files.desktop"
    for n in org.freedesktop.impl.portal.desktop.obelisk org.freedesktop.FileManager1; do
        sed "s|@SERVICE@|$BIN/obelisk-files-service|" "$DATA/$n.service" > "$DBUS/$n.service"
    done

    backup "$MIMEAPPS" "$BACKUPS/mimeapps.list.before-obelisk-files"
    mime_edit install

    if [ -f "/usr/share/applications/$NAUTILUS" ] && { [ ! -e "$APPS/$NAUTILUS" ] || is_ours "$APPS/$NAUTILUS"; }; then
        { echo "$MARK"; sed '/^\[Desktop Entry\]/a NoDisplay=true' "/usr/share/applications/$NAUTILUS"; } > "$APPS/$NAUTILUS"
    elif [ -e "$APPS/$NAUTILUS" ]; then
        echo "note: existing $APPS/$NAUTILUS is not ours, left alone"
    fi

    mkdir -p "$PORTALS"
    find "$PORTALS" -maxdepth 1 -type l -delete
    for f in /usr/share/xdg-desktop-portal/portals/*.portal; do
        ln -sfn "$f" "$PORTALS/$(basename "$f")"
    done
    ln -sfn "$DATA/obelisk.portal" "$PORTALS/obelisk.portal"

    mkdir -p "$DROPIN_DIR"
    printf '%s\n[Service]\nEnvironment=XDG_DESKTOP_PORTAL_DIR=%s\n' "$MARK" "$PORTALS" > "$DROPIN"

    if is_ours "$OLD_PCONF"; then rm -f "$OLD_PCONF"; rmdir "$OLD_PCONF_DIR" 2>/dev/null || true; fi
    { echo "$MARK"; cat /usr/share/xdg-desktop-portal/kde-portals.conf; echo "org.freedesktop.impl.portal.FileChooser=obelisk"; } > "$PCONF"

    mkdir -p "$(dirname "$ENVD")"
    printf '%s\nPLASMA_INTEGRATION_USE_PORTAL=1\nGTK_USE_PORTAL=1\nGDK_DEBUG=portals\n' "$MARK" > "$ENVD"

    command -v update-desktop-database >/dev/null && update-desktop-database "$APPS" 2>/dev/null || true
    command -v kbuildsycoca6 >/dev/null && kbuildsycoca6 >/dev/null 2>&1 || true
    reload_portal
    titlebar install
    shortcut install

    echo "inode/directory -> $(xdg-mime query default inode/directory)"
    echo "installed. Environment variables apply from the next login."
}

uninstall() {
    unlink_ours "$APP" "$BIN/obelisk-files"
    unlink_ours "$SERVICE" "$BIN/obelisk-files-service"
    rm -f "$APPS/obelisk-files.desktop"
    for n in org.freedesktop.impl.portal.desktop.obelisk org.freedesktop.FileManager1; do
        if [ -f "$DBUS/$n.service" ] && grep -qF "$BIN/obelisk-files-service" "$DBUS/$n.service"; then rm -f "$DBUS/$n.service"; fi
    done

    mime_edit uninstall "$BACKUPS/mimeapps.list.before-obelisk-files"

    if is_ours "$APPS/$NAUTILUS"; then rm -f "$APPS/$NAUTILUS"; fi

    if is_ours "$OLD_PCONF"; then rm -f "$OLD_PCONF"; rmdir "$OLD_PCONF_DIR" 2>/dev/null || true; fi
    if is_ours "$PCONF"; then rm -f "$PCONF"; fi
    if [ -d "$PORTALS" ]; then
        find "$PORTALS" -maxdepth 1 -type l -delete
        rmdir "$PORTALS" "$(dirname "$PORTALS")" 2>/dev/null || true
    fi

    if is_ours "$DROPIN"; then rm -f "$DROPIN"; rmdir "$DROPIN_DIR" 2>/dev/null || true; fi

    if is_ours "$ENVD"; then rm -f "$ENVD"; fi

    command -v update-desktop-database >/dev/null && update-desktop-database "$APPS" 2>/dev/null || true
    command -v kbuildsycoca6 >/dev/null && kbuildsycoca6 >/dev/null 2>&1 || true
    reload_portal
    titlebar uninstall
    shortcut uninstall

    echo "inode/directory -> $(xdg-mime query default inode/directory)"
    echo "uninstalled. Backups kept in $BACKUPS."
}

case "${1:-}" in
    --uninstall) uninstall ;;
    ""|--install) install ;;
    *) echo "usage: $0 [--uninstall]" >&2; exit 2 ;;
esac
