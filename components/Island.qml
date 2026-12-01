import QtQuick
import qs.theme

// A floating pill. Width follows its content with a calm glide.
Rectangle {
    id: root
    default property alias content: row.data
    property alias overlay: overlayLayer.data
    property alias spacing: row.spacing
    property real padding: Theme.space.sm
    property real rightPadding: padding
    property bool shown: true

    implicitHeight: 34
    implicitWidth: shown ? row.implicitWidth + padding + rightPadding : 0
    width: implicitWidth
    height: implicitHeight
    radius: Theme.radius.md
    color: Theme.color.surface
    border.width: 1
    border.color: Theme.color.border
    clip: true
    opacity: shown ? 1 : 0
    visible: opacity > 0 || shown

    Behavior on implicitWidth { Anim { duration: Theme.anim.slow } }
    Behavior on opacity { Anim {} }

    Item {
        id: overlayLayer
        anchors.fill: parent
        z: 1
    }

    Row {
        id: row
        x: root.padding
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.space.sm
    }
}
