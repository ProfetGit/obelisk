import QtQuick

Item {
    id: root
    property real value: 0
    signal moved(real value)
    implicitHeight: 24
    readonly property bool active: area.containsMouse || area.pressed
    property real shown: value
    Binding on shown { value: root.value; when: !area.pressed }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 5
        radius: 2.5
        color: Theme.color.surface3
        Rectangle {
            height: parent.height
            radius: parent.radius
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, root.shown)))
            color: Theme.color.accent
        }
    }
    Rectangle {
        width: 14
        height: 14
        radius: 7
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(1, root.shown)) * (root.width - width)
        color: Theme.color.text
        scale: root.active ? 1 : 0.6
        opacity: root.active ? 1 : 0.85
        Behavior on scale { HoverAnim { entering: root.active } }
        Behavior on opacity { HoverAnim { entering: root.active } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function set(x) {
            const v = Math.max(0, Math.min(1, x / width));
            root.shown = v;
            root.moved(v);
        }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
    }
}
