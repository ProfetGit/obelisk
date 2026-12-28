import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components
import org.kde.taskmanager as TM

PanelWindow {
    id: bar
    required property ShellScreen modelData
    readonly property bool primary: modelData.name === Config.mainScreen
    readonly property bool awake: !GameMode.sleeping
    // Docked (a window touches the bar): one solid strip, islands centred in it.
    readonly property int islandTop: docked ? Math.round(Theme.bar.top / 2) : Theme.bar.top

    screen: modelData
    anchors { top: true; left: true; right: true }
    // Extra room below the islands for their shadows; input stays masked to the islands.
    implicitHeight: Theme.bar.island + Theme.bar.top + 20
    exclusiveZone: Theme.bar.island + Theme.bar.top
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
        // A card is open: the gaps between the islands close it, like the rest of the screen.
        Region { item: Ui.popoutOpen ? strip : nothing }
    }
    Item { id: nothing }

    // Windows on this screen and desktop, not minimized.
    TM.TasksModel {
        id: screenWins
        groupMode: TM.TasksModel.GroupDisabled
        filterByScreen: true
        screenGeometry: Qt.rect(bar.modelData.x, bar.modelData.y, bar.modelData.width, bar.modelData.height)
        filterByVirtualDesktop: true
        virtualDesktop: Tasks.desktops.currentDesktop
        filterByActivity: false
        filterMinimized: true
        onCountChanged: dockCheck.restart()
        onDataChanged: dockCheck.restart()
    }
    // Any window pressed against the bar (maximized, snapped to a side or corner,
    // or simply dragged up to it) docks the bar.
    property bool docked: false
    Timer {
        id: dockCheck
        interval: 50
        onTriggered: {
            const top = bar.modelData.y + bar.exclusiveZone + 2;
            let hit = false;
            for (let i = 0; i < screenWins.rowCount() && !hit; i++) {
                const g = screenWins.data(screenWins.index(i, 0), TM.AbstractTasksModel.Geometry);
                if (g && g.width > 0 && g.y <= top && g.y + g.height > top) hit = true;
            }
            bar.docked = hit;
        }
    }
    Component.onCompleted: dockCheck.start()

    // Other screens only carry the music and the clock.
    function pieces(zone) { return BarLayout.layout[zone].filter(id => bar.primary || id === "music" || id === "clock"); }

    Component { id: appsPiece; AppIsland { flat: bar.docked } }
    Component { id: shortcutsPiece; QuickIsland { flat: bar.docked } }
    Component { id: musicPiece; MusicIsland { compact: !bar.primary; flat: bar.docked } }
    Component { id: statsPiece; StatsIsland { flat: bar.docked } }
    Component { id: trayPiece; TrayIsland { flat: bar.docked } }
    Component { id: downloadsPiece; DownloadIsland { flat: bar.docked } }
    Component { id: clockPiece; ClockIsland { withControls: bar.primary; flat: bar.docked } }
    Component {
        id: piece
        Loader {
            required property string modelData
            sourceComponent: ({ apps: appsPiece, shortcuts: shortcutsPiece, music: musicPiece, stats: statsPiece, tray: trayPiece, downloads: downloadsPiece, clock: clockPiece })[modelData]
            visible: item !== null && (item.shown || item.opacity > 0)
        }
    }

    property bool entered: false
    // After the welcome (once per login) the islands glide in; on a reload right away.
    Timer { running: Welcome.done; interval: 60; onTriggered: bar.entered = true }
    Connections { target: Welcome; function onDoneChanged() { if (!Welcome.done) bar.entered = false; } }

    Item {
        id: content
        anchors.fill: parent
        opacity: bar.awake && bar.entered ? 1 : 0
        transform: Translate { y: bar.awake && bar.entered ? 0 : -14; Behavior on y { AnimEnter {} } }
        Behavior on opacity { Anim { duration: Theme.anim.slow } }

        Rectangle {
            id: strip
            width: parent.width
            height: bar.exclusiveZone
            color: Theme.color.strip
            opacity: bar.docked ? 1 : 0
            Behavior on opacity { Anim { duration: Theme.anim.slow } }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.color.stripEdge
            }
        }
        MouseArea {
            anchors.fill: strip
            enabled: Ui.popoutOpen
            onClicked: Ui.close()
        }

        Row {
            id: left
            x: Theme.bar.edge
            y: bar.islandTop
            Behavior on y { Anim { duration: Theme.anim.slow } }
            spacing: Theme.bar.gap
            Repeater {
                model: bar.pieces("left")
                delegate: piece
            }
        }

        // Centred, but never on top of the side groups.
        Row {
            id: center
            y: bar.islandTop
            Behavior on y { Anim { duration: Theme.anim.slow } }
            x: Math.round(Math.max(left.x + left.width + Theme.bar.gap, Math.min((parent.width - width) / 2, right.x - Theme.bar.gap - width)))
            spacing: Theme.bar.gap
            Repeater {
                model: bar.pieces("center")
                delegate: piece
            }
        }

        Row {
            id: right
            y: bar.islandTop
            Behavior on y { Anim { duration: Theme.anim.slow } }
            x: parent.width - width - Theme.bar.edge
            spacing: Theme.bar.gap
            Repeater {
                model: bar.pieces("right")
                delegate: piece
            }
        }
    }
}
