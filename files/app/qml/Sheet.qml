import QtQuick
import QtQuick.Effects

Item {
    id: root
    property bool open: false
    property real cardWidth: 420
    property bool dismissible: true
    default property alias content: body.data
    readonly property real bodyHeight: body.implicitHeight
    signal dismissed()
    anchors.fill: parent
    z: 950
    visible: open || scrim.opacity > 0.01

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Theme.color.scrim
        opacity: root.open ? 1 : 0
        Behavior on opacity { AnimInOut { entering: root.open } }
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.open
        onClicked: if (root.dismissible) root.dismissed()
    }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(root.cardWidth, root.width - 48)
        height: body.implicitHeight + 40
        radius: Theme.radius.lg
        color: Theme.color.surface
        border.width: 1
        border.color: Theme.color.border
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.965
        Behavior on opacity { AnimInOut { entering: root.open } }
        Behavior on scale { AnimInOut { entering: root.open } }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.55)
            shadowBlur: 0.8
            shadowVerticalOffset: 8
            autoPaddingEnabled: true
        }
        MouseArea { anchors.fill: parent }
        Column {
            id: body
            x: 20
            y: 20
            width: parent.width - 40
            spacing: 14
        }
    }
}
