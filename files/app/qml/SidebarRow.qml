import QtQuick

Item {
    id: root
    property string kind: "place"
    property string label
    property string path
    property string glyph: "folder"
    property real usage: 0
    property bool eject: false
    property int count: 0
    property bool active: false
    property bool dropHover: false
    signal clicked()
    signal middleClicked()
    signal contextRequested(real x, real y)
    signal ejectRequested()

    readonly property bool isDrive: kind === "drive"
    width: parent ? parent.width : 220
    height: isDrive ? 42 : 32
    readonly property bool hovered: mouse.containsMouse

    Rectangle {
        x: 8
        width: parent.width - 16
        height: 32
        radius: Theme.radius.sm
        color: Theme.color.hover
        opacity: root.hovered && !root.active || root.dropHover ? 1 : 0
        Behavior on opacity { HoverAnim { entering: root.hovered || root.dropHover } }
    }
    Rectangle {
        x: 8
        width: parent.width - 16
        height: 32
        radius: Theme.radius.sm
        color: "transparent"
        border.width: 1
        border.color: Theme.color.accent
        opacity: root.dropHover ? 1 : 0
        Behavior on opacity { HoverAnim { entering: root.dropHover } }
    }
    Icon {
        x: 20
        y: 8
        name: root.glyph
        size: 16
        strokeWidth: 1.8
        color: root.active ? Theme.color.accent : root.hovered ? Theme.color.text : Theme.color.textDim
    }
    StyledText {
        x: 46
        y: 0
        height: 32
        width: parent.width - 46 - (root.eject ? 40 : (root.count > 0 ? 44 : 12))
        text: root.label
        elide: Text.ElideRight
        color: root.active || root.hovered ? Theme.color.text : Theme.color.textDim
    }
    StyledText {
        visible: root.kind === "trash" && root.count > 0
        anchors.right: parent.right
        anchors.rightMargin: 20
        y: 0
        height: 32
        text: root.count
        color: Theme.color.textFaint
        font.pixelSize: Theme.font.sm
    }
    Rectangle {
        visible: root.isDrive
        x: 46
        y: 34
        width: parent.width - 46 - 20
        height: 3
        radius: 1.5
        color: Theme.color.surface3
        Rectangle {
            width: Math.max(3, parent.width * Math.min(1, root.usage))
            height: parent.height
            radius: 1.5
            color: root.usage > 0.9 ? Theme.color.danger : Theme.color.textDim
            Behavior on width { Anim {} }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (m.button === Qt.RightButton) root.contextRequested(m.x, m.y);
            else if (m.button === Qt.MiddleButton) root.middleClicked();
            else root.clicked();
        }
    }
    IconButton {
        visible: root.eject
        icon: "eject"
        iconSize: 14
        size: 24
        x: parent.width - width - 14
        y: 4
        color: Theme.color.textDim
        tooltip: "Eject"
        onClicked: root.ejectRequested()
    }
}
