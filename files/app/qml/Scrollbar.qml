import QtQuick

Item {
    id: root
    required property Item view
    property real topInset: 0
    readonly property real ch: view ? view.contentHeight : 0
    readonly property real vh: view ? view.height : 0
    readonly property bool needed: ch > vh + 1
    property bool awake: false
    width: 14
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.topMargin: topInset
    anchors.bottom: parent.bottom
    opacity: needed && (awake || drag.pressed || hover.hovered) ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { HoverAnim { entering: root.awake || drag.pressed || hover.hovered } }

    Connections {
        target: root.view
        function onContentYChanged() { root.awake = true; hide.restart(); }
    }
    Timer { id: hide; interval: 900; onTriggered: root.awake = false }
    HoverHandler { id: hover }

    readonly property real handleH: Math.max(36, vh * vh / Math.max(1, ch))
    readonly property real travel: Math.max(1, height - handleH)
    readonly property real maxY: Math.max(1, ch - vh)

    Rectangle {
        id: handle
        x: root.width - width - 3
        width: drag.pressed || hover.hovered ? 8 : 5
        height: root.handleH
        radius: width / 2
        y: root.view ? Math.max(0, Math.min(root.travel, root.view.contentY / root.maxY * root.travel)) : 0
        color: drag.pressed ? Theme.color.textDim : Theme.color.textFaint
        Behavior on width { HoverAnim { entering: true } }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        property real grab: 0
        onPressed: m => {
            if (m.y >= handle.y && m.y <= handle.y + handle.height) grab = m.y - handle.y;
            else { grab = handle.height / 2; move(m.y); }
        }
        onPositionChanged: m => { if (pressed) move(m.y); }
        function move(y) {
            const t = Math.max(0, Math.min(root.travel, y - grab));
            root.view.contentY = t / root.travel * root.maxY;
        }
    }
}
