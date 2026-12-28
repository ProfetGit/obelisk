import QtQuick
import qs.theme

// Tall pill slider with its glyph inside; the glyph is the mute button.
// Drag or click anywhere else, scroll to nudge by 5 %.
Item {
    id: root
    property string icon
    property real value: 0
    property bool dim: false
    signal moved(real value)
    signal iconClicked()

    implicitHeight: 34
    readonly property bool active: area.containsMouse || area.pressed
    property real shown: value
    Binding on shown { value: root.value; when: !area.pressed }
    Behavior on shown { enabled: !area.pressed; Anim {} }
    readonly property real clamped: Math.max(0, Math.min(1, shown))

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.active ? Theme.color.hover : Theme.color.surface3
        Behavior on color { HoverColor { entering: root.active } }
    }
    Rectangle {
        height: parent.height
        radius: height / 2
        width: height + (parent.width - height) * root.clamped
        color: root.dim ? Theme.color.textFaint : Theme.color.accent
        Behavior on color { CAnim {} }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function set(x) {
            const v = Math.max(0, Math.min(1, (x - height / 2) / (width - height)));
            root.shown = v;
            root.moved(v);
        }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
        onWheel: w => { if (w.angleDelta.y !== 0) root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05)))); }
    }

    Item {
        width: parent.height
        height: parent.height
        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.14)
            opacity: muteArea.containsMouse ? 1 : 0
            Behavior on opacity { HoverAnim { entering: muteArea.containsMouse } }
        }
        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 17
            strokeWidth: 1.9
            color: Theme.color.accentText
            scale: muteArea.pressed ? 0.86 : 1
            Behavior on scale { Anim { duration: Theme.anim.fast } }
        }
        MouseArea {
            id: muteArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.iconClicked()
            onWheel: w => { if (w.angleDelta.y !== 0) root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05)))); }
        }
    }
}
