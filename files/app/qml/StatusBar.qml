import QtQuick

Item {
    id: root
    required property var ctl
    height: 28
    Rectangle { width: parent.width; height: 1; color: Theme.color.border }
    StyledText {
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 32
        text: root.ctl.statusText
        elide: Text.ElideRight
        color: Theme.color.textDim
        font.pixelSize: Theme.font.sm
    }
}
