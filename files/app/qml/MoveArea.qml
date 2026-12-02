import QtQuick
import QtQuick.Window

MouseArea {
    id: root
    readonly property var win: Window.window
    property point pressAt
    acceptedButtons: Qt.LeftButton
    onPressed: m => pressAt = Qt.point(m.x, m.y)
    onPositionChanged: m => {
        if (pressed && Math.abs(m.x - pressAt.x) + Math.abs(m.y - pressAt.y) > 4)
            win.startSystemMove();
    }
    onDoubleClicked: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized()
}
