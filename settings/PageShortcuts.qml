import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services
import qs.components

// Read live from KDE's shortcut list, so changes made in System Settings show here.
ColumnLayout {
    id: page
    spacing: 22

    property var keys: ({})
    FileView {
        path: Quickshell.env("HOME") + "/.config/kglobalshortcutsrc"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: page.keys = page.parse(text())
    }
    // "Name=Active\tAlt,Default,Friendly" with "\," for a literal comma.
    function parse(t) {
        const out = {};
        let group = "";
        for (const line of t.split("\n")) {
            if (line.startsWith("[")) { group = line.trim(); continue; }
            if (group !== "[kwin]" && group !== "[ksmserver]") continue;
            const eq = line.indexOf("=");
            if (eq < 0) continue;
            const name = line.slice(0, eq);
            // KConfig escapes first (\\ → \, \t → tab), then the list's own "\," for a comma.
            const raw = line.slice(eq + 1);
            let rest = "";
            for (let i = 0; i < raw.length; i++) {
                if (raw[i] === "\\" && raw[i + 1] === "\\") { rest += "\\"; i++; continue; }
                if (raw[i] === "\\" && raw[i + 1] === "t") { rest += "\t"; i++; continue; }
                rest += raw[i];
            }
            let active = "";
            for (let i = 0; i < rest.length; i++) {
                if (rest[i] === "\\" && rest[i + 1] === ",") { active += ","; i++; continue; }
                if (rest[i] === ",") break;
                active += rest[i];
            }
            out[name] = active === "none" ? [] : active.split("\t").filter(s => s);
        }
        return out;
    }
    function pretty(k) {
        return k.replace(/\+/g, " + ").replace("Media Play", "Play/pause key").replace("Media Next", "Next key")
                .replace("Media Previous", "Previous key").replace("Media Stop", "Stop key").replace("Media Pause", "Pause key")
                .replace("Volume Up", "Volume up key").replace("Volume Down", "Volume down key").replace("Volume Mute", "Mute key")
                .replace("Microphone Mute", "Mic mute key").replace("Microphone Volume Up", "Mic up key").replace("Microphone Volume Down", "Mic down key")
                .replace("Screensaver", "Screensaver key");
    }

    readonly property var groups: [
        { title: "Open", rows: [
            ["Obelisk: Launcher", "Launcher (tap Meta on its own)"], ["Obelisk: Control center", "Control center"],
            ["Obelisk: Clipboard", "Clipboard history"], ["Obelisk: Wallpaper", "Wallpaper picker"],
            ["Obelisk: Assistant", "AI assistant"], ["Obelisk: Ask about screen", "Ask AI about part of the screen"], ["Obelisk: Ask about text", "Ask AI about highlighted text"],
            ["Obelisk: Settings", "These settings"], ["Obelisk: Power menu", "Power menu"] ] },
        { title: "Windows", rows: [
            ["Walk Through Windows", "Switch windows"], ["Lock Session", "Lock the screen"] ] },
        { title: "Dock", rows: [["Obelisk: Dock 1", "Open dock app 1 … 9"]] },
        { title: "Sound and music", rows: [
            ["Obelisk: Volume up", "Volume up"], ["Obelisk: Volume down", "Volume down"],
            ["Obelisk: Volume up a little", "Volume up a little"], ["Obelisk: Mute", "Mute"],
            ["Obelisk: Microphone mute", "Microphone mute"], ["Obelisk: Play or pause", "Play or pause"],
            ["Obelisk: Next track", "Next track"], ["Obelisk: Previous track", "Previous track"] ] }
    ]

    Group {
        title: ""
        SettingRow {
            title: "Change a shortcut"
            sub: "Opens KDE's shortcut settings. Obelisk's are listed under “KWin”, starting with “Obelisk:”."
            Chip {
                label: "Open shortcut settings"
                icon: "open"
                onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings", "kcm_keys"]); }
            }
        }
    }

    Repeater {
        model: page.groups
        delegate: Group {
            id: g
            required property var modelData
            title: modelData.title
            Repeater {
                model: g.modelData.rows
                delegate: SettingRow {
                    id: r
                    required property var modelData
                    readonly property var combos: {
                        const c = page.keys[modelData[0]] ?? [];
                        if (modelData[0] === "Obelisk: Dock 1" && c.length) return [c[0].replace(/1$/, "1 … 9")];
                        return c;
                    }
                    title: modelData[1]
                    Row {
                        spacing: 6
                        StyledText {
                            visible: r.combos.length === 0
                            text: "Not set"
                            color: Theme.color.textFaint
                            font.pixelSize: Theme.font.sm
                        }
                        Repeater {
                            model: r.combos
                            delegate: Rectangle {
                                required property string modelData
                                height: 26
                                width: kl.implicitWidth + 18
                                radius: Theme.radius.sm
                                color: Theme.color.surface3
                                border.width: 1
                                border.color: Theme.color.border
                                StyledText {
                                    id: kl
                                    anchors.centerIn: parent
                                    text: page.pretty(parent.modelData)
                                    font.family: Theme.font.family
                                    font.pixelSize: Theme.font.sm
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
