pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history (Windows-style Win+V): wl-paste watchers feed cliphist while the
// shell runs; tools/clip lists, restores, pins and forgets entries. Password managers
// mark their copies as sensitive and cliphist skips those.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/tools/clip"
    property var items: []
    property bool loaded: false

    function refresh() { listProc.running = true; }
    function copy(item) { Quickshell.execDetached([tool, "copy", item.uid]); }
    // Like Windows: put it on the clipboard, then paste into the app that had focus.
    // Terminals paste with Ctrl+Shift+V.
    readonly property var terminals: ["alacritty", "Alacritty", "kitty", "org.kde.konsole", "konsole", "foot", "org.wezfurlong.wezterm",
        "com.mitchellh.ghostty", "ghostty", "xterm", "org.kde.yakuake", "org.gnome.Ptyxis", "org.gnome.Terminal", "com.raggesilver.BlackBox"]
    function paste(item) {
        if (!Config.settings.clipAutoPaste) { copy(item); return; }
        const term = terminals.indexOf(Tasks.activeAppId) >= 0;
        Quickshell.execDetached(["env", "YDOTOOL_SOCKET=" + socket, tool, "paste", item.uid, term ? "terminal" : "normal"]);
    }
    function setPinned(item, on) {
        items = items.map(i => i.uid === item.uid ? Object.assign({}, i, { pinned: on }) : i);
        run([tool, on ? "pin" : "unpin", item.uid]);
    }
    function remove(item) {
        items = items.filter(i => i.uid !== item.uid);
        run([tool, "delete", item.uid]);
    }
    // Like Windows: pinned entries stay.
    function clear() {
        items = items.filter(i => i.pinned);
        run([tool, "clear"]);
    }

    // Changes run one after another, then the list is read again.
    property var queue: []
    function run(cmd) { queue = queue.concat([cmd]); next(); }
    function next() {
        if (worker.running || queue.length === 0) return;
        worker.command = queue[0];
        queue = queue.slice(1);
        worker.running = true;
    }
    Process {
        id: worker
        onExited: { if (root.queue.length) root.next(); else root.refresh(); }
    }

    Process {
        id: listProc
        command: [root.tool, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.items = JSON.parse(text); root.loaded = true; } catch (e) { console.warn("clip list:", e); }
            }
        }
    }

    // Keyboard-only virtual device for the simulated paste (own socket, no virtual mouse).
    readonly property string socket: Quickshell.env("XDG_RUNTIME_DIR") + "/obelisk-ydotool.socket"
    Process {
        id: keyDaemon
        running: Config.settings.clipAutoPaste
        command: ["ydotoold", "-m", "-p", root.socket, "-P", "0600"]
        onRunningChanged: if (!running && Config.settings.clipAutoPaste) keyRestart.start()
    }
    Timer { id: keyRestart; interval: 5000; onTriggered: keyDaemon.running = Config.settings.clipAutoPaste }

    // tools/clip-store decides per copy: text stays text, any picture is stored as PNG
    // (cliphist mistakes WebP and friends for text); PNGs come from the second watcher.
    Process {
        id: watcher
        running: true
        command: ["wl-paste", "--watch", root.storeTool]
        onRunningChanged: if (!running) watchRestart.start()
    }
    Timer { id: watchRestart; interval: 2000; onTriggered: watcher.running = true }
    // Pictures straight from the copy: screenshot tools quit right after copying.
    Process {
        id: pngWatcher
        running: true
        command: ["wl-paste", "--type", "image/png", "--watch", root.storeTool, "png"]
        onRunningChanged: if (!running) pngRestart.start()
    }
    Timer { id: pngRestart; interval: 2000; onTriggered: pngWatcher.running = true }
    readonly property string storeTool: Quickshell.shellDir + "/tools/clip-store"

    // A `wl-paste --watch` can go quietly deaf (stops seeing clipboard changes, e.g. after
    // a KWin reconfigure) while the process itself is still alive, so the exit-triggered
    // restarts above never fire. Recycle both watchers on a timer so a stuck one can't stay
    // stuck for long; a fresh `wl-paste --watch` re-registers with the compositor.
    Timer {
        interval: 5 * 60 * 1000
        running: true
        repeat: true
        onTriggered: { watcher.running = false; pngWatcher.running = false; }
    }
}
