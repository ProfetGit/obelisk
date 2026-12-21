import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// Files and folders on this computer, with buttons to open them.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v && v.path).slice(0, 10)
    spacing: 8
    function size(b) { return b < 1024 ? b + " B" : b < 1048576 ? (b / 1024).toFixed(0) + " KB" : b < 1073741824 ? (b / 1048576).toFixed(1) + " MB" : (b / 1073741824).toFixed(1) + " GB"; }
    function short(p) { return p.replace(/^\/home\/[^/]+/, "~"); }

    Repeater {
        model: root.items
        Rectangle {
            id: card
            required property var modelData
            readonly property var found: Ai.rich["file:" + String(modelData.path)] ?? null
            readonly property bool gone: found !== null && found.ok === false
            width: root.width
            height: 68
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Theme.color.border
            ClippingRectangle {
                x: 10; y: 10; width: 48; height: 48
                radius: Theme.radius.md
                color: Theme.color.base
                Icon { visible: !card.found?.file; anchors.centerIn: parent; name: card.found?.isdir ? "folder" : "file"; size: 22; color: Theme.color.textDim }
                Image { anchors.fill: parent; source: card.found?.file ? "file://" + card.found.file : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
            }
            Column {
                x: 70
                width: parent.width - 70 - actions.width - 20
                anchors.verticalCenter: parent.verticalCenter
                StyledText { width: parent.width; text: card.found?.name ?? String(card.modelData.path).split("/").pop(); textFormat: Text.PlainText; elide: Text.ElideMiddle; font.weight: Font.DemiBold }
                StyledText {
                    width: parent.width
                    text: card.gone ? "Not found on this computer" : card.found ? root.short(card.found.dir) + (card.found.isdir ? "" : "  ·  " + root.size(card.found.size)) : "Looking…"
                    textFormat: Text.PlainText; elide: Text.ElideMiddle
                    font.pixelSize: Theme.font.sm; color: Theme.color.textDim
                }
            }
            Row {
                id: actions
                visible: card.found?.ok === true
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                IconButton { size: 32; icon: "open"; iconSize: 15; color: Theme.color.textDim; tooltip: "Open"; onClicked: { Ui.close(); Quickshell.execDetached(["xdg-open", card.found.path]); } }
                IconButton { size: 32; icon: "folder"; iconSize: 15; color: Theme.color.textDim; tooltip: "Show in folder"; onClicked: { Ui.close(); Quickshell.execDetached(["obelisk-files", "--select", card.found.path]); } }
            }
        }
    }
}
