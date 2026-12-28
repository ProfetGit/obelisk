import QtQuick
import Quickshell
import qs.theme

// Hover label under the parent item. Waits a moment before appearing; fades out
// gently. In the bar it is a small popup of its own so it can leave the strip;
// in a panel or window it is drawn inside, so it always stays next to its button.
Item {
    id: root
    property string text
    property bool show: false
    // A press puts the label away until the pointer has left and come back.
    property bool pressed: false
    readonly property Item target: parent
    readonly property bool want: show && armed && text !== ""
    property bool armed: false
    readonly property Item scene: QsWindow.contentItem
    readonly property bool inside: scene !== null && scene.height > 200

    onShowChanged: { if (show && !pressed) delay.restart(); else { delay.stop(); armed = false; } }
    onPressedChanged: if (pressed) { delay.stop(); armed = false; }
    Timer {
        id: delay
        interval: 450
        onTriggered: {
            if (root.inside) insideLoader.place();
            root.armed = true;
        }
    }

    Loader {
        id: insideLoader
        active: false
        property point at: Qt.point(0, 0)
        property real above: 0
        function place() {
            active = true;
            at = root.target.mapToItem(root.scene, root.target.width / 2, root.target.height);
            above = root.target.mapToItem(root.scene, 0, 0).y;
        }
        onLoaded: item.parent = root.scene
        sourceComponent: TooltipLabel {
            text: root.text
            want: root.want
            readonly property bool flip: insideLoader.at.y + 8 + height > (root.scene?.height ?? 0) - 8
            z: 1000
            visible: opacity > 0.01
            x: Math.round(Math.max(8, Math.min((root.scene?.width ?? 0) - width - 8, insideLoader.at.x - width / 2)))
            y: Math.round(flip ? insideLoader.above - 8 - height : insideLoader.at.y + 8)
        }
    }

    PopupWindow {
        anchor.item: root.target
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 8
        implicitWidth: pill.width
        implicitHeight: pill.height + 6
        color: "transparent"
        visible: !root.inside && (root.want || pill.opacity > 0.01)

        TooltipLabel {
            id: pill
            text: root.text
            want: root.want
            y: root.want ? 0 : -3
            Behavior on y { AnimInOut { entering: root.want } }
        }
    }
}
