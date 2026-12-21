#!/usr/bin/env python3
import os, re, shutil, sys
from pathlib import Path

THEME = Path.home() / ".local/share/icons/Googlebook-Dark"
BACKUP = Path.home() / "Projects/Ricing/backups/Googlebook-Dark.before-settings-icons"
FONT = "/usr/share/fonts/TTF/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
OUT = THEME / "scalable/preferences"
SECTION = "scalable/preferences"
COLOR = "#e7e7ea"

MAP = {
    "applications-all": "apps",
    "emblem-music-symbolic": "music_note",
    "input-keyboard-virtual": "keyboard_alt",
    "krunner": "search",
    "ktip": "lightbulb",
    "lighttable": "view_quilt",
    "network-wired-symbolic": "lan",
    "network-wireless-hotspot": "wifi_tethering",
    "network-wireless-symbolic": "wifi",
    "plasma-search": "search",
    "preferences-desktop": "tune",
    "preferences-desktop-accessibility": "accessibility_new",
    "preferences-desktop-activities": "workspaces",
    "preferences-desktop-animations": "animation",
    "preferences-desktop-baloo": "manage_search",
    "preferences-desktop-color": "palette",
    "preferences-desktop-cursors": "arrow_selector_tool",
    "preferences-desktop-default-applications": "app_registration",
    "preferences-desktop-display": "desktop_windows",
    "preferences-desktop-display-randr": "monitor",
    "preferences-desktop-effects": "auto_fix",
    "preferences-desktop-feedback": "rate_review",
    "preferences-desktop-filetype-association": "description",
    "preferences-desktop-font": "text_fields",
    "preferences-desktop-font-installer": "font_download",
    "preferences-desktop-gaming": "sports_esports",
    "preferences-desktop-icons": "category",
    "preferences-desktop-keyboard": "keyboard",
    "preferences-desktop-keyboard-shortcut": "keyboard_command_key",
    "preferences-desktop-locale": "language",
    "preferences-desktop-mouse": "mouse",
    "preferences-desktop-multimedia": "perm_media",
    "preferences-desktop-notification-bell": "notifications",
    "preferences-desktop-peripherals": "devices_other",
    "preferences-desktop-plasma-theme": "format_paint",
    "preferences-desktop-search": "search",
    "preferences-desktop-sound": "volume_up",
    "preferences-desktop-tablet": "tablet_mac",
    "preferences-desktop-theme-applications": "widgets",
    "preferences-desktop-theme-global": "brush",
    "preferences-desktop-theme-windowdecorations": "select_window",
    "preferences-desktop-thunderbolt": "bolt",
    "preferences-desktop-touchpad": "touchpad_mouse",
    "preferences-desktop-touchscreen": "touch_app",
    "preferences-desktop-user": "person",
    "preferences-desktop-user-password": "password",
    "preferences-desktop-virtual": "grid_view",
    "preferences-desktop-wallpaper": "wallpaper",
    "preferences-online-accounts": "account_circle",
    "preferences-security": "shield",
    "preferences-security-firewall": "local_fire_department",
    "preferences-system": "settings",
    "preferences-system-bluetooth": "bluetooth",
    "preferences-system-disks": "hard_drive",
    "preferences-system-login": "login",
    "preferences-system-network": "public",
    "preferences-system-network-connection": "settings_ethernet",
    "preferences-system-network-proxy": "vpn_lock",
    "preferences-system-power-management": "power_settings_new",
    "preferences-system-session-services": "manage_accounts",
    "preferences-system-splash": "rocket_launch",
    "preferences-system-tabbox": "tab",
    "preferences-system-time": "schedule",
    "preferences-system-users": "group",
    "preferences-system-windows": "web_asset",
    "preferences-system-windows-actions": "ads_click",
    "preferences-web-browser-shortcuts": "travel_explore",
    "redshift-status-on": "nightlight",
    "smartphone": "mobile",
    "system-file-manager": "folder",
    "system-log-out": "logout",
    "system-run": "play_arrow",
    "tools-check-spelling": "spellcheck",
    "user-trash": "delete",
    "xorg": "window",
}

SKIP_APP_ICONS = {
    "preferences-system",
    "preferences-desktop-filetype-association", "preferences-desktop-color",
    "preferences-desktop-font-installer", "system-file-manager", "system-run",
}


def existing_names():
    found = set()
    for p in THEME.rglob("*.svg"):
        if SECTION in str(p.parent):
            continue
        found.add(p.stem)
    return found


def undo():
    if OUT.exists():
        for p in OUT.glob("*.svg"):
            p.unlink()
        OUT.rmdir()
    idx = THEME / "index.theme"
    bak = BACKUP / "index.theme"
    if bak.exists():
        shutil.copy2(bak, idx)
    print("undone")


def patch_index():
    idx = THEME / "index.theme"
    t = idx.read_text()
    if SECTION in t:
        return
    t = re.sub(r"^(Directories=.*)$", r"\1," + SECTION, t, count=1, flags=re.M)
    t = t.rstrip("\n") + f"\n\n[{SECTION}]\nSize=32\nMinSize=8\nMaxSize=512\nType=Scalable\nContext=Categories\n"
    idx.write_text(t)


def main():
    if "--undo" in sys.argv:
        return undo()
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer
    from fontTools.pens.svgPathPen import SVGPathPen
    from fontTools.pens.transformPen import TransformPen

    if not BACKUP.exists():
        shutil.copytree(THEME, BACKUP, symlinks=True)
    font = TTFont(FONT)
    font = instancer.instantiateVariableFont(font, {"FILL": 1, "GRAD": 0, "opsz": 24, "wght": 400})
    gs = font.getGlyphSet()
    upm = font["head"].unitsPerEm
    OUT.mkdir(parents=True, exist_ok=True)
    have = existing_names()
    skipped, nosym, written = [], [], []
    for name, sym in MAP.items():
        if name in SKIP_APP_ICONS:
            skipped.append(name)
            continue
        if sym not in gs:
            nosym.append((name, sym))
            continue
        pen = SVGPathPen(gs)
        gs[sym].draw(TransformPen(pen, (1, 0, 0, -1, 0, 0)))
        d = pen.getCommands()
        svg = (
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 -{upm} {upm} {upm}" width="32" height="32">'
            f'<style id="current-color-scheme" type="text/css">.ColorScheme-Text {{ color:{COLOR}; }}</style>'
            f'<path class="ColorScheme-Text" fill="currentColor" d="{d}"/></svg>\n'
        )
        (OUT / f"{name}.svg").write_text(svg)
        written.append(name)
    patch_index()
    print(f"wrote {len(written)}; skipped (app icons): {skipped}; missing symbols: {nosym}")
    dup = [n for n in written if n in have]
    if dup:
        print("also present elsewhere in theme:", dup)


main()
