import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.components

// A titled card of setting rows. Rows go inside (thin lines between them).
ColumnLayout {
    id: root
    property string title
    property string note: ""
    default property alias rows: body.data

    Layout.fillWidth: true
    spacing: 8

    StyledText {
        visible: root.title !== ""
        text: root.title
        font.pixelSize: Theme.font.sm
        font.weight: Font.Medium
        color: Theme.color.textDim
        Layout.leftMargin: 4
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: body.implicitHeight
        radius: Theme.radius.md
        color: Theme.color.surface2
        border.width: 1
        border.color: Theme.color.border
        ColumnLayout {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0
        }
    }
    StyledText {
        visible: root.note !== ""
        text: root.note
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Layout.leftMargin: 4
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
    }
}
