pragma Singleton
import QtQuick
import Quickshell
import qs.services

// What sits on the top bar and where. Saved as settings.barLayout
// ({ left: [ids], center: [ids], right: [ids] }); empty = the standard bar.
Singleton {
    id: root

    readonly property var zones: ["left", "center", "right"]
    readonly property var zoneNames: ({ left: "Left", center: "Middle", right: "Right" })
    readonly property var types: [
        { id: "apps", name: "Apps menu", desc: "The apps button and the name of the window you're using", icon: "apps", home: "left" },
        { id: "shortcuts", name: "My buttons", desc: "Your own buttons: apps and quick actions", icon: "star", home: "left" },
        { id: "music", name: "Music", desc: "Song, cover and controls", icon: "music", home: "center" },
        { id: "stats", name: "Computer stats", desc: "Processor, graphics card and memory", icon: "cpu", home: "right" },
        { id: "tray", name: "Background apps", desc: "Small icons of apps running in the background", icon: "more", home: "right" },
        { id: "downloads", name: "Downloads", desc: "Live download progress, hover for history", icon: "download", home: "right" },
        { id: "clock", name: "Clock and volume", desc: "Time, date, volume and the control center button", icon: "calendar", home: "right" }
    ]
    function type(id) { return types.find(t => t.id === id) ?? null; }

    readonly property var standard: ({ left: ["apps"], center: ["music"], right: ["stats", "tray", "downloads", "clock"] })
    readonly property var layout: {
        const saved = Config.settings.barLayout;
        const custom = saved && saved.left !== undefined;
        const src = custom ? saved : standard;
        const seen = [];
        const out = {};
        for (const z of zones) {
            out[z] = Array.from(src[z] ?? []).filter(id => {
                if (!type(id) || seen.indexOf(id) >= 0) return false;
                // Switches from before the bar could be rearranged.
                if (!custom && ((id === "music" && !Config.settings.islandMusic) || (id === "stats" && !Config.settings.islandStats))) return false;
                seen.push(id);
                return true;
            });
        }
        return out;
    }
    readonly property var placed: {
        const out = [];
        zones.forEach(z => layout[z].forEach((id, i) => out.push({ id: id, zone: z, index: i })));
        return out;
    }
    readonly property var missing: types.filter(t => !placed.some(p => p.id === t.id))
    function has(id) { return placed.some(p => p.id === id); }
    function zoneOf(id) { return placed.find(p => p.id === id)?.zone ?? ""; }

    function copy() { return { left: layout.left.slice(), center: layout.center.slice(), right: layout.right.slice() }; }
    function save(l) { SettingsUi.set("barLayout", l); }
    function place(id, zone, index) {
        const l = copy();
        for (const z of zones) l[z] = l[z].filter(x => x !== id);
        l[zone].splice(index === undefined ? l[zone].length : Math.max(0, Math.min(l[zone].length, index)), 0, id);
        save(l);
    }
    function add(id) {
        const t = type(id);
        if (!t) return;
        place(id, t.home, t.home === "right" && id !== "clock" ? 0 : undefined);
        selected = id;
    }
    function remove(id) {
        const l = copy();
        for (const z of zones) l[z] = l[z].filter(x => x !== id);
        save(l);
    }
    // One step along the bar, hopping into the next zone at either end.
    function step(id, dir) {
        const z = zoneOf(id);
        if (!z) return;
        const i = layout[z].indexOf(id), zi = zones.indexOf(z);
        if (i + dir >= 0 && i + dir < layout[z].length) place(id, z, i + dir);
        else if (zones[zi + dir]) place(id, zones[zi + dir], dir > 0 ? 0 : layout[zones[zi + dir]].length);
    }

    // The piece being edited in Settings.
    property string selected: "clock"
    function customize(id) {
        if (id && has(id)) selected = id;
        SettingsUi.page = 2;
        Ui.show("settings");
    }

    // ---- "My buttons" ----------------------------------------------------
    readonly property var actions: [
        { id: "ai", name: "Assistant", icon: "obelisk" },
        { id: "screenshot", name: "Screenshot", icon: "camera" },
        { id: "clipboard", name: "Clipboard", icon: "clipboard" },
        { id: "wallpaper", name: "Wallpaper", icon: "image" },
        { id: "dnd", name: "Do not disturb", icon: "bell" },
        { id: "night", name: "Night light", icon: "moon" },
        { id: "awake", name: "Keep awake", icon: "coffee" },
        { id: "settings", name: "Settings", icon: "gear" },
        { id: "lock", name: "Lock screen", icon: "lock" },
        { id: "power", name: "Power", icon: "power" }
    ]
    function action(id) { return actions.find(a => a.id === id) ?? null; }
    function actionOn(id) { return (id === "dnd" && Sys.dnd) || (id === "night" && Sys.nightLight) || (id === "awake" && Sys.keepAwake); }
    function run(id) {
        if (id === "screenshot") { Ui.close(); Quickshell.execDetached(["spectacle", "-r"]); }
        else if (id === "ai") Ai.toggle();
        else if (id === "dnd") Sys.toggleDnd();
        else if (id === "night") Sys.toggleNightLight();
        else if (id === "awake") Sys.keepAwake = !Sys.keepAwake;
        else if (id === "lock") { Ui.close(); Quickshell.execDetached(["loginctl", "lock-session"]); }
        else Ui.toggle(id);
    }
    function addButton(key) {
        const l = Array.from(Config.settings.barShortcuts);
        if (l.indexOf(key) < 0) l.push(key);
        SettingsUi.set("barShortcuts", l);
    }
    function removeButton(key) { SettingsUi.set("barShortcuts", Array.from(Config.settings.barShortcuts).filter(k => k !== key)); }
    function moveButton(key, dir) {
        const l = Array.from(Config.settings.barShortcuts);
        const i = l.indexOf(key), j = i + dir;
        if (i < 0 || j < 0 || j >= l.length) return;
        l.splice(i, 1);
        l.splice(j, 0, key);
        SettingsUi.set("barShortcuts", l);
    }

    // ---- background app icons -------------------------------------------
    // Electron apps share generic ids, so those go by their title.
    function trayKey(item) { return String(item.id).startsWith("chrome_status_icon") ? (item.title || item.tooltipTitle || item.id) : item.id; }
    function trayHidden(item) { return Config.settings.barHiddenTray.indexOf(trayKey(item)) >= 0; }
    function setTrayHidden(item, hide) {
        const k = trayKey(item);
        const l = Array.from(Config.settings.barHiddenTray).filter(x => x !== k);
        if (hide) l.push(k);
        SettingsUi.set("barHiddenTray", l);
    }
}
