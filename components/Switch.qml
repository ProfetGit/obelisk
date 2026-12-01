import QtQuick
import qs.theme

// On/off switch: the knob glides across, the track fills with the accent.
Item {
    id: root
    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: 40
    implicitHeight: 24

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.color.accent : Theme.color.surface3
        border.width: 1
        border.color: root.checked ? Qt.alpha(Theme.color.accent, 0.6) : (mouse.containsMouse ? Theme.color.textFaint : Theme.color.border)
        Behavior on color { CAnim {} }
        Behavior on border.color { HoverColor { entering: mouse.containsMouse } }
    }
    Rectangle {
        width: 18
        height: 18
        radius: 9
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - 3 : 3
        color: root.checked ? Theme.color.accentText : Theme.color.textDim
        scale: mouse.pressed ? 0.88 : 1
        Behavior on x { Anim {} }
        Behavior on color { CAnim {} }
        Behavior on scale { Anim { duration: Theme.anim.fast } }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
