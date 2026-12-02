pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The welcome after logging in (session/WelcomeOverlay.qml): a dark screen with the
// same ring as the shut-down screen and a greeting, held while autostarted apps open
// underneath, then a circle opens to reveal the desktop and the bar and dock glide in.
// Only once per login: a marker in $XDG_RUNTIME_DIR (cleared at log out) keeps
// `obelisk reload` from replaying it.
Singleton {
    id: root

    // "" (deciding) | "hold" | "reveal" | "done"
    property string phase: ""
    readonly property bool showing: phase === "hold" || phase === "reveal"
    // Bar and dock wait for this, so they glide in after the reveal instead of under the cover.
    readonly property bool done: phase === "done"
    property string name: ""
    property real startedAt: 0

    readonly property int minMs: 2600
    readonly property int maxMs: 7000
    readonly property int quietMs: 1200

    function greeting() {
        const h = new Date().getHours();
        const part = h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
        return part + (name ? ", " + name : "");
    }

    function play() {
        startedAt = Date.now();
        minPassed = false;
        quiet = false;
        phase = "hold";
        minTimer.restart();
        settle.restart();
        maxTimer.restart();
    }
    function reveal() {
        if (phase !== "hold") return;
        settle.stop();
        minTimer.stop();
        maxTimer.stop();
        phase = "reveal";
        revealTimer.restart();
    }

    // First start in this login?
    Process {
        running: true
        command: ["sh", "-c", "f=\"$XDG_RUNTIME_DIR/obelisk-welcomed\"; if [ -e \"$f\" ]; then echo seen; else touch \"$f\"; echo first; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "first" && Config.settings.welcome) root.play();
                else root.phase = "done";
            }
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1"]
        stdout: StdioCollector { onStreamFinished: root.name = text.trim() }
    }

    // Reveal once apps have stopped popping up (no new window for a moment),
    // never sooner than minMs and never later than maxMs.
    property bool minPassed: false
    property bool quiet: false
    onMinPassedChanged: if (minPassed && quiet) reveal()
    onQuietChanged: if (minPassed && quiet) reveal()
    Timer { id: minTimer; interval: root.minMs; onTriggered: root.minPassed = true }
    Timer { id: settle; interval: root.quietMs; onTriggered: root.quiet = true }
    Connections {
        target: Tasks.windows
        function onCountChanged() { if (root.phase === "hold") { root.quiet = false; settle.restart(); } }
    }
    Timer { id: maxTimer; interval: root.maxMs; onTriggered: root.reveal() }
    Timer { id: revealTimer; interval: 1250; onTriggered: root.phase = "done" }

    IpcHandler {
        target: "welcome"
        // Replay it (the desktop stays usable underneath; any key or click skips).
        function play(): void { root.play(); }
        function skip(): void { root.reveal(); }
        function state(): string { return root.phase; }
    }
}
