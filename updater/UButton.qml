import QtQuick
import qs.theme
import qs.components

// Text button. primary: accent fill (the one main action); otherwise a quiet plate.
// `confirm`: first click arms it (text changes), second click acts.
Rectangle {
    id: root
    property string text
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property string confirm: ""
    property bool armed: false
    signal clicked()

    readonly property bool hot: area.containsMouse && enabled
    implicitWidth: Math.max(primary ? 0 : 64, row.implicitWidth + 28)
    implicitHeight: primary ? 40 : 32
    radius: Theme.radius.md
    opacity: enabled ? 1 : 0.45
    Behavior on opacity { Anim { duration: Theme.anim.fast } }

    color: primary ? Theme.color.accent : armed ? Qt.alpha(Theme.color.danger, 0.16) : hot ? Theme.color.surface3 : Theme.color.surface2
    Behavior on color { HoverColor { entering: root.hot } }
    border.width: primary ? 0 : 1
    border.color: armed ? Qt.alpha(Theme.color.danger, 0.5) : Theme.color.border

    // Primary hover: a soft light wash instead of a colour change.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "white"
        visible: root.primary
        opacity: root.hot ? 0.09 : 0
        Behavior on opacity { HoverAnim { entering: root.hot } }
    }

    scale: area.pressed ? 0.98 : 1
    Behavior on scale { Anim { duration: Theme.anim.fast } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.primary ? 17 : 15
            strokeWidth: 1.9
            color: label.color
        }
        StyledText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.armed ? root.confirm : root.text
            font.weight: root.primary ? Font.DemiBold : Font.Medium
            font.pixelSize: root.primary ? Theme.font.lg : Theme.font.md
            color: root.primary ? Theme.color.accentText : (root.danger || root.armed) ? Theme.color.danger : Theme.color.text
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.confirm && !root.armed) { root.armed = true; disarm.restart(); return; }
            root.armed = false;
            root.clicked();
        }
    }
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = false }
}
