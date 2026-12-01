import QtQuick
import qs.theme
import qs.services
import qs.components

// Everything inside the updates card. One pane at a time; panes cross-fade
// and the card glides to the new height.
Column {
    id: root
    width: parent ? parent.width : 408
    spacing: Theme.space.lg

    property bool shown: false
    property string view: "main"

    onShownChanged: {
        if (!shown) { view = "main"; return; }
        if (!Updates.running && (!Updates.hasData || Date.now() / 1000 - Updates.check.time > 1800)) Updates.refresh();
    }

    readonly property string pane: view === "history" ? "history"
        : Updates.running ? "run"
        : Updates.showResult ? "result"
        : "main"

    // ---- header ----
    Item {
        width: parent.width
        height: 30
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.view === "history" ? "history" : "update"
                size: 18
                strokeWidth: 1.8
                color: Theme.color.textDim
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.view === "history" ? "Past updates" : "Updates"
                font.pixelSize: Theme.font.lg
                font.weight: Font.DemiBold
            }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            IconButton {
                visible: root.pane === "main"
                icon: "refresh"
                iconSize: 15
                tooltip: Updates.checking ? "Checking…" : "Check again"
                onClicked: Updates.refresh()
                RotationAnimation on rotation {
                    running: Updates.checking
                    loops: Animation.Infinite
                    from: 0; to: 360; duration: 1100
                    onStopped: parent.rotation = 0
                }
            }
            IconButton {
                icon: root.view === "history" ? "close" : "history"
                iconSize: 15
                tooltip: root.view === "history" ? "Back" : "Past updates"
                onClicked: root.view = root.view === "history" ? "main" : "history"
            }
        }
    }

    // ---- panes ----
    Item {
        id: stack
        width: parent.width
        implicitHeight: current ? current.implicitHeight : 0
        readonly property Item current: ({ main: mainPane, run: runPane, result: resultPane, history: historyPane })[root.pane]

        component Pane: Item {
            id: pane
            property string key
            readonly property bool on: root.pane === key
            width: stack.width
            implicitHeight: content.implicitHeight
            default property alias inner: content.data
            opacity: on ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { AnimInOut { entering: pane.on } }
            Column { id: content; width: parent.width }
        }

        Pane { id: mainPane; key: "main"; AvailablePane {} }
        Pane { id: runPane; key: "run"; RunPane {} }
        Pane { id: resultPane; key: "result"; ResultPane {} }
        Pane { id: historyPane; key: "history"; HistoryPane {} }
    }
}
