pragma Singleton
import QtQuick
import Quickshell

// State shared by the settings window and its pages: the open page (kept while the
// shell runs), search, the row to point at after a search, saving feedback, resets.
Singleton {
    id: root

    property int page: 0
    // Title of the row to point at (from search); cleared after the glow.
    property string flash: ""
    signal reveal(Item row)
    signal saved()

    function set(key, value) {
        Config.settings[key] = value;
        saved();
    }

    // Factory values per page, for "Reset this page".
    readonly property var defaults: ({
        look: { accentFromWallpaper: true, appsFollowAccent: true, animSpeed: 1.0, welcome: true },
        wallpaper: { wallpaperFit: "fill", wallpaperMotion: true, wallpaperFps: 120, wallpaperSlideshow: 0 },
        panels: { dockHideDelay: 400, sleepWhenGaming: true },
        topbar: { barLayout: {}, islandMusic: true, islandStats: true, clock24h: true, clockSeconds: false, clockDate: true, barAppsButton: true, barAiButton: true, barAppsName: true,
                  barStatCpu: true, barStatGpu: true, barStatRam: true, barStatTemps: true, barTime: true, barVolume: true, barAlerts: true, barControls: true,
                  barHiddenTray: [], barShortcuts: ["action:screenshot", "action:clipboard", "action:lock"] },
        notifications: { dnd: false, dndUntil: 0, notifSound: true },
        launcher: { webSearch: "https://www.google.com/search?q=%s", clipAutoPaste: true }
    })
    function isDefault(pageKey) {
        const d = defaults[pageKey];
        if (!d) return true;
        for (const k in d) if (JSON.stringify(Config.settings[k]) !== JSON.stringify(d[k])) return false;
        return true;
    }
    function reset(pageKey) {
        const d = defaults[pageKey];
        if (!d) return;
        for (const k in d) Config.settings[k] = d[k];
        if (pageKey === "look") Wallpaper.followWallpaper(true);
        saved();
    }
}
