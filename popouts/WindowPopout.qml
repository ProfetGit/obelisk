import QtQuick
import qs.theme
import qs.services
import qs.components

// Menu for the focused window, opened from the app name in the bar.
Popout {
    id: root
    name: "window"
    cardWidth: 250

    function act(what) { Ui.close(); Tasks.windowAction(what); }

    StyledText {
        width: parent.width
        text: Tasks.activeAppName || "Window"
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    Column {
        width: parent.width
        MenuRow { icon: "minimize"; text: "Minimize"; onTriggered: root.act("minimize") }
        MenuRow { icon: Tasks.lastMaximized ? "restore" : "maximize"; text: Tasks.lastMaximized ? "Restore size" : "Maximize"; onTriggered: root.act("maximize") }
        MenuRow { icon: "fullscreen"; text: "Full screen"; onTriggered: root.act("fullscreen") }
        MenuRow { icon: "pinTop"; text: "Keep on top"; checked: Tasks.lastKeepAbove; onTriggered: root.act("above") }
        Rectangle { width: parent.width; height: 9; color: "transparent"; Rectangle { anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Theme.color.border } }
        MenuRow { icon: "close"; text: "Close"; danger: true; onTriggered: root.act("close") }
        MenuRow { icon: "kill"; text: "Force quit"; confirm: "Click again to force quit"; danger: true; onTriggered: root.act("kill") }
    }
}
