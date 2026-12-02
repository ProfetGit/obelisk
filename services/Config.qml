pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/obelisk"

    property alias settings: settingsAdapter
    property alias colors: colorsAdapter

    // The screen that gets the dock, launcher, settings and pop-ups: the "mainScreen"
    // setting, else $OBELISK_MAIN_SCREEN, else the largest screen.
    readonly property string mainScreen: {
        const screens = Quickshell.screens;
        const want = settingsAdapter.mainScreen || Quickshell.env("OBELISK_MAIN_SCREEN") || "";
        let best = null;
        for (const s of screens) {
            if (s.name === want) return want;
            if (!best || s.width * s.height > best.width * best.height) best = s;
        }
        return best ? best.name : "";
    }

    FileView {
        path: root.dir + "/settings.json"
        watchChanges: true
        // Writes in order, right away: background writes let an older save land last when
        // one action changes several settings (e.g. wallpaper + screens + recent).
        blockWrites: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter() }

        JsonAdapter {
            id: settingsAdapter
            property real animSpeed: 1.0
            property string mainScreen: ""     // empty = the largest screen
            property int dockHideDelay: 400
            property bool islandMusic: true
            property bool islandStats: true
            // Bar clock: 24-hour, seconds, date next to the time.
            property bool clock24h: true
            property bool clockSeconds: false
            property bool clockDate: true
            // Welcome animation once per login.
            property bool welcome: true
            property bool sleepWhenGaming: true
            property bool notifSound: true
            property bool dnd: false
            property real dndUntil: 0          // ms since epoch; 0 = until turned off
            property list<string> mutedApps: []        // no pop-ups (and no sound)
            property list<string> silencedApps: []     // pop-ups, but no sound
            property list<string> silencedKinds: []    // no sound for a kind, e.g. "transfer"
            property list<string> pinned: []
            // Items: an app id string, or { "name": "...", "apps": [ids] } for a group.
            property var favourites: []
            property list<string> hiddenApps: []
            // %s is replaced by the search text.
            property string webSearch: "https://www.google.com/search?q=%s"
            // Image/gif/video path, or "flow:<preset>" for a generated one. "" = default.
            property string wallpaper: ""
            property string wallpaperDir: ""
            property bool accentFromWallpaper: true
            // Fixed accent ("#rrggbb") used while accentFromWallpaper is off; "" = keep the current one.
            property string accentColor: ""
            // KDE apps, GTK apps and the terminal take on the accent too (tools/recolour).
            property bool appsFollowAccent: true
            // Per screen ({ "DP-1": path }); screens not listed show `wallpaper`.
            property var wallpaperScreens: ({})
            // fill | fit | stretch | center | tile
            property string wallpaperFit: "fill"
            // Slideshow: minutes between changes (0 = off) and which folder ("Generated" = scenes).
            property int wallpaperSlideshow: 0
            property string wallpaperSlideshowFolder: ""
            // Newest first: [{ path, name, thumb }]
            property var wallpaperRecent: []
            // Clipboard panel: picking an entry also pastes it (simulated Ctrl+V via ydotool).
            property bool clipAutoPaste: true
            // Generated wallpapers: move at all, and how often (0 = every screen refresh, 165 Hz here).
            property bool wallpaperMotion: true
            property int wallpaperFps: 120
        }
    }

    FileView {
        path: root.dir + "/colors.json"
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: colorsAdapter
            property string accent: "#8c9099"
            property string accentText: "#0e0e10"
        }
    }
}
