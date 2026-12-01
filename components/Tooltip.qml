import QtQuick
import Quickshell
import qs.theme

// Hover label under the parent item, shown in a small popup so it can leave the
// bar. Waits a moment before appearing; fades out gently.
Item {
    id: root
    property string text
    property bool show: false
    readonly property Item target: parent
    readonly property bool want: show && armed && text !== ""
    property bool armed: false

    onShowChanged: { if (show) delay.restart(); else { delay.stop(); armed = false; } }
    Timer { id: delay; interval: 450; onTriggered: root.armed = true }

    PopupWindow {
        anchor.item: root.target
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 8
        implicitWidth: pill.width
        implicitHeight: pill.height + 6
        color: "transparent"
        visible: root.want || pill.opacity > 0.01

        Rectangle {
            id: pill
            width: Math.min(360, label.implicitWidth + 20)
            height: label.implicitHeight + 12
            radius: Theme.radius.sm
            color: Theme.color.surface3
            border.width: 1
            border.color: Theme.color.border
            opacity: root.want ? 1 : 0
            y: root.want ? 0 : -3
            Behavior on opacity { AnimInOut { entering: root.want } }
            Behavior on y { AnimInOut { entering: root.want } }

            StyledText {
                id: label
                anchors.centerIn: parent
                width: Math.min(implicitWidth, 340)
                text: root.text
                wrapMode: Text.Wrap
                font.pixelSize: Theme.font.sm
            }
        }
    }
}
