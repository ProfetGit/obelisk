import QtQuick
import QtQuick.Window

// KWin draws no border around this window (decorationpolicy=none), so it has
// no native resize grips either. Mirrors MoveArea's use of startSystemMove.
Item {
    id: root
    readonly property var win: Window.window
    readonly property int border: 6
    readonly property int corner: 12
    readonly property bool resizable: win && win.visibility !== Window.Maximized && win.visibility !== Window.FullScreen

    function resize(edges) {
        if (root.resizable) win.startSystemResize(edges);
    }

    MouseArea {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: root.border
        cursorShape: root.resizable ? Qt.SizeVerCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.TopEdge)
    }
    MouseArea {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: root.border
        cursorShape: root.resizable ? Qt.SizeVerCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.BottomEdge)
    }
    MouseArea {
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        width: root.border
        cursorShape: root.resizable ? Qt.SizeHorCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.LeftEdge)
    }
    MouseArea {
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        width: root.border
        cursorShape: root.resizable ? Qt.SizeHorCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.RightEdge)
    }

    // Corners declared last so they win the overlap with the edge strips above.
    MouseArea {
        anchors { left: parent.left; top: parent.top }
        width: root.corner; height: root.corner
        cursorShape: root.resizable ? Qt.SizeFDiagCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.LeftEdge | Qt.TopEdge)
    }
    MouseArea {
        anchors { right: parent.right; top: parent.top }
        width: root.corner; height: root.corner
        cursorShape: root.resizable ? Qt.SizeBDiagCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.RightEdge | Qt.TopEdge)
    }
    MouseArea {
        anchors { left: parent.left; bottom: parent.bottom }
        width: root.corner; height: root.corner
        cursorShape: root.resizable ? Qt.SizeBDiagCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.LeftEdge | Qt.BottomEdge)
    }
    MouseArea {
        anchors { right: parent.right; bottom: parent.bottom }
        width: root.corner; height: root.corner
        cursorShape: root.resizable ? Qt.SizeFDiagCursor : Qt.ArrowCursor
        onPressed: root.resize(Qt.RightEdge | Qt.BottomEdge)
    }
}
