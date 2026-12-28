import QtQuick
import qs.theme

// Pill button: label, optional glyph or colour dot; `on` = chosen.
Rectangle {
    id: c
    property string label
    property string icon: ""
    property bool on: false
    property bool dot: false
    property color dotColor: Theme.color.accent
    readonly property alias hovered: cm.containsMouse
    readonly property alias pressed: cm.pressed
    signal clicked()
    height: 28
    width: cRow.implicitWidth + 24
    radius: Theme.radius.full
    color: on ? Theme.color.accentSoft : cm.containsMouse ? Theme.color.surface3 : Theme.color.surface2
    border.width: 1
    border.color: on ? Qt.alpha(Theme.color.accent, 0.45) : Theme.color.border
    Behavior on color { HoverColor { entering: c.on || cm.containsMouse } }
    Behavior on border.color { HoverColor { entering: c.on } }
    Row {
        id: cRow
        anchors.centerIn: parent
        spacing: 7
        Rectangle { visible: c.dot; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 5; color: c.dotColor }
        Icon { visible: c.icon !== ""; anchors.verticalCenter: parent.verticalCenter; name: c.icon; size: 14; color: c.on || cm.containsMouse ? Theme.color.text : Theme.color.textDim }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: c.label
            font.pixelSize: Theme.font.sm
            font.weight: c.on ? Font.Medium : Font.Normal
            color: c.on || cm.containsMouse ? Theme.color.text : Theme.color.textDim
        }
    }
    MouseArea {
        id: cm
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: c.clicked()
    }
}
