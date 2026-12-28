import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services
import qs.components

// About this computer: what's inside, how full the drives are, how long it's been on.
ColumnLayout {
    id: page
    spacing: 22

    property var info: null
    Process {
        running: true
        command: [Quickshell.shellDir + "/tools/sysinfo"]
        stdout: StdioCollector { onStreamFinished: { try { page.info = JSON.parse(text); } catch (e) { console.warn("sysinfo:", e); } } }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property int upSecs: info ? Math.max(0, Math.floor(clock.date.getTime() / 1000) - info.booted) : 0
    function uptimeText(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        if (d > 0) return d + (d === 1 ? " day " : " days ") + h + " h";
        if (h > 0) return h + " h " + m + " min";
        return m + " min";
    }
    readonly property string screensText: Quickshell.screens.map(s => s.name + " · " + s.width + "×" + s.height).join("   ")
    function details() {
        if (!info) return "";
        return [
            "Computer: " + info.host,
            "System: " + info.os + " (Linux " + info.kernel + "), Obelisk desktop on KDE Plasma " + info.plasma,
            "Processor: " + info.cpu + " (" + info.threads + " threads)",
            "Graphics: " + info.gpu,
            "Memory: " + info.ram + " GB",
            ...info.disks.map(d => d.label + ": " + d.free + " GB free of " + d.total + " GB"),
            "Screens: " + screensText
        ].join("\n");
    }
    property bool copied: false
    Timer { id: copiedReset; interval: 1800; onTriggered: page.copied = false }
    property bool askRestart: false
    Timer { id: restartCancel; interval: 4000; onTriggered: page.askRestart = false }

    // ---- header ----
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 96
        radius: Theme.radius.lg
        color: Theme.color.surface2
        border.width: 1
        border.color: Theme.color.border
        Rectangle {
            id: badge
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 58
            height: 58
            radius: 16
            color: Theme.color.accentSoft
            border.width: 1
            border.color: Qt.alpha(Theme.color.accent, 0.35)
            Icon { anchors.centerIn: parent; name: "monitor"; size: 28; color: Theme.color.accent }
        }
        ColumnLayout {
            anchors.left: badge.right
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            StyledText { text: page.info?.host ?? "This computer"; font.pixelSize: Theme.font.xl; font.weight: Font.DemiBold }
            StyledText {
                text: page.info ? page.info.os + " · Obelisk desktop on KDE Plasma " + page.info.plasma : "Looking…"
                color: Theme.color.textDim
                font.pixelSize: Theme.font.sm
            }
        }
        StyledText {
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            text: page.info ? "On for " + page.uptimeText(page.upSecs) : ""
            color: Theme.color.textDim
            font.pixelSize: Theme.font.sm
        }
    }

    Group {
        title: "Inside"
        SettingRow { title: "Processor"; sub: page.info ? page.info.threads + " threads" : ""; StyledText { text: page.info?.cpu ?? "…"; color: Theme.color.textDim } }
        SettingRow { title: "Graphics"; StyledText { text: page.info?.gpu ?? "…"; color: Theme.color.textDim } }
        SettingRow { title: "Memory"; StyledText { text: page.info ? page.info.ram + " GB" : "…"; color: Theme.color.textDim } }
        SettingRow { title: "Screens"; StyledText { text: page.screensText; color: Theme.color.textDim } }
    }

    Group {
        title: "Storage"
        note: "Running low? Empty the Trash, or let the updates window clear old update downloads."
        Repeater {
            model: page.info?.disks ?? []
            delegate: SettingRow {
                id: dr
                required property var modelData
                title: modelData.label
                sub: modelData.free + " GB free of " + modelData.total + " GB"
                below: true
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Theme.color.surface3
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        width: parent.width * dr.modelData.used
                        // Turns warm when the drive is getting full.
                        color: dr.modelData.used > 0.9 ? Theme.color.danger : dr.modelData.used > 0.8 ? "#c9a56a" : Theme.color.accent
                    }
                }
            }
        }
    }

    Group {
        title: "Help"
        SettingRow {
            title: "Copy these details"
            sub: "Handy when asking someone for help"
            Chip {
                label: page.copied ? "Copied" : "Copy"
                icon: page.copied ? "check" : "copy"
                on: page.copied
                onClicked: {
                    Quickshell.execDetached(["wl-copy", "--type", "text/plain;charset=utf-8", page.details()]);
                    page.copied = true;
                    copiedReset.restart();
                }
            }
        }
        SettingRow {
            title: "Check for updates"
            sub: "Opens the updates window"
            Chip { label: "Open"; icon: "update"; onClicked: Ui.show("updates") }
        }
        SettingRow {
            title: "Restart the desktop"
            sub: page.askRestart ? "Click again: the bar, dock and wallpaper blink off for a second. Your apps stay open."
                                 : "If the bar, dock or pop-ups act up. Your apps stay open."
            Chip {
                label: page.askRestart ? "Yes, restart" : "Restart"
                icon: "refresh"
                on: page.askRestart
                onClicked: {
                    if (!page.askRestart) { page.askRestart = true; restartCancel.restart(); return; }
                    // Reload first: a changed service file decides what the restart closes.
                    Quickshell.execDetached(["sh", "-c", "systemctl --user daemon-reload; exec systemctl --user restart obelisk.service"]);
                }
            }
        }
    }
}
