import QtQuick
import qs.theme
import qs.components

// Small on/off switch with a label on the left. Whole row is clickable.
Item {
    id: root
    property string text
    property string sub: ""
    property bool checked: false
    signal toggled(bool value)

    width: parent ? parent.width : 300
    implicitHeight: Math.max(28, col.implicitHeight)

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: track.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        StyledText { width: parent.width; text: root.text; elide: Text.ElideRight }
        StyledText { width: parent.width; text: root.sub; visible: text !== ""; wrapMode: Text.Wrap; font.pixelSize: Theme.font.xs; color: Theme.color.textDim }
    }

    Rectangle {
        id: track
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 20
        radius: 10
        color: root.checked ? Theme.color.accent : area.containsMouse ? Theme.color.hover : Theme.color.surface3
        Behavior on color { CAnim {} }
        Rectangle {
            width: 14
            height: 14
            radius: 7
            y: 3
            x: root.checked ? parent.width - width - 3 : 3
            color: root.checked ? Theme.color.accentText : Theme.color.textDim
            Behavior on x { Anim { duration: Theme.anim.fast } }
            Behavior on color { CAnim {} }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
