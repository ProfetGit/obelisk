import QtQuick
import QtQuick.Window

Row {
    id: root
    property bool closeOnly: false
    readonly property var win: Window.window
    readonly property bool maximized: win && win.visibility === Window.Maximized
    spacing: 2

    component WinButton: Item {
        id: b
        property string icon
        property bool danger: false
        property string tooltip
        signal clicked()
        width: 30
        height: 30
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.sm
            color: b.danger ? Theme.color.danger : Theme.color.hover
            opacity: ma.containsMouse ? 1 : 0
            Behavior on opacity { HoverAnim { entering: ma.containsMouse } }
        }
        Icon {
            anchors.centerIn: parent
            name: b.icon
            size: 16
            strokeWidth: 1.9
            color: b.danger && ma.containsMouse ? "#ffffff" : (ma.containsMouse ? Theme.color.text : Theme.color.textDim)
            Behavior on color { HoverColor { entering: ma.containsMouse } }
            scale: ma.pressed ? 0.86 : 1
            Behavior on scale { Anim { duration: Theme.anim.fast } }
        }
        Tip { text: b.tooltip; show: ma.containsMouse && !ma.pressed }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            onClicked: b.clicked()
        }
    }

    WinButton {
        visible: !root.closeOnly
        icon: "winMin"
        tooltip: "Minimize"
        onClicked: root.win.showMinimized()
    }
    WinButton {
        visible: !root.closeOnly
        icon: root.maximized ? "winRestore" : "winMax"
        tooltip: root.maximized ? "Restore" : "Maximize"
        onClicked: root.maximized ? root.win.showNormal() : root.win.showMaximized()
    }
    WinButton {
        icon: "close"
        danger: true
        tooltip: "Close"
        onClicked: root.win.close()
    }
}
