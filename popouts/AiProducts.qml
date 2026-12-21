import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// Things to buy, as cards: picture, price, shop. Click one to open its page.
Column {
    id: root
    property var items: []
    signal ask(string name)
    spacing: 8

    function open(url) { if (url.startsWith("https://")) { Ui.close(); Qt.openUrlExternally(url); } }
    function host(url) { return url.replace(/^https:\/\/(www\.)?/, "").split("/")[0]; }

    Repeater {
        model: root.items
        Rectangle {
            id: card
            required property var modelData
            readonly property string url: String(modelData.url)
            readonly property var found: Ai.thumbs[url] ?? null
            readonly property string live: found?.price ?? ""
            readonly property string price: live || String(modelData.price ?? "")
            width: root.width
            height: Math.max(116, info.implicitHeight + 24)
            radius: Theme.radius.lg
            color: over.hovered ? Theme.color.surface3 : Theme.color.surface2
            border.width: 1
            border.color: over.hovered ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
            Behavior on color { HoverColor { entering: over.hovered } }
            HoverHandler { id: over }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.open(card.url) }

            ClippingRectangle {
                id: frame
                x: 10
                y: 10
                width: 96
                height: 96
                radius: Theme.radius.md
                color: picture.status === Image.Ready ? "white" : Theme.color.base
                Icon {
                    visible: picture.status !== Image.Ready
                    anchors.centerIn: parent
                    name: "image"
                    size: 26
                    color: Theme.color.textFaint
                    opacity: card.found ? 0.7 : 0.35
                }
                Image {
                    id: picture
                    anchors.fill: parent
                    anchors.margins: 4
                    source: card.found?.file ? "file://" + card.found.file : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
            }

            Column {
                id: info
                anchors.left: frame.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 12
                y: 11
                spacing: 4
                Rectangle {
                    visible: !!card.modelData.badge
                    width: badge.implicitWidth + 16
                    height: 19
                    radius: 10
                    color: Theme.color.accentSoft
                    Text { id: badge; anchors.centerIn: parent; text: String(card.modelData.badge ?? ""); textFormat: Text.PlainText; color: Theme.color.accent; font.family: Theme.font.family; font.pixelSize: 11; font.weight: Font.DemiBold; renderType: Text.NativeRendering }
                }
                StyledText {
                    width: parent.width
                    text: String(card.modelData.name)
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    lineHeight: 1.15
                    font.weight: Font.DemiBold
                }
                StyledText {
                    visible: !!card.modelData.note
                    width: parent.width
                    text: String(card.modelData.note ?? "")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    lineHeight: 1.2
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textDim
                }
                Item {
                    width: parent.width
                    height: 30
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - buttons.width - 8
                        StyledText { width: parent.width; text: card.price || "See price"; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 17; font.weight: Font.Bold }
                        StyledText {
                            width: parent.width
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font.pixelSize: 10
                            color: Theme.color.textFaint
                            text: (card.modelData.shop || root.host(card.url)) + (card.live ? " · live price" : card.price ? " · check price" : "")
                        }
                    }
                    Row {
                        id: buttons
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        IconButton { size: 28; icon: "obelisk"; iconSize: 17; color: Theme.color.textDim; tooltip: "Ask about this one"; onClicked: root.ask(String(card.modelData.name)) }
                        IconButton { size: 28; icon: "link"; iconSize: 13; color: Theme.color.textDim; tooltip: "Copy the address (" + root.host(card.url) + ")"; onClicked: Quickshell.execDetached(["wl-copy", "--", card.url]) }
                        Chip { height: 28; label: "View"; icon: "open"; on: true; onClicked: root.open(card.url) }
                    }
                }
            }
        }
    }
}
