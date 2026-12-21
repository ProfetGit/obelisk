import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// YouTube videos as cards: thumbnail, play button, title, channel. A click opens it on YouTube.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v).slice(0, 4)
    spacing: 10
    function vid(item) {
        if (typeof item === "string") item = { url: item };
        for (const k of ["id", "url"]) {
            const v = String(item[k] ?? "");
            if (/^[A-Za-z0-9_-]{11}$/.test(v)) return v;
            const m = v.match(/(?:v=|youtu\.be\/|embed\/|shorts\/|live\/)([A-Za-z0-9_-]{11})(?![A-Za-z0-9_-])/);
            if (m) return m[1];
        }
        return "";
    }
    function open(url) { Ui.close(); Qt.openUrlExternally(url); }

    Repeater {
        model: root.items
        ClippingRectangle {
            id: card
            required property var modelData
            readonly property string id: root.vid(modelData)
            readonly property var found: Ai.rich["video:" + id] ?? null
            readonly property bool failed: found !== null && found.ok === false
            readonly property string url: "https://www.youtube.com/watch?v=" + id
            width: root.width
            height: failed ? 52 : picture.height + info.height
            radius: Theme.radius.lg
            color: over.hovered ? Theme.color.surface3 : Theme.color.surface2
            border.width: 1
            border.color: over.hovered ? Qt.alpha(Theme.color.accent, 0.55) : Theme.color.border
            Behavior on color { HoverColor { entering: over.hovered } }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.open(card.url) }

            // Thumbnail, 16:9
            Item {
                id: picture
                visible: !card.failed
                width: card.width
                height: Math.round(width * 9 / 16)
                clip: true
                Rectangle {
                    anchors.fill: parent
                    color: Theme.color.base
                    SequentialAnimation on opacity { running: !card.found && root.visible; loops: Animation.Infinite; NumberAnimation { to: 0.6; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
                }
                Image {
                    id: img
                    anchors.fill: parent
                    source: card.found?.file ? "file://" + card.found.file : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                    opacity: status === Image.Ready ? 1 : 0
                    scale: over.hovered ? 1.045 : 1
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.55; color: "transparent" }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.5) }
                    }
                }
                Rectangle {
                    id: playBtn
                    anchors.centerIn: parent
                    width: 54; height: 54; radius: 27
                    color: over.hovered ? "#e62117" : Qt.rgba(0, 0, 0, 0.62)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.22)
                    scale: over.hovered ? 1.08 : 1
                    Behavior on color { CAnim {} }
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } }
                    Icon { anchors.centerIn: parent; anchors.horizontalCenterOffset: 2; name: "play"; size: 22; color: "white" }
                }
            }
            Column {
                id: info
                visible: !card.failed
                y: picture.height
                width: card.width
                topPadding: 10
                bottomPadding: 12
                leftPadding: 14
                rightPadding: 14
                spacing: 3
                StyledText {
                    width: parent.width - 28
                    text: card.found?.title ?? "Loading video…"
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                    color: card.found ? Theme.color.text : Theme.color.textFaint
                }
                Row {
                    spacing: 7
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 14; height: 10; radius: 3; color: "#e62117"; Icon { anchors.centerIn: parent; name: "play"; size: 6; color: "white" } }
                    StyledText { text: (card.found?.author ? card.found.author + "  ·  " : "") + "Watch on YouTube"; textFormat: Text.PlainText; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
                }
            }
            Row {
                visible: card.failed
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "play"; size: 16; color: Theme.color.textFaint }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Couldn't load this video's details. Click to try it on YouTube."; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
            }
        }
    }
}
