import QtQuick

Item {
    id: root
    property string text
    property bool show: false
    property bool armed: false
    readonly property bool want: show && armed && text !== ""
    onShowChanged: { if (show) delay.restart(); else { delay.stop(); armed = false; } }
    Timer { id: delay; interval: 500; onTriggered: root.armed = true }

    Rectangle {
        id: pill
        parent: root.Window.contentItem
        z: 1000
        visible: opacity > 0.01
        opacity: root.want ? 1 : 0
        width: label.implicitWidth + 18
        height: label.implicitHeight + 10
        radius: Theme.radius.sm
        color: Theme.color.surface3
        border.width: 1
        border.color: Theme.color.border
        Behavior on opacity { AnimInOut { entering: root.want } }
        function place() {
            if (!root.parent || !root.Window.contentItem) return;
            const p = root.parent.mapToItem(root.Window.contentItem, root.parent.width / 2, root.parent.height);
            x = Math.max(6, Math.min(root.Window.contentItem.width - width - 6, p.x - width / 2));
            y = p.y + 8;
        }
        Connections { target: root; function onWantChanged() { if (root.want) pill.place(); } }
        StyledText {
            id: label
            anchors.centerIn: parent
            text: root.text
            font.pixelSize: Theme.font.sm
        }
    }
}
