import QtQuick
import Quickshell
import qs.theme
import qs.components
import qs.services

// A favourites group: up to four app icons in a rounded square, name below.
Item {
    id: root
    property string name
    property var entries: []
    property bool selected: false
    property bool pressed: false

    Rectangle {
        id: tile
        anchors.horizontalCenter: parent.horizontalCenter
        y: 14
        width: 48
        height: 48
        radius: 12
        color: Theme.color.surface3
        border.width: 1
        border.color: Theme.color.border
        scale: root.pressed ? 0.9 : (root.selected ? 1.07 : 1)
        Behavior on scale { SnapAnim { entering: root.selected || root.pressed } }

        Grid {
            anchors.centerIn: parent
            columns: 2
            spacing: 3
            Repeater {
                model: root.entries.slice(0, 4)
                Image {
                    required property var modelData
                    width: 18
                    height: 18
                    sourceSize: Qt.size(36, 36)
                    fillMode: Image.PreserveAspectFit
                    source: Search.appIcon(modelData.icon)
                }
            }
        }
    }

    StyledText {
        anchors.top: tile.bottom
        anchors.topMargin: 9
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 12
        horizontalAlignment: Text.AlignHCenter
        text: root.name
        elide: Text.ElideRight
        font.pixelSize: Theme.font.sm
        color: root.selected ? Theme.color.text : Theme.color.textDim
        Behavior on color { ColorAnimation { duration: root.selected ? 90 : Theme.anim.snapOut } }
    }
}
