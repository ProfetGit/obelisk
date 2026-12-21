import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services
import qs.components

// Sounds: a play button and a waveform for each. Click the waveform to play.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v && v.path).slice(0, 8)
    spacing: 8

    Repeater {
        model: root.items
        Rectangle {
            id: card
            required property var modelData
            required property int index
            readonly property string path: String(modelData.path)
            readonly property var found: Ai.rich["audio:" + path] ?? null
            readonly property bool playing: player.running
            property real progress: 0
            width: root.width
            height: 68
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: playing ? Qt.alpha(Theme.color.accent, 0.45) : Theme.color.border

            function toggle() {
                if (player.running) { player.running = false; return; }
                if (!found?.ok) return;
                Ai.audioPlaying = found.path;
                progress = 0;
                player.running = true;
                sweep.restart();
            }
            Process {
                id: player
                command: ["pw-play", card.found?.path ?? ""]
                onExited: { sweep.stop(); card.progress = 0; }
            }
            NumberAnimation { id: sweep; target: card; property: "progress"; from: 0; to: 1; duration: Math.max(1, (card.found?.seconds ?? 1) * 1000) }
            // Starting another sound stops this one.
            Connections { target: Ai; function onAudioPlayingChanged() { if (Ai.audioPlaying !== card.found?.path) player.running = false; } }

            IconButton {
                id: button
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 40; iconSize: 17
                icon: card.playing ? "stopSquare" : "play"
                color: Theme.color.accent
                tooltip: card.playing ? "Stop" : "Play"
                onClicked: card.toggle()
            }
            StyledText {
                id: name
                x: 62
                y: 8
                width: parent.width - 120
                text: String(card.modelData.label || card.path.split("/").pop())
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font.weight: Font.DemiBold
                font.pixelSize: Theme.font.sm
            }
            StyledText {
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: 8
                text: !card.found ? "…" : card.found.ok === false ? "Can't play" : card.found.seconds.toFixed(1) + " s"
                color: Theme.color.textDim
                font.pixelSize: Theme.font.xs
            }
            Row {
                id: wave
                x: 62
                y: 30
                width: parent.width - 76
                height: 30
                readonly property var peaks: card.found?.peaks ?? []
                Repeater {
                    model: wave.peaks.length
                    Item {
                        required property int index
                        width: wave.width / wave.peaks.length
                        height: wave.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(1, parent.width - 2)
                            height: Math.max(2, wave.peaks[index] * wave.height)
                            radius: width / 2
                            color: card.playing && index / wave.peaks.length < card.progress ? Theme.color.accent : Theme.color.textFaint
                        }
                    }
                }
            }
            MouseArea { anchors.fill: wave; cursorShape: Qt.PointingHandCursor; onClicked: card.toggle() }
        }
    }
}
