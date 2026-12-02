import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import org.kde.taskmanager as TM

// The desktop background, one per screen, under everything.
PanelWindow {
    id: win
    required property ShellScreen modelData

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#0b0b0e"
    WlrLayershell.namespace: "obelisk-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    WallpaperView {
        id: view
        anchors.fill: parent
        animate: !GameMode.sleeping && !win.covered
        source: Wallpaper.sourceFor(win.modelData.name)
    }

    // ---- is the desktop on this screen hidden behind windows? ----
    // Then moving wallpapers stop drawing (they cost the graphics card even unseen).
    property bool covered: false
    onCoveredChanged: console.log("wallpaper", win.modelData.name, covered ? "covered, paused" : "visible, moving", `(${(coverage * 100).toFixed(0)}%)`)

    TM.TasksModel {
        id: here
        groupMode: TM.TasksModel.GroupDisabled
        filterByScreen: true
        screenGeometry: Qt.rect(win.modelData.x, win.modelData.y, win.modelData.width, win.modelData.height)
        filterByCurrentVirtualDesktop: true
        filterByActivity: false
        filterMinimized: true
        filterHidden: true
        onCountChanged: coverCheck.restart()
        onDataChanged: coverCheck.restart()
        onRowsMoved: coverCheck.restart()
        onLayoutChanged: coverCheck.restart()
    }

    function measureCover() {
        const sx = win.modelData.x, sy = win.modelData.y, sw = win.modelData.width, sh = win.modelData.height;
        const rects = [];
        for (let i = 0; i < here.count; i++) {
            const idx = here.index(i, 0);
            if (here.data(idx, TM.AbstractTasksModel.IsMinimized)) continue;
            if (here.data(idx, TM.AbstractTasksModel.IsFullScreen) || here.data(idx, TM.AbstractTasksModel.IsMaximized)) return 1;
            const g = here.data(idx, TM.AbstractTasksModel.Geometry);
            if (g && g.width > 0) rects.push(g);
        }
        // Sample a grid over the screen; tiled windows with thin gaps still count as covered.
        const cols = 32, rows = 14;
        let hit = 0;
        for (let r = 0; r < rows; r++) {
            const y = sy + (r + 0.5) * sh / rows;
            for (let c = 0; c < cols; c++) {
                const x = sx + (c + 0.5) * sw / cols;
                if (rects.some(g => x >= g.x && x < g.x + g.width && y >= g.y && y < g.y + g.height)) hit++;
            }
        }
        return hit / (cols * rows);
    }

    property real coverage: 0
    Timer {
        id: coverCheck
        interval: 150
        onTriggered: {
            win.coverage = win.measureCover();
            win.covered = win.coverage >= 0.97;
        }
    }
    // Windows can change without the model saying so (e.g. dragging); look again now and then.
    Timer { interval: 2000; repeat: true; running: !GameMode.sleeping; onTriggered: coverCheck.restart() }
    Component.onCompleted: coverCheck.restart()

    // `qs ipc -c obelisk call wallpaper grab <file>`: save what DP-2 shows (tests).
    IpcHandler {
        target: "wallpaper"
        enabled: win.modelData.name === Config.mainScreen
        function grab(file: string): void { view.grabToImage(r => r.saveToFile(file), Qt.size(view.width / 2, view.height / 2)); }
        function set(src: string): string { if (src) Wallpaper.set(src); return Wallpaper.current; }
        function setOn(src: string, screen: string): string { Wallpaper.set(src, screen); return JSON.stringify(Config.settings.wallpaperScreens); }
        function shuffle(folder: string): string { Wallpaper.shuffle(folder); return Wallpaper.current; }
        function state(): string {
            return JSON.stringify({ all: Config.settings.wallpaper, screens: Config.settings.wallpaperScreens, fit: Config.settings.wallpaperFit,
                slideshow: Config.settings.wallpaperSlideshow, slideFolder: Config.settings.wallpaperSlideshowFolder,
                recent: Array.from(Config.settings.wallpaperRecent || []).map(r => r.name + (r.thumb ? " [thumb]" : " [no thumb]")) });
        }
        function covered(): string { return `coverage ${(win.coverage * 100).toFixed(0)}% covered=${win.covered} windows=${here.count}`; }
    }
}
