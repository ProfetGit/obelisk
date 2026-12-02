pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Carries the accent into KDE apps, GTK apps and the terminal (tools/recolour)
// a moment after it settles, so browsing wallpapers doesn't recolour apps on every step.
Singleton {
    id: root
    readonly property bool on: Config.settings.appsFollowAccent
    readonly property string accent: String(Config.colors.accent)
    property string applied: ""

    onAccentChanged: if (on) settle.restart()
    onOnChanged: {
        if (on) settle.restart();
        else { proc.command = [Quickshell.shellDir + "/tools/recolour", "restore"]; proc.running = true; applied = ""; }
    }
    Component.onCompleted: if (on) settle.restart()

    Timer {
        id: settle
        interval: 2500
        onTriggered: {
            if (!root.on || root.accent === root.applied) return;
            if (proc.running) { restart(); return; }
            proc.command = [Quickshell.shellDir + "/tools/recolour", "apply", root.accent];
            proc.running = true;
            root.applied = root.accent;
        }
    }
    Process {
        id: proc
        stdout: StdioCollector { onStreamFinished: if (text.trim()) console.log("app colours:", text.trim()) }
    }
}
