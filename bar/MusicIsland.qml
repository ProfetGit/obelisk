import QtQuick
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    shown: Media.present && Config.settings.islandMusic
    padding: 5
    rightPadding: controls.implicitWidth > 0 ? 4 : 12
    spacing: 9

    property bool compact: false
    property bool hovered: false
    Timer { id: collapse; interval: 450; onTriggered: root.hovered = false }
    Connections {
        target: hover
        function onHoveredChanged() {
            if (hover.hovered) { collapse.stop(); root.hovered = true; }
            else collapse.restart();
        }
    }

    HoverHandler { id: hover }

    overlay: Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: Theme.radius.md
        anchors.bottomMargin: 1
        height: 2
        radius: 1
        color: Theme.color.accent
        opacity: Media.playing ? 0.9 : 0.35
        width: (root.width - Theme.radius.md * 2) * Media.progress
        Behavior on width { NumberAnimation { duration: 1000; easing.type: Easing.Linear } }
        Behavior on opacity { Anim {} }
    }

    ClippingRectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        radius: Theme.radius.sm
        color: Theme.color.surface3

        Icon {
            anchors.centerIn: parent
            name: "music"
            size: 13
            color: Theme.color.textDim
            visible: art.status !== Image.Ready
        }
        Image {
            id: art
            anchors.fill: parent
            source: Media.art
            sourceSize: Qt.size(48, 48)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { Anim {} }
        }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Item {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: label.width
            implicitHeight: label.height

            FadeText {
                id: label
                value: Media.artist && !root.compact ? Media.title + "  ·  " + Media.artist : Media.title
                font.weight: Font.Medium
                width: Math.min(implicitWidth, root.compact ? 200 : 340)
                elide: Text.ElideRight
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.raise()
            }
        }

        Item {
            id: controls
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            height: 26
            implicitWidth: root.hovered ? buttons.implicitWidth + 6 : (Media.playing ? 0 : pauseHint.width + 6)

            Row {
                id: buttons
                anchors.right: parent.right
                spacing: 0
                opacity: root.hovered ? 1 : 0
                Behavior on opacity { Anim {} }
                IconButton { icon: "previous"; iconSize: 13; onClicked: Media.previous() }
                IconButton { icon: Media.playing ? "pause" : "play"; iconSize: 14; onClicked: Media.toggle() }
                IconButton { icon: "next"; iconSize: 13; onClicked: Media.next() }
            }

            Icon {
                id: pauseHint
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 4
                name: "pause"
                size: 12
                color: Theme.color.textFaint
                width: 18
                opacity: !root.hovered && !Media.playing ? 1 : 0
                Behavior on opacity { Anim {} }
            }
        }
    }
}
