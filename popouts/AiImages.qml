import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// Pictures in an answer: one big, several in a grid. Click to see it large.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v && (v.url || v.path)).slice(0, 12)
    spacing: 8
    readonly property bool single: items.length === 1
    readonly property int cols: items.length >= 5 ? 3 : 2

    Flow {
        width: root.width
        spacing: 8
        Repeater {
            model: root.items
            Item {
                id: cell
                required property var modelData
                readonly property var found: Ai.rich["image:" + String(modelData.url || modelData.path)] ?? null
                readonly property bool failed: found !== null && found.ok === false
                readonly property real ratio: pic.status === Image.Ready && pic.implicitHeight > 0 ? pic.implicitWidth / pic.implicitHeight : 1.5
                width: root.single ? root.width : (root.width - 8 * (root.cols - 1)) / root.cols
                height: root.single ? Math.max(120, Math.min(360, Math.round(width / ratio))) + capH : Math.round(width * 0.72) + capH
                readonly property int capH: caption.visible ? caption.implicitHeight + 6 : 0

                ClippingRectangle {
                    id: frame
                    width: parent.width
                    height: parent.height - cell.capH
                    radius: Theme.radius.lg
                    color: Theme.color.base
                    border.width: 1
                    border.color: Theme.color.border
                    Rectangle {
                        anchors.fill: parent
                        visible: pic.status !== Image.Ready
                        color: Theme.color.base
                        Icon { anchors.centerIn: parent; name: cell.failed ? "warning" : "image"; size: 24; color: Theme.color.textFaint }
                        SequentialAnimation on opacity { running: !cell.found && root.visible; loops: Animation.Infinite; NumberAnimation { to: 0.55; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
                    }
                    Image {
                        id: pic
                        anchors.fill: parent
                        source: cell.found?.file ? "file://" + cell.found.file : ""
                        fillMode: root.single ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        smooth: true
                        opacity: status === Image.Ready ? 1 : 0
                        scale: over.hovered && !root.single ? 1.04 : 1
                        Behavior on opacity { NumberAnimation { duration: 260 } }
                        Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                        width: 28; height: 28; radius: 14
                        color: Qt.rgba(0, 0, 0, 0.6)
                        opacity: over.hovered && pic.status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                        Icon { anchors.centerIn: parent; name: "expand"; size: 14; color: "white" }
                    }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: if (cell.found?.file) Ai.lightbox = { file: cell.found.file, caption: String(cell.modelData.caption ?? ""), url: String(cell.modelData.url ?? "") } }
                }
                StyledText {
                    id: caption
                    visible: String(cell.modelData.caption ?? "") !== ""
                    y: frame.height + 6
                    width: parent.width
                    text: String(cell.modelData.caption ?? "")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textDim
                }
            }
        }
    }
}
