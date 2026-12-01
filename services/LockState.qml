pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Hands the main screen's wallpaper and the accent to the lock screen
// (lockscreen/, a separate greeter process) as ~/.config/obelisk/lock-state.qml.
Singleton {
    id: root

    readonly property string src: Wallpaper.sourceFor(Wallpaper.primary)
    readonly property string text: {
        const kind = Wallpaper.kindOf(src);
        const p = Wallpaper.preset(src);
        let k = "none", image = "";
        if (kind === "flow") k = "flow";
        else if (kind === "video") {
            const t = Wallpaper.items.find(i => i.path === src)?.thumb
                   ?? (Config.settings.wallpaperRecent || []).find(r => r.path === src)?.thumb ?? "";
            if (t) { k = "image"; image = t; }
        } else if (src) { k = "image"; image = src; }
        const q = s => JSON.stringify(String(s));
        return "import QtQuick\n"
            + "// Written by the Obelisk shell (services/LockState.qml). Read by the lock screen.\n"
            + "QtObject {\n"
            + `    readonly property string kind: ${q(k)}\n`
            + `    readonly property url image: ${q(image ? "file://" + image.split("/").map(encodeURIComponent).join("/") : "")}\n`
            + `    readonly property string name: ${q(Wallpaper.nameOf(src))}\n`
            + `    readonly property real mode: ${p ? p.mode : 0}\n`
            + `    readonly property color colA: ${q(p ? p.a : "#7d8494")}\n`
            + `    readonly property color colB: ${q(p ? p.b : "#2a2d36")}\n`
            + `    readonly property color base: ${q(p ? p.base : "#0b0b0e")}\n`
            + `    readonly property bool motion: ${Config.settings.wallpaperMotion ? "true" : "false"}\n`
            + `    readonly property bool clock24h: ${Config.settings.clock24h ? "true" : "false"}\n`
            + `    readonly property color accent: ${q(Config.colors.accent)}\n`
            + `    readonly property color accentText: ${q(Config.colors.accentText)}\n`
            + "}\n";
    }

    property string _written: ""
    onTextChanged: saveTimer.restart()
    Component.onCompleted: saveTimer.restart()

    Timer {
        id: saveTimer
        interval: 1500
        onTriggered: {
            if (root.text === root._written) return;
            root._written = root.text;
            file.setText(root.text);
        }
    }

    FileView {
        id: file
        path: Config.dir + "/lock-state.qml"
        blockWrites: true
        atomicWrites: true
    }
}
