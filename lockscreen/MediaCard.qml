import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.mpris as Mpris

// Now playing: cover, title, artist, previous / play-pause / next.
Item {
    id: root
    property color accent: "#9aa0ad"
    signal used()

    readonly property bool present: rep.count > 0 && (rep.itemAt(0)?.hasTrack ?? false)
    implicitWidth: 420
    implicitHeight: 76

    Repeater {
        id: rep
        model: Mpris.MultiplexerModel {}

        Rectangle {
            id: card
            required property var model
            readonly property bool hasTrack: (model.track ?? "").length > 0
            readonly property bool playing: model.playbackStatus === Mpris.PlaybackStatus.Playing
            width: root.width
            height: root.height
            radius: 18
            color: Qt.rgba(0.086, 0.086, 0.098, 0.86)   // #161619
            border.color: "#2b2b31"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 52
                    Layout.preferredHeight: 52
                    radius: 10
                    color: "#24242a"
                    clip: true
                    Glyph {
                        anchors.centerIn: parent
                        name: "music"
                        size: 22
                        color: "#62626a"
                        visible: art.status !== Image.Ready
                    }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: card.model.artUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 104
                        sourceSize.height: 104
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: card.model.track ?? ""
                        color: "#e7e7ea"
                        font.family: "Inter"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.model.artist || card.model.identity || ""
                        color: "#a0a0a8"
                        font.family: "Inter"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                MediaButton {
                    glyph: "previous"
                    enabled: card.model.canGoPrevious ?? false
                    onClicked: { root.used(); card.model.container.Previous(); }
                }
                MediaButton {
                    glyph: card.playing ? "pause" : "play"
                    big: true
                    accent: root.accent
                    enabled: card.model.canControl ?? false
                    onClicked: { root.used(); card.model.container.PlayPause(); }
                }
                MediaButton {
                    glyph: "next"
                    enabled: card.model.canGoNext ?? false
                    onClicked: { root.used(); card.model.container.Next(); }
                }
            }
        }
    }
}
