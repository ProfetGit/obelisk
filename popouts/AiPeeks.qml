import QtQuick
import Quickshell.Widgets
import qs.theme
import qs.services

// Small previews of the pictures the assistant looked at. Click one to see it large.
Flow {
    id: root
    property var files: []
    spacing: 6
    Repeater {
        model: root.files
        ClippingRectangle {
            id: tile
            required property string modelData
            readonly property string url: "file://" + modelData.split("/").map(encodeURIComponent).join("/")
            width: 76
            height: 52
            radius: Theme.radius.md
            color: Theme.color.base
            border.width: 1
            border.color: tap.containsMouse ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
            Image { anchors.fill: parent; source: tile.url; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 200 }
            MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Ai.lightbox = { file: tile.modelData, caption: "Looked at while working", url: "" } }
        }
    }
}
