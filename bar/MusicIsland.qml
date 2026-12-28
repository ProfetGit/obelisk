import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    // Nothing playing: a quiet "Play music" island that starts Cadence.
    readonly property bool idle: !Media.present
    readonly property bool hasCadence: DesktopEntries.byId("cadence") !== null
    kind: "music"
    shown: Media.present || hasCadence
    padding: idle ? 6 : 5
    rightPadding: idle ? 12 : root.hovered ? 4 : 12
    readonly property bool open: Ui.open === "music"
    lit: (idle && idleMouse.containsMouse) || open
    spacing: 9

    property bool compact: false
    property bool hovered: false
    // Scrolling over the island sets the player's volume; the artist spot shows it.
    property bool showVolume: false
    Timer { id: volumeFlash; interval: 1200; onTriggered: root.showVolume = false }
    Timer { id: collapse; interval: 450; onTriggered: root.hovered = false }
    Timer {
        id: hoverOpen
        interval: 160
        onTriggered: if (hover.hovered && !root.idle && (Ui.open === "" || Ui.open === "music")) Ui.openAt("music", root)
    }
    Connections {
        target: hover
        function onHoveredChanged() {
            Ui.musicHoverIsland = hover.hovered;
            if (hover.hovered) {
                collapse.stop();
                root.hovered = true;
                if (!root.idle && (Ui.open === "" || Ui.open === "music")) hoverOpen.restart();
            } else {
                hoverOpen.stop();
                collapse.restart();
            }
        }
    }

    HoverHandler { id: hover }

    overlay: [
        // Handlers, not a MouseArea: one laid over the title would force the arrow pointer.
        TapHandler {
            enabled: !root.idle
            acceptedButtons: Qt.MiddleButton
            onTapped: Media.toggle()
        },
        WheelHandler {
            enabled: !root.idle
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                if (w.angleDelta.y === 0) return;
                Media.setVolume(Media.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                root.showVolume = true;
                volumeFlash.restart();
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
            visible: !root.idle
            opacity: Media.playing ? 0.9 : 0.35
            width: (root.width - Theme.radius.md * 2) * Media.progress
            Behavior on width { NumberAnimation { duration: 1000; easing.type: Easing.Linear } }
            Behavior on opacity { Anim {} }
        },
        // Idle: click starts listening, right-click opens Cadence.
        MouseArea {
            id: idleMouse
            anchors.fill: parent
            enabled: root.idle
            visible: root.idle
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: m => { if (m.button === Qt.RightButton) Media.openCadence(); else Media.startListening(); }
            Tooltip { text: "Click to play your last queue  ·  Right-click opens Cadence"; show: idleMouse.containsMouse && !Media.starting }
        }
    ]

    Row {
        id: idleRow
        visible: root.idle
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 22
            IconImage {
                id: cadenceIcon
                anchors.centerIn: parent
                implicitSize: 18
                source: Quickshell.iconPath("cadence", "audio-x-generic")
                scale: idleMouse.pressed ? 0.86 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }
                SequentialAnimation on opacity {
                    running: Media.starting
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) cadenceIcon.opacity = 1
                    NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                }
            }
        }
        FadeText {
            anchors.verticalCenter: parent.verticalCenter
            value: Media.starting ? "Starting Cadence…" : "Play music"
            font.weight: Font.Medium
            color: idleMouse.containsMouse ? Theme.color.text : Theme.color.textDim
        }
    }

    ClippingRectangle {
        visible: !root.idle
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        radius: Theme.radius.sm + 1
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
        visible: !root.idle
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Item {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: words.implicitWidth
            implicitHeight: words.implicitHeight

            Row {
                id: words
                spacing: 7
                FadeText {
                    id: label
                    value: Media.title
                    font.weight: Font.DemiBold
                    width: Math.min(implicitWidth, root.compact ? 200 : 240)
                    elide: Text.ElideRight
                }
                FadeText {
                    visible: !root.compact && value !== ""
                    value: root.showVolume ? "Volume " + Math.round(Media.volume * 100) + "%" : Media.artist
                    color: root.showVolume ? Theme.color.accent : Theme.color.textDim
                    font.features: { "tnum": 1 }
                    width: Math.min(implicitWidth, 160)
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    if (m.button === Qt.RightButton) { Media.raise(); return; }
                    if (root.open && Ui.musicPinned) { Ui.close(); }
                    else { Ui.musicPinned = true; Ui.openAt("music", root); }
                }
            }
        }

        // Little equaliser while playing; the transport slides in on hover.
        Item {
            id: controls
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            height: 26
            implicitWidth: root.hovered ? buttons.implicitWidth + 6 : 24

            Row {
                id: buttons
                anchors.right: parent.right
                spacing: 0
                opacity: root.hovered ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { Anim {} }
                IconButton { icon: "previous"; iconSize: 13; onClicked: Media.previous() }
                IconButton { icon: Media.playing ? "pause" : "play"; iconSize: 14; onClicked: Media.toggle() }
                IconButton { icon: "next"; iconSize: 13; onClicked: Media.next() }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 1
                y: 7
                height: 12
                spacing: 2
                opacity: root.hovered ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { Anim {} }
                Repeater {
                    model: [420, 310, 520, 370]
                    Item {
                        required property int modelData
                        width: 2.5
                        height: 12
                        Rectangle {
                            id: bar
                            property real level: 0.25
                            anchors.bottom: parent.bottom
                            width: parent.width
                            radius: 1.25
                            height: Math.max(2.5, parent.height * (Media.playing ? level : 0.22))
                            color: Media.playing ? Theme.color.accent : Theme.color.textFaint
                            Behavior on color { CAnim {} }
                            SequentialAnimation on level {
                                running: Media.playing && !root.hovered && !root.idle && !GameMode.sleeping
                                loops: Animation.Infinite
                                NumberAnimation { to: 1; duration: modelData; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0.2; duration: modelData * 1.15; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0.7; duration: modelData * 0.8; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0.3; duration: modelData; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
        }
    }
}
