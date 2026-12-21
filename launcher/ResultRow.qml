import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.components

Item {
    id: root
    required property var modelData
    required property int index
    property bool selected: false
    property bool armed: false
    signal hovered()
    signal clicked(bool alt)
    signal menuRequested(point at)

    height: 50

    Rectangle {
        id: tile
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 32
        height: 32
        radius: Theme.radius.sm
        color: root.modelData.kind === "calc" || root.modelData.kind === "ask" ? Theme.color.accentSoft : "transparent"

        Icon {
            visible: root.modelData.kind === "ask"
            anchors.centerIn: parent
            name: "obelisk"
            size: 24
            color: Theme.color.accent
        }

        Icon {
            visible: root.modelData.kind === "calc"
            anchors.centerIn: parent
            name: "equals"
            size: 18
            color: Theme.color.accent
        }
        Image {
            visible: ["app", "file", "setting", "system", "web"].indexOf(root.modelData.kind) >= 0
            anchors.centerIn: parent
            width: 32
            height: 32
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            property bool failed: false
            source: failed ? Quickshell.iconPath("application-x-executable")
                  : ["app", "file", "setting", "system", "web"].indexOf(root.modelData.kind) >= 0 ? root.modelData.icon : ""
            onStatusChanged: if (status === Image.Error) failed = true
        }
        ClippingRectangle {
            visible: root.modelData.kind === "game"
            anchors.centerIn: parent
            width: 30
            height: 30
            radius: 6
            color: Theme.color.surface3
            Image {
                width: 30
                height: 30
                sourceSize: Qt.size(60, 60)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                source: root.modelData.kind === "game" ? root.modelData.icon : ""
            }
        }
    }

    Column {
        anchors.left: tile.right
        anchors.leftMargin: 12
        anchors.right: hint.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        StyledText {
            width: parent.width
            text: root.modelData.name
            elide: Text.ElideRight
            font.pixelSize: root.modelData.kind === "calc" ? Theme.font.xl : Theme.font.md
            font.weight: Font.Medium
        }
        StyledText {
            visible: text !== ""
            width: parent.width
            text: root.armed ? root.modelData.confirm : root.modelData.sub
            color: root.armed ? Theme.color.danger : Theme.color.textFaint
            elide: Text.ElideMiddle
            font.pixelSize: Theme.font.sm
        }
    }

    StyledText {
        id: hint
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        opacity: root.selected ? 1 : 0
        Behavior on opacity { SnapAnim { entering: root.selected } }
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
        text: root.modelData.kind === "calc" ? "Enter to copy"
            : root.modelData.kind === "file" ? "Enter open  ·  Shift+Enter show"
            : root.modelData.kind === "web" ? "Opens your browser"
            : root.modelData.kind === "ask" ? "Enter to ask"
            : "Enter"
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: root.hovered()
        onClicked: m => {
            if (m.button === Qt.RightButton) { if (root.modelData.kind === "app") root.menuRequested(mapToItem(null, m.x, m.y)); }
            else root.clicked((m.modifiers & Qt.ShiftModifier) !== 0);
        }
    }
}
