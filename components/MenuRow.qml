import QtQuick
import qs.theme

// One clickable menu line: glyph + text. `confirm` text means a second click is needed.
Item {
    id: root
    property string icon
    property string text
    property string confirm: ""
    property bool danger: false
    property bool checked: false
    property bool armed: false
    signal triggered()

    width: parent ? parent.width : 200
    height: 32

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.sm
        color: root.armed ? Qt.alpha(Theme.color.danger, 0.16) : Theme.color.hover
        opacity: area.containsMouse || root.armed ? 1 : 0
        Behavior on opacity { HoverAnim { entering: area.containsMouse || root.armed } }
    }
    Icon {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 15
        strokeWidth: 1.8
        color: root.danger ? Theme.color.danger : root.checked ? Theme.color.accent : area.containsMouse ? Theme.color.text : Theme.color.textDim
    }
    StyledText {
        x: 34
        width: parent.width - 44
        anchors.verticalCenter: parent.verticalCenter
        text: root.armed ? root.confirm : root.text
        elide: Text.ElideRight
        color: root.danger ? Theme.color.danger : Theme.color.text
    }
    Icon {
        visible: root.checked
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        name: "check"
        size: 14
        color: Theme.color.accent
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: {
            if (root.confirm && !root.armed) { root.armed = true; return; }
            root.armed = false;
            root.triggered();
        }
        onContainsMouseChanged: if (!containsMouse) disarm.restart(); else disarm.stop()
    }
    Timer { id: disarm; interval: 2500; onTriggered: root.armed = false }
}
