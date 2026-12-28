import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Keeps windows out of the pinned assistant's strip. An empty window of its own on a
// low layer, so the strip is taken after the bar's and the bar keeps its full width.
PanelWindow {
    required property ShellScreen modelData

    screen: modelData
    anchors { top: true; bottom: true; right: true }
    implicitWidth: 1
    exclusiveZone: (Config.settings.aiWide ? 720 : 480) + 20
    color: "transparent"
    visible: Config.settings.aiPinned && !GameMode.sleeping && !Ai.aside && modelData.name === Config.mainScreen
    mask: Region {}
    WlrLayershell.namespace: "obelisk-ai-room"
    WlrLayershell.layer: WlrLayer.Bottom
}
