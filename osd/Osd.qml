import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// Volume / microphone / output-device feedback: a pill low in the middle of the
// main screen that rises in, follows changes live, and sinks away after a pause.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool primary: modelData.name === Config.mainScreen

    screen: modelData
    anchors { bottom: true }
    implicitWidth: 360
    implicitHeight: 90
    margins.bottom: 96
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: primary && (shown || pill.opacity > 0.01)
    WlrLayershell.namespace: "obelisk-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    property bool shown: false
    property string kind: "volume"

    Connections {
        target: Audio
        function onOsd(k) {
            if (!win.primary || GameMode.sleeping) return;
            win.kind = k;
            win.shown = true;
            hide.restart();
        }
    }
    Connections {
        target: Media
        function onOsd() {
            if (!win.primary || GameMode.sleeping) return;
            win.kind = "media";
            win.shown = true;
            hide.restart();
        }
    }
    Timer { id: hide; interval: win.kind === "media" ? 2200 : 1400; onTriggered: win.shown = false }
    readonly property bool isMedia: kind === "media"

    readonly property bool isMic: kind === "mic"
    readonly property real level: isMic ? Audio.micVolume : Audio.volume
    readonly property bool muted: isMic ? Audio.micMuted : Audio.muted
    readonly property string glyph: isMic ? (muted ? "micOff" : "mic")
        : muted || level === 0 ? "volMute" : level < 0.4 ? "volLow" : "volHigh"

    Item {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        width: win.isMedia ? 340 : 300
        height: win.isMedia ? 56 : 52
        Behavior on width { Anim {} }
        opacity: win.shown ? 1 : 0
        transform: Translate { y: win.shown ? 0 : 12; Behavior on y { AnimInOut { entering: win.shown } } }
        Behavior on opacity { AnimInOut { entering: win.shown } }
        layer.enabled: opacity < 1
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.full
            color: Theme.color.surface
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.5)
                shadowBlur: 0.6
                shadowVerticalOffset: 4
                autoPaddingEnabled: true
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.full
            color: "transparent"
            border.width: 1
            border.color: Theme.color.border
        }

        // Now playing (media keys): cover, title, artist, play state.
        Row {
            visible: win.isMedia
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            ClippingRectangle {
                width: 38
                height: 38
                radius: Theme.radius.sm
                color: Theme.color.surface3
                Image {
                    anchors.fill: parent
                    source: Media.art
                    sourceSize: Qt.size(76, 76)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: pill.width - 38 - 12 - 8 - 56
                StyledText { width: parent.width; text: Media.title || "Nothing playing"; font.weight: Font.Medium; elide: Text.ElideRight }
                StyledText { width: parent.width; text: Media.artist; color: Theme.color.textDim; font.pixelSize: Theme.font.sm; elide: Text.ElideRight; visible: text !== "" }
            }
        }
        Icon {
            visible: win.isMedia
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            name: Media.playing ? "pause" : "play"
            size: 18
            color: Theme.color.text
        }

        Icon {
            id: glyph
            visible: !win.isMedia
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            name: win.glyph
            size: 20
            strokeWidth: 1.8
            color: win.muted ? Theme.color.textFaint : Theme.color.text
        }

        // Level bar (volume and mic) or device name (output switch).
        Item {
            visible: !win.isMedia
            anchors.left: glyph.right
            anchors.leftMargin: 14
            anchors.right: value.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            height: 30

            Rectangle {
                visible: win.kind !== "device"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: 3
                color: Theme.color.surface3
                Rectangle {
                    height: parent.height
                    radius: 3
                    width: parent.width * Math.min(1, win.muted ? 0 : win.level)
                    color: Theme.color.accent
                    Behavior on width { Anim { duration: Theme.anim.med } }
                }
            }
            StyledText {
                visible: win.kind === "device"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                text: Audio.label(Audio.sink)
                elide: Text.ElideRight
                font.weight: Font.Medium
            }
        }

        StyledText {
            id: value
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignRight
            visible: win.kind !== "device" && !win.isMedia
            text: win.muted ? "Off" : Math.round(win.level * 100) + "%"
            color: win.muted ? Theme.color.textFaint : Theme.color.text
            font.weight: Font.Medium
            font.features: { "tnum": 1 }
        }
    }
}
