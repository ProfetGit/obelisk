import QtQuick
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    // Nothing ever downloaded: no island at all. Once there's any history,
    // it stays (small) so hovering can always reach it.
    readonly property bool idle: Downloads.active.length === 0 && Downloads.justFinishedId === ""
    readonly property var current: Downloads.active[0] ?? null
    readonly property var finished: Downloads.justFinishedId !== "" ? Downloads.byId[Downloads.justFinishedId] ?? null : null
    kind: "downloads"
    shown: Downloads.hasAny
    padding: idle ? 6 : 8
    rightPadding: 12
    readonly property bool open: Ui.open === "downloads"
    lit: open || hover.hovered
    spacing: 8

    // Fixed widths so a changing percent/speed never nudges the island's size.
    TextMetrics { id: pctMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.md; font.features: { "tnum": 1 }; text: "100%" }
    TextMetrics { id: speedMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.md; font.features: { "tnum": 1 }; text: "999 MB/s" }
    TextMetrics { id: sizeMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.md; font.features: { "tnum": 1 }; text: "999 MB" }

    Timer { id: hoverClose; interval: 350; onTriggered: Ui.downloadsHoverIsland = false }
    Timer {
        id: hoverOpen
        interval: 160
        onTriggered: if (hover.hovered && (Ui.open === "" || Ui.open === "downloads")) Ui.openAt("downloads", root)
    }
    HoverHandler { id: hover }
    Connections {
        target: hover
        function onHoveredChanged() {
            Ui.downloadsHoverIsland = hover.hovered;
            if (hover.hovered) { if (Ui.open === "" || Ui.open === "downloads") hoverOpen.restart(); }
            else hoverOpen.stop();
        }
    }

    overlay: [
        // No hoverEnabled here: this lies over the row and would keep the pointer from its HoverHandler.
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.open && Ui.downloadsPinned) { Ui.close(); return; }
                Ui.downloadsPinned = true;
                Ui.openAt("downloads", root);
            }
        },
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.leftMargin: Theme.radius.md
            anchors.bottomMargin: 1
            height: 2
            radius: 1
            color: Theme.color.accent
            visible: root.current !== null
            width: root.current ? (root.width - Theme.radius.md * 2) * Downloads.progress(root.current) : 0
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }
    ]

    // Idle: just a quiet glyph + label.
    Row {
        visible: root.idle
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "download"; size: 15; color: hover.hovered ? Theme.color.text : Theme.color.textDim }
        FadeText { anchors.verticalCenter: parent.verticalCenter; value: "Downloads"; color: hover.hovered ? Theme.color.text : Theme.color.textDim }
    }

    // Just finished, nothing else running: a quick checkmark + name.
    Row {
        visible: !root.idle && root.current === null && root.finished !== null
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Icon { anchors.verticalCenter: parent.verticalCenter; name: root.finished && root.finished.state === "failed" ? "warning" : "check"; size: 15; color: root.finished && root.finished.state === "failed" ? Theme.color.danger : Theme.color.accent }
        FadeText {
            anchors.verticalCenter: parent.verticalCenter
            value: root.finished ? (root.finished.state === "failed" ? "Failed: " : "Done: ") + root.finished.filename : ""
            width: Math.min(implicitWidth, 220)
            elide: Text.ElideRight
        }
    }

    // Actively downloading.
    Row {
        visible: root.current !== null
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "download"; size: 15; color: Theme.color.accent }
        FadeText {
            anchors.verticalCenter: parent.verticalCenter
            value: root.current ? root.current.filename : ""
            width: Math.min(implicitWidth, 200)
            elide: Text.ElideRight
            font.weight: Font.Medium
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.current && root.current.state === "paused"
            text: "Paused"
            color: Theme.color.textDim
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.current && root.current.state !== "paused"
            // Some sites don't say how big the file is: show how much has arrived instead.
            readonly property bool sized: root.current !== null && root.current.total_bytes > 0
            width: Math.ceil((sized ? pctMetrics : sizeMetrics).advanceWidth)
            horizontalAlignment: Text.AlignRight
            text: !root.current ? "" : sized ? Math.round(Downloads.progress(root.current) * 100) + "%" : Downloads.receivedLabel(root.current)
            color: Theme.color.textDim
            font.features: { "tnum": 1 }
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.current && root.current.state !== "paused"
            width: Math.ceil(speedMetrics.advanceWidth)
            text: root.current ? Downloads.speedLabel(root.current.speed_bps) : ""
            color: Theme.color.textDim
            font.features: { "tnum": 1 }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            visible: Downloads.active.length > 1
            Rectangle {
                width: Math.max(18, moreText.implicitWidth + 8); height: 16; radius: Theme.radius.sm
                color: Theme.color.surface3
                StyledText { id: moreText; anchors.centerIn: parent; text: "+" + (Downloads.active.length - 1); font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
            }
        }
    }
}
