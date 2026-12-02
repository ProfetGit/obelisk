import QtQuick

Item {
    id: root
    property string icon
    property real iconSize: 16
    property real size: 30
    property color color: Theme.color.text
    property bool active: false
    property string tooltip: ""
    property bool enabledLook: true
    readonly property bool hovered: mouse.containsMouse
    signal clicked(var mouse)

    implicitWidth: size
    implicitHeight: size
    opacity: enabledLook ? 1 : 0.38

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.sm
        color: root.active ? Theme.color.accentSoft : Theme.color.hover
        opacity: (root.active || mouse.containsMouse) && root.enabledLook ? 1 : 0
        Behavior on opacity { HoverAnim { entering: root.active || mouse.containsMouse } }
    }
    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.active ? Theme.color.accent : root.color
        scale: mouse.pressed && root.enabledLook ? 0.88 : 1
        Behavior on scale { Anim { duration: Theme.anim.fast } }
    }
    Tip { text: root.tooltip; show: mouse.containsMouse && !mouse.pressed }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (root.enabledLook) root.clicked(m); }
    }
}
