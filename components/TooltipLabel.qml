import QtQuick
import qs.theme

// The little label itself; Tooltip decides where and when it shows.
Rectangle {
    id: root
    property string text
    property bool want: false
    width: Math.min(360, label.implicitWidth + 20)
    height: label.implicitHeight + 12
    radius: Theme.radius.sm
    color: Theme.color.surface3
    border.width: 1
    border.color: Theme.color.border
    opacity: want ? 1 : 0
    Behavior on opacity { AnimInOut { entering: root.want } }

    StyledText {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, 340)
        text: root.text
        wrapMode: Text.Wrap
        font.pixelSize: Theme.font.sm
    }
}
