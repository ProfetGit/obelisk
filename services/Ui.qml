pragma Singleton
import QtQuick
import Quickshell

// Which overlay is open. Only one at a time; opening one closes the others.
Singleton {
    id: root

    property string open: ""
    // Meta+N: open/focus the Nth dock app (1-based).
    signal dockActivate(int n)
    // Text the launcher starts with (set by `qs ipc call shell search <text>`).
    property string launcherQuery: ""
    // Screen-x of the island that opened the current popout, for placing it.
    property real anchorX: 0
    property real anchorWidth: 0
    // Screen that island is on; "" = the main one.
    property string anchorScreen: ""
    // One of the cards under the bar is open (not a panel with a window of its own).
    readonly property bool popoutOpen: ["stats", "control", "calendar", "window", "updates", "music", "downloads"].includes(open)

    function _anchor(item) {
        const p = item ? item.mapToItem(null, 0, 0) : null;
        anchorX = p ? p.x : 0;
        anchorWidth = p ? item.width : 0;
        anchorScreen = item?.QsWindow?.window?.screen?.name ?? "";
    }

    // Without an anchor (keyboard), popouts sit at the right edge.
    function toggle(name) {
        if (open !== name) _anchor(null);
        if (name === "clipboard" && open !== name) { clipX = -1; clipY = -1; }
        open = (open === name) ? "" : name;
    }
    function toggleAt(name, item) {
        const screen = anchorScreen;
        _anchor(item);
        // The same island on another screen moves the card there instead of closing it.
        open = (open === name && anchorScreen === screen) ? "" : name;
    }
    function openAt(name, item) {
        _anchor(item);
        open = name;
    }

    // Hover-driven music popout: stays open while pointer is on the island or card.
    property bool musicHoverIsland: false
    property bool musicHoverPopout: false
    property bool musicPinned: false
    onMusicHoverIslandChanged: _syncMusicHover()
    onMusicHoverPopoutChanged: _syncMusicHover()
    function _syncMusicHover() {
        if (musicHoverIsland || musicHoverPopout) musicCloseTimer.stop();
        else if (open === "music" && !musicPinned) musicCloseTimer.restart();
    }
    Timer {
        id: musicCloseTimer
        interval: 350
        onTriggered: if (!root.musicHoverIsland && !root.musicHoverPopout && root.open === "music" && !root.musicPinned) root.open = ""
    }

    // Hover-driven downloads popout: the same.
    property bool downloadsHoverIsland: false
    property bool downloadsHoverPopout: false
    property bool downloadsPinned: false
    onDownloadsHoverIslandChanged: _syncDownloadsHover()
    onDownloadsHoverPopoutChanged: _syncDownloadsHover()
    function _syncDownloadsHover() {
        if (downloadsHoverIsland || downloadsHoverPopout) downloadsCloseTimer.stop();
        else if (open === "downloads" && !downloadsPinned) downloadsCloseTimer.restart();
    }
    Timer {
        id: downloadsCloseTimer
        interval: 350
        onTriggered: if (!root.downloadsHoverIsland && !root.downloadsHoverPopout && root.open === "downloads" && !root.downloadsPinned) root.open = ""
    }

    // Clipboard panel: global pointer position it opens at (-1 = middle of the main screen).
    property real clipX: -1
    property real clipY: -1
    function clipboardAt(arg) {
        if (open === "clipboard") { open = ""; return; }
        const p = String(arg).split(",").map(Number);
        clipX = p.length === 2 && !isNaN(p[0]) ? p[0] : -1;
        clipY = p.length === 2 && !isNaN(p[1]) ? p[1] : -1;
        open = "clipboard";
    }
    function show(name) {
        if (open !== name) _anchor(null);
        open = name;
    }
    function close() { open = ""; }

    onOpenChanged: {
        if (open !== "music") musicPinned = false;
        if (open !== "downloads") downloadsPinned = false;
        if (GameMode.sleeping && open !== "") open = "";
    }
}
