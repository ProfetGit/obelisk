import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

// A real timer (a systemd user timer set by the assistant). Counts down; notifies when it ends.
Rectangle {
    id: root
    property var payload: ({})
    readonly property bool set: !!payload.end
    readonly property real total: Number(payload.seconds ?? 0)
    property real now: Date.now() / 1000
    readonly property real remaining: Math.max(0, Number(payload.end ?? 0) - now)
    readonly property bool done: set && remaining <= 0
    property bool cancelled: false
    function fmt(s) {
        s = Math.ceil(s);
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), x = s % 60;
        const two = n => (n < 10 ? "0" : "") + n;
        return h > 0 ? h + ":" + two(m) + ":" + two(x) : m + ":" + two(x);
    }
    Timer { running: root.set && !root.done && !root.cancelled && root.visible; interval: 250; repeat: true; onTriggered: root.now = Date.now() / 1000 }

    width: 400
    height: 74
    radius: Theme.radius.lg
    color: Theme.color.surface2
    border.width: 1
    border.color: done ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
    Behavior on border.color { CAnim {} }

    Rectangle {
        x: 14; anchors.verticalCenter: parent.verticalCenter
        width: 44; height: 44; radius: 22
        color: Theme.color.surface3
        Icon { anchors.centerIn: parent; name: root.done ? "bell" : "timer"; size: 20; color: root.done ? Theme.color.accent : Theme.color.text }
    }
    Column {
        x: 70
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        StyledText { text: String(root.payload.label ?? "Timer"); textFormat: Text.PlainText; font.pixelSize: Theme.font.sm; color: Theme.color.textDim; elide: Text.ElideRight; width: root.width - 70 - 110 }
        StyledText {
            text: root.cancelled ? "Cancelled" : !root.set ? "Setting the timer…" : root.done ? "Time's up" : root.fmt(root.remaining)
            font.pixelSize: Theme.font.xl
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            color: root.cancelled || !root.set ? Theme.color.textDim : Theme.color.text
        }
    }
    Chip {
        visible: root.set && !root.done && !root.cancelled
        anchors.right: parent.right; anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        label: "Cancel"
        onClicked: { Quickshell.execDetached(["systemctl", "--user", "stop", String(root.payload.unit) + ".timer"]); root.cancelled = true; }
    }
    Rectangle {
        visible: root.set && !root.done && !root.cancelled
        anchors.bottom: parent.bottom
        x: 14
        height: 3; radius: 1.5
        width: Math.max(0, (parent.width - 28) * (1 - root.remaining / Math.max(1, root.total)))
        color: Theme.color.accent
    }
}
