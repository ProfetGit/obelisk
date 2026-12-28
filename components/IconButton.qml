import QtQuick
import qs.theme

// Round hover plate, gentle press dip. Used for every clickable glyph.
Item {
    id: root
    property string icon
    property real iconSize: 16
    property real size: 26
    property color color: Theme.color.text
    property bool active: false
    property string tooltip: ""
    readonly property bool hovered: mouse.containsMouse
    property alias buttons: mouse.acceptedButtons
    signal clicked(var mouse)
    signal wheeled(int dir)

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.sm
        color: root.active ? Theme.color.accentSoft : Theme.color.hover
        opacity: root.active || mouse.containsMouse ? 1 : 0
        Behavior on opacity { HoverAnim { entering: root.active || mouse.containsMouse } }
    }

    Icon {
        id: glyph
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.active ? Theme.color.accent : root.color
        scale: mouse.pressed ? 0.86 : 1
        Behavior on scale { Anim { duration: Theme.anim.fast } }
    }

    Tooltip { text: root.tooltip; show: mouse.containsMouse; pressed: mouse.pressed }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: m => root.clicked(m)
        onWheel: w => { if (w.angleDelta.y !== 0) root.wheeled(w.angleDelta.y > 0 ? 1 : -1); }
    }
}
