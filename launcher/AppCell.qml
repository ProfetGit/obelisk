import QtQuick
import Quickshell
import qs.theme
import qs.components
import qs.services

Item {
    id: root
    required property var entry
    property bool selected: false
    // When placed in an ArrangeGrid, the grid owns the mouse.
    property bool interactive: true
    property bool pressed: interactive ? area.pressed : false
    property bool asyncIcon: true
    signal hovered()
    signal clicked()
    signal menuRequested(point at)

    Image {
        id: icon
        anchors.horizontalCenter: parent.horizontalCenter
        y: 14
        width: 48
        height: 48
        sourceSize: Qt.size(64, 64)
        fillMode: Image.PreserveAspectFit
        asynchronous: root.asyncIcon
        property bool failed: false
        source: failed ? Quickshell.iconPath("application-x-executable") : Search.appIcon(root.entry.icon)
        onStatusChanged: if (status === Image.Error) failed = true
        scale: root.pressed ? 0.9 : (root.selected ? 1.07 : 1)
        Behavior on scale { SnapAnim { entering: root.selected || root.pressed } }
    }

    StyledText {
        anchors.top: icon.bottom
        anchors.topMargin: 9
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 12
        horizontalAlignment: Text.AlignHCenter
        text: root.entry.name
        elide: Text.ElideRight
        font.pixelSize: Theme.font.sm
        color: root.selected ? Theme.color.text : Theme.color.textDim
        Behavior on color { ColorAnimation { duration: root.selected ? 90 : Theme.anim.snapOut } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: root.hovered()
        onClicked: m => {
            if (m.button === Qt.RightButton) root.menuRequested(mapToItem(null, m.x, m.y));
            else root.clicked();
        }
    }
}
