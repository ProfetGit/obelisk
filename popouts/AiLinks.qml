import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// Page previews: picture, title, summary, site. Click to open.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v && String(v.url).startsWith("https://")).slice(0, 8)
    spacing: 8
    function open(url) { Ui.close(); Qt.openUrlExternally(url); }
    function host(url) { return url.replace(/^https:\/\/(www\.)?/, "").split("/")[0]; }

    Repeater {
        model: root.items
        Rectangle {
            id: card
            required property var modelData
            readonly property string url: String(modelData.url)
            readonly property var found: Ai.rich["link:" + url] ?? null
            readonly property string title: found?.title || String(modelData.title ?? "") || root.host(url)
            width: root.width
            height: Math.max(84, text.implicitHeight + 24)
            radius: Theme.radius.lg
            color: over.hovered ? Theme.color.surface3 : Theme.color.surface2
            border.width: 1
            border.color: over.hovered ? Qt.alpha(Theme.color.accent, 0.55) : Theme.color.border
            Behavior on color { HoverColor { entering: over.hovered } }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.open(card.url) }
            ClippingRectangle {
                id: thumb
                visible: !!card.found?.file
                x: 10; y: 10
                width: 88; height: parent.height - 20
                radius: Theme.radius.md
                color: Theme.color.base
                Image { anchors.fill: parent; source: card.found?.file ? "file://" + card.found.file : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; smooth: true }
            }
            Column {
                id: text
                x: thumb.visible ? 110 : 14
                y: 12
                width: parent.width - x - 14
                spacing: 3
                Row {
                    spacing: 6
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "link"; size: 11; color: Theme.color.textFaint }
                    StyledText { width: Math.min(implicitWidth, text.width - 20); text: card.found?.site || root.host(card.url); textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: Theme.font.xs; color: Theme.color.textFaint }
                }
                StyledText { width: parent.width; text: card.title; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; font.weight: Font.DemiBold }
                StyledText { visible: !!card.found?.desc; width: parent.width; text: card.found?.desc ?? ""; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
            }
        }
    }
}
