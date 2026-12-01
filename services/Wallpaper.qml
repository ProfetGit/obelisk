pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What the desktop shows. Pictures from the wallpaper folder, or generated
// ("flow:<id>") scenes drawn by wallpaper/shaders/flow.frag.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/tools/wallpapers"
    readonly property string dir: Config.settings.wallpaperDir || Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string fallback: dir + "/Lucid Aurora/07. Lucid Aurora.png"
    readonly property string current: Config.settings.wallpaper || fallback

    // mode: 0 silk, 1 aurora, 2 contours. accent is what the shell takes on.
    readonly property var presets: [
        { id: "silk-graphite", name: "Silk · Graphite", mode: 0, a: "#7d8494", b: "#2a2d36", base: "#0b0b0e", accent: "#8c93a3", colours: { grey: 0.5, black: 0.5 } },
        { id: "silk-ember", name: "Silk · Ember", mode: 0, a: "#d07a52", b: "#4a2420", base: "#0d0a0a", accent: "#d08866", colours: { orange: 0.4, brown: 0.3, black: 0.3 } },
        { id: "silk-tide", name: "Silk · Tide", mode: 0, a: "#4fa3b8", b: "#1d3346", base: "#090c10", accent: "#69abc0", colours: { blue: 0.4, teal: 0.3, black: 0.3 } },
        { id: "aurora-teal", name: "Aurora · Teal", mode: 1, a: "#3fc4a0", b: "#3a64b8", base: "#07090d", accent: "#5cc0a4", colours: { teal: 0.3, green: 0.2, blue: 0.2, black: 0.5 } },
        { id: "aurora-violet", name: "Aurora · Violet", mode: 1, a: "#9a7ae0", b: "#d06aa6", base: "#09080d", accent: "#a68ad8", colours: { purple: 0.3, pink: 0.2, black: 0.5 } },
        { id: "contour-mono", name: "Contours · Mono", mode: 2, a: "#b4b8c2", b: "#3a3d46", base: "#0c0c0f", accent: "#9aa0ad", colours: { grey: 0.4, black: 0.6 } },
        { id: "contour-moss", name: "Contours · Moss", mode: 2, a: "#9cc07a", b: "#2c3a2a", base: "#0a0c0a", accent: "#a0bf84", colours: { green: 0.4, black: 0.6 } }
    ]
    function preset(src) {
        if (!src.startsWith("flow:")) return null;
        const id = src.slice(5);
        return presets.find(p => p.id === id) ?? presets[0];
    }
    function kindOf(src) {
        if (src.startsWith("flow:")) return "flow";
        const ext = src.split(".").pop().toLowerCase();
        if (ext === "gif") return "gif";
        if (["mp4", "webm", "mkv", "mov"].indexOf(ext) >= 0) return "video";
        return "image";
    }

    // The main screen decides the shell's colours.
    readonly property string primary: "DP-2"
    function sourceFor(screen) { return Config.settings.wallpaperScreens?.[screen] || current; }
    function onlyOn(screen) {
        const o = Config.settings.wallpaperScreens || {};
        return Object.keys(o).filter(k => o[k]);
    }

    // screen: "" = every screen.
    function set(src, screen) {
        if (!src) return;
        if (!screen) {
            Config.settings.wallpaperScreens = ({});
            Config.settings.wallpaper = src;
        } else {
            const o = Object.assign({}, Config.settings.wallpaperScreens || {});
            o[screen] = src;
            Config.settings.wallpaperScreens = o;
        }
        remember(src);
        recolour();
    }
    // Put a whole earlier state back (the picker's Undo).
    function restore(state) {
        Config.settings.wallpaperScreens = Object.assign({}, state.screens);
        Config.settings.wallpaper = state.all;
        recolour();
    }
    function snapshot() { return { all: Config.settings.wallpaper, screens: Object.assign({}, Config.settings.wallpaperScreens || {}) }; }

    // Settings: a fixed accent instead of one from the wallpaper.
    function setAccent(hex) {
        Config.settings.accentColor = hex;
        Config.settings.accentFromWallpaper = false;
        paletteProc.command = [tool, "accent", hex];
        paletteProc.running = true;
    }
    function followWallpaper(on) {
        Config.settings.accentFromWallpaper = on;
        if (on) recolour();
        else if (Config.settings.accentColor) setAccent(Config.settings.accentColor);
    }

    function recolour() {
        if (!Config.settings.accentFromWallpaper) return;
        const src = sourceFor(primary);
        const p = preset(src);
        paletteProc.command = p ? [tool, "accent", p.accent] : [tool, "palette", src];
        paletteProc.running = true;
    }

    // ---- recently used ----
    function nameOf(src) {
        const p = preset(src);
        if (p) return p.name;
        return items.find(i => i.path === src)?.name ?? src.split("/").pop().replace(/\.[^.]+$/, "");
    }
    function remember(src) {
        const it = items.find(i => i.path === src);
        const entry = { path: src, name: nameOf(src), thumb: it?.thumb ?? "" };
        const old = Array.from(Config.settings.wallpaperRecent || []).filter(r => r.path !== src);
        Config.settings.wallpaperRecent = [entry].concat(old).slice(0, 12);
        // Pictures from outside the folder need their own preview.
        if (!entry.thumb && !preset(src)) { oneThumb.command = [tool, "thumb", src]; oneThumb.running = true; }
    }
    Process {
        id: oneThumb
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                const src = oneThumb.command[2];
                if (!t) return;
                Config.settings.wallpaperRecent = Array.from(Config.settings.wallpaperRecent || [])
                    .map(r => r.path === src ? Object.assign({}, r, { thumb: t }) : r);
            }
        }
    }

    // ---- picking for you ----
    function folderEntries(folder) {
        if (folder === "Generated") return presets.map(p => "flow:" + p.id);
        return items.filter(i => i.folder === folder).map(i => i.path);
    }
    function folderOf(src) {
        if (src.startsWith("flow:")) return "Generated";
        return items.find(i => i.path === src)?.folder ?? "";
    }
    function shuffle(folder) {
        const pool = folderEntries(folder || folderOf(current) || "Generated").filter(p => p !== current);
        if (pool.length) set(pool[Math.floor(Math.random() * pool.length)], "");
    }

    // Slideshow: a new picture from the chosen folder every N minutes (not during games).
    function startSlideshow(minutes, folder) {
        Config.settings.wallpaperSlideshowFolder = folder || folderOf(current) || "Generated";
        Config.settings.wallpaperSlideshow = minutes;
    }
    Timer {
        interval: Math.max(1, Config.settings.wallpaperSlideshow) * 60000
        repeat: true
        running: Config.settings.wallpaperSlideshow > 0
        onTriggered: { if (GameMode.sleeping) root.slideDue = true; else root.shuffle(Config.settings.wallpaperSlideshowFolder); }
    }
    property bool slideDue: false
    Connections {
        target: GameMode
        function onSleepingChanged() { if (!GameMode.sleeping && root.slideDue) { root.slideDue = false; root.shuffle(Config.settings.wallpaperSlideshowFolder); } }
    }

    // ---- any picture on the computer ----
    signal browsed()
    function browse() {
        browseProc.running = true;
    }
    Process {
        id: browseProc
        command: ["kdialog", "--title", "Choose a wallpaper", "--getopenfilename", Quickshell.env("HOME") + "/Pictures",
            "Pictures and videos (*.png *.jpg *.jpeg *.webp *.bmp *.gif *.mp4 *.webm *.mkv *.mov)"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim();
                if (f) root.set(f, "");
                root.browsed();
            }
        }
    }

    Process { id: paletteProc }

    // ---- the folder, for the picker ----
    property var items: []
    readonly property var folders: {
        const seen = [];
        for (const it of items) if (seen.indexOf(it.folder) < 0) seen.push(it.folder);
        seen.sort((a, b) => (a === "Other") - (b === "Other") || a.localeCompare(b));
        return seen;
    }
    property bool making: false
    property string _lastList: ""

    function refresh() { listProc.running = true; }
    Process {
        id: listProc
        command: [root.tool, "list", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                // Same list again (nothing new): keep the old one so open views don't reset.
                if (text === root._lastList) return;
                try { root.items = JSON.parse(text); root._lastList = text; } catch (e) { console.warn("wallpapers list:", e); }
            }
        }
    }
    // Thumbnails for new pictures, quietly in the background (first run ~10 s for 400).
    Process {
        id: thumbProc
        running: true
        command: ["nice", "-n", "15", root.tool, "thumbs", root.dir]
        onRunningChanged: { root.making = running; if (!running) root.refresh(); }
    }
    function makeThumbs() { if (!thumbProc.running) thumbProc.running = true; }
}
