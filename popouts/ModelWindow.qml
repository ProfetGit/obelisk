import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// The large 3D view, over the middle of the main screen. Esc or a click outside closes it.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#b0000000"
    visible: Ai.modelView !== "" && modelData.name === Config.mainScreen
    WlrLayershell.namespace: "obelisk-model"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea { anchors.fill: parent; onClicked: Ai.modelView = "" }
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ai.modelView = ""
        // Built only while open, so it starts from the default view every time.
        Loader {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.8)
            height: Math.round(parent.height * 0.85)
            active: win.visible
            sourceComponent: AiModelView { big: true; path: Ai.modelView }
        }
    }
}
