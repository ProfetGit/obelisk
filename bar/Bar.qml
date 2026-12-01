import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

PanelWindow {
    id: bar
    required property ShellScreen modelData
    readonly property bool primary: modelData.name === "DP-2"
    readonly property bool awake: !GameMode.sleeping
    readonly property int islandTop: 6

    screen: modelData
    anchors { top: true; left: true; right: true }
    implicitHeight: 34 + islandTop + 2
    exclusiveZone: 34 + islandTop
    color: "transparent"
    visible: awake || content.opacity > 0
    WlrLayershell.namespace: "obelisk-bar"
    WlrLayershell.layer: WlrLayer.Top

    // "Keep awake" in the control center.
    IdleInhibitor {
        window: bar
        enabled: Sys.keepAwake && bar.primary
    }

    mask: Region {
        Region { item: left }
        Region { item: center }
        Region { item: right }
    }

    property bool entered: false
    Timer { running: true; interval: 60; onTriggered: bar.entered = true }

    Item {
        id: content
        anchors.fill: parent
        opacity: bar.awake && bar.entered ? 1 : 0
        transform: Translate { y: bar.awake && bar.entered ? 0 : -14; Behavior on y { AnimEnter {} } }
        Behavior on opacity { Anim { duration: Theme.anim.slow } }

        Row {
            id: left
            x: 8
            y: bar.islandTop
            spacing: 6
            AppIsland { visible: bar.primary }
        }

        MusicIsland {
            id: center
            y: bar.islandTop
            x: Math.round((parent.width - width) / 2)
            compact: !bar.primary
        }

        Row {
            id: right
            y: bar.islandTop
            x: parent.width - width - 8
            spacing: 6
            layoutDirection: Qt.LeftToRight
            StatsIsland { visible: bar.primary }
            TrayIsland { visible: bar.primary; bar: bar }
            ClockIsland { withControls: bar.primary }
        }
    }
}
