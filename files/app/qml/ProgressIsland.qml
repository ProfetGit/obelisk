import QtQuick
import QtQuick.Effects

Item {
    id: root
    required property var ops
    property bool want: false
    width: 300
    height: card.height
    visible: card.opacity > 0.01

    Connections {
        target: root.ops
        function onBusyChanged() {
            if (root.ops.busy) delay.restart(); else { delay.stop(); root.want = false; }
        }
    }
    Timer { id: delay; interval: 280; onTriggered: root.want = root.ops.busy }

    Rectangle {
        id: card
        width: parent.width
        height: col.height + 28
        radius: Theme.radius.md
        gradient: Gradient {
            GradientStop { position: 0; color: "#1d1d21" }
            GradientStop { position: 1; color: "#161619" }
        }
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)
        opacity: root.want ? 1 : 0
        y: root.want ? 0 : 10
        Behavior on opacity { AnimInOut { entering: root.want } }
        Behavior on y { AnimInOut { entering: root.want } }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.55)
            shadowBlur: 0.8
            shadowVerticalOffset: 5
            autoPaddingEnabled: true
        }
        Column {
            id: col
            x: 16
            y: 14
            width: parent.width - 32
            spacing: 8
            Row {
                width: parent.width
                StyledText {
                    width: parent.width - 70
                    text: root.ops.title + (root.ops.detail !== "" ? "  ·  " + root.ops.detail : "")
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                StyledText {
                    width: 70
                    horizontalAlignment: Text.AlignRight
                    text: root.ops.speed
                    color: Theme.color.textDim
                    font.pixelSize: Theme.font.sm
                }
            }
            StyledText {
                width: parent.width
                text: root.ops.current
                elide: Text.ElideMiddle
                color: Theme.color.textDim
                font.pixelSize: Theme.font.sm
            }
            Rectangle {
                width: parent.width
                height: 5
                radius: 2.5
                color: Theme.color.surface3
                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    width: Math.max(height, parent.width * root.ops.progress)
                    color: Theme.color.accent
                    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
            Item {
                width: parent.width
                height: 28
                Button {
                    anchors.right: parent.right
                    text: "Cancel"
                    implicitHeight: 28
                    implicitWidth: 72
                    onClicked: root.ops.cancel()
                }
            }
        }
    }
}
