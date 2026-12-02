import QtQuick

Item {
    id: root
    property string text
    property bool primary: false
    property bool danger: false
    property bool enabledLook: true
    property string icon: ""
    signal clicked()
    implicitWidth: Math.max(84, label.implicitWidth + 32 + (icon ? 22 : 0))
    implicitHeight: 34
    opacity: enabledLook ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.md
        color: root.primary ? Theme.color.accent : root.danger ? Qt.alpha(Theme.color.danger, 0.18) : Theme.color.surface3
        border.width: root.primary ? 0 : 1
        border.color: root.danger ? Qt.alpha(Theme.color.danger, 0.5) : Theme.color.border
        Behavior on color { CAnim { duration: Theme.anim.fast } }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.primary ? Qt.rgba(1, 1, 1, 0.12) : Theme.color.hover
            opacity: m.containsMouse && root.enabledLook ? (root.primary ? 1 : 0.9) : 0
            Behavior on opacity { HoverAnim { entering: m.containsMouse } }
        }
    }
    Row {
        anchors.centerIn: parent
        spacing: 7
        scale: m.pressed && root.enabledLook ? 0.97 : 1
        Behavior on scale { Anim { duration: Theme.anim.fast } }
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 15
            color: root.primary ? Theme.color.accentText : root.danger ? Theme.color.danger : Theme.color.text
        }
        StyledText {
            id: label
            text: root.text
            font.weight: Font.Medium
            color: root.primary ? Theme.color.accentText : root.danger ? Theme.color.danger : Theme.color.text
        }
    }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.enabledLook) root.clicked()
    }
}
