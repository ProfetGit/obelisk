import QtQuick
import QtQuick.Effects
import qs.theme
import qs.services

// A floating pill lifted off the wallpaper: soft shadow, faint top light,
// hairline edge. Width follows its content with a calm glide.
Item {
    id: root
    default property alias content: row.data
    property alias overlay: overlayLayer.data
    property alias spacing: row.spacing
    property real padding: Theme.space.sm
    property real rightPadding: padding
    property bool shown: true
    // Whole island reacts (hovered or its pop-up open).
    property bool lit: false
    // Docked: the bar is a solid strip, islands drop their float (shadow, edge) and
    // stay as faint plates so the groups still read.
    property bool flat: false
    // Which piece of the bar this is; right-click an empty spot to customise it.
    property string kind: ""

    implicitHeight: Theme.bar.island
    implicitWidth: shown ? row.implicitWidth + padding + rightPadding : 0
    width: implicitWidth
    height: implicitHeight
    opacity: shown ? 1 : 0
    visible: opacity > 0 || shown

    Behavior on implicitWidth { Anim { duration: Theme.anim.slow } }
    Behavior on opacity { Anim {} }

    RectangularShadow {
        anchors.fill: bg
        opacity: root.flat ? 0 : 1
        Behavior on opacity { Anim { duration: Theme.anim.slow } }
        offset.y: 3
        blur: 14
        spread: -2
        radius: bg.radius
        color: Qt.rgba(0, 0, 0, 0.5)
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.md
        color: Theme.color.islandFlat
        opacity: root.flat ? 1 : 0
        Behavior on opacity { Anim { duration: Theme.anim.slow } }
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Theme.radius.md
        opacity: root.flat ? 0 : 1
        Behavior on opacity { Anim { duration: Theme.anim.slow } }
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.color.islandTop }
            GradientStop { position: 1; color: Theme.color.islandBottom }
        }
        border.width: 1
        border.color: root.lit ? Theme.color.islandEdgeLit : Theme.color.islandEdge
        Behavior on border.color { HoverColor { entering: root.lit } }
    }

    // Lifts the whole island a touch while lit.
    Rectangle {
        anchors.fill: bg
        radius: bg.radius
        color: Qt.rgba(1, 1, 1, 0.035)
        opacity: root.lit ? 1 : 0
        Behavior on opacity { HoverAnim { entering: root.lit } }
    }

    // Faint light on the top edge.
    Rectangle {
        opacity: root.flat ? 0 : 1
        Behavior on opacity { Anim { duration: Theme.anim.slow } }
        x: bg.radius
        y: 1
        width: Math.max(0, parent.width - bg.radius * 2)
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.07) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.kind !== ""
        acceptedButtons: Qt.RightButton
        onClicked: BarLayout.customize(root.kind)
    }

    Item {
        id: clipper
        anchors.fill: parent
        clip: true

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
}
