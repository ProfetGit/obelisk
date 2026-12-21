import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import org.kde.kirigami as Kirigami
import org.kde.pipewire as PW
import org.kde.taskmanager as TM
import qs.theme
import qs.services
import qs.components

// Live pictures of every window of the hovered app, above its dock icon.
// Streams exist only while the card is up.
Item {
    id: root
    required property var tasks
    property string appId: ""
    property bool shown: false
    property real maxWidth: 1600
    readonly property bool alive: shown || card.opacity > 0.01
    signal picked()

    // Model data isn't reactive from JS, so re-read whenever the model says so.
    property int rev: 0
    Connections {
        target: root.tasks
        function onDataChanged() { if (root.alive) root.rev++; }
        function onRowsInserted() { root.rev++; }
        function onRowsRemoved() { root.rev++; }
        function onRowsMoved() { root.rev++; }
        function onModelReset() { root.rev++; }
    }

    // All windows of the app, even those the dock keeps as separate icons.
    readonly property var windows: {
        root.rev;
        const out = [];
        if (!appId) return out;
        for (let r = 0; r < tasks.rowCount(); r++) {
            const top = tasks.index(r, 0);
            if (tasks.data(top, TM.AbstractTasksModel.AppId) !== appId) continue;
            if (tasks.data(top, TM.AbstractTasksModel.IsGroupParent)) {
                const n = tasks.data(top, TM.AbstractTasksModel.ChildCount);
                for (let c = 0; c < n; c++) out.push(tasks.makeModelIndex(r, c));
            } else if (tasks.data(top, TM.AbstractTasksModel.IsWindow)) out.push(tasks.makeModelIndex(r));
        }
        return out;
    }
    readonly property int count: Math.min(12, windows.length)
    readonly property int columns: Math.max(1, count <= 4 ? count : Math.ceil(count / 2))
    readonly property int thumbW: Math.min(232, Math.floor((maxWidth - 20 - (columns - 1) * 8) / columns))
    readonly property int thumbH: Math.round(thumbW * 0.6)

    function read(i, role) { rev; return windows[i] ? tasks.data(windows[i], role) : undefined; }

    width: grid.width + 16
    height: grid.height + 16

    Item {
        id: card
        anchors.fill: parent
        opacity: root.shown && root.count > 0 ? 1 : 0
        visible: opacity > 0.01
        transform: Translate { y: root.shown ? 0 : 8; Behavior on y { AnimInOut { entering: root.shown } } }
        Behavior on opacity { AnimInOut { entering: root.shown } }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: Theme.color.surface
            border.width: 1
            border.color: Theme.color.border
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.5)
                shadowBlur: 0.7
                shadowVerticalOffset: 5
                autoPaddingEnabled: true
            }
        }

        Grid {
            id: grid
            x: 8
            y: 8
            columns: root.columns
            spacing: 8

            Repeater {
                model: root.alive ? root.count : 0

                Rectangle {
                    id: tile
                    required property int index
                    readonly property string title: root.read(index, Qt.DisplayRole) ?? ""
                    readonly property bool active: root.read(index, TM.AbstractTasksModel.IsActive) === true
                    readonly property bool minimized: root.read(index, TM.AbstractTasksModel.IsMinimized) === true
                    readonly property string uuid: String((root.read(index, TM.AbstractTasksModel.WinIdList) ?? [])[0] ?? "")
                    width: root.thumbW
                    height: root.thumbH + 34
                    radius: Theme.radius.md
                    color: tileHover.hovered ? Theme.color.surface3 : active ? Theme.color.accentSoft : Theme.color.surface2
                    border.width: 1
                    border.color: active ? Qt.alpha(Theme.color.accent, 0.55) : tileHover.hovered ? Theme.color.islandEdgeLit : Theme.color.border
                    Behavior on color { HoverColor { entering: tileHover.hovered } }
                    HoverHandler { id: tileHover }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            const w = root.windows[tile.index];
                            if (!w) return;
                            if (m.button === Qt.MiddleButton) root.tasks.requestClose(w);
                            else { root.tasks.requestActivate(w); root.picked(); }
                        }
                    }

                    Kirigami.Icon {
                        id: appIcon
                        x: 8
                        y: 7
                        width: 16
                        height: 16
                        source: root.read(tile.index, Qt.DecorationRole)
                    }
                    StyledText {
                        anchors.left: appIcon.right
                        anchors.leftMargin: 7
                        anchors.right: parent.right
                        anchors.rightMargin: tileHover.hovered ? 30 : 8
                        anchors.verticalCenter: appIcon.verticalCenter
                        text: tile.title
                        elide: Text.ElideRight
                        font.pixelSize: Theme.font.sm
                        font.weight: tile.active ? Font.DemiBold : Font.Normal
                    }

                    ClippingRectangle {
                        x: 6
                        y: 29
                        width: parent.width - 12
                        height: root.thumbH - 1
                        radius: Theme.radius.sm
                        color: Theme.color.base

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 44
                            height: 44
                            source: root.read(tile.index, Qt.DecorationRole)
                            visible: stream.streamSize.width <= 0
                            opacity: 0.8
                        }
                        TM.ScreencastingRequest { id: request; uuid: tile.uuid }
                        PW.PipeWireSourceItem {
                            id: stream
                            anchors.fill: parent
                            nodeId: request.nodeId
                            opacity: tile.minimized ? 0.45 : 1
                        }
                        Rectangle {
                            visible: tile.minimized
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 6
                            width: tag.implicitWidth + 14
                            height: 18
                            radius: 9
                            color: Qt.rgba(0, 0, 0, 0.7)
                            StyledText { id: tag; anchors.centerIn: parent; text: "Minimized"; font.pixelSize: 10; color: Theme.color.textDim }
                        }
                    }

                    IconButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        y: 4
                        size: 22
                        icon: "close"
                        iconSize: 12
                        opacity: tileHover.hovered ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { HoverAnim { entering: tileHover.hovered } }
                        onClicked: { const w = root.windows[tile.index]; if (w) root.tasks.requestClose(w); }
                    }
                }
            }
        }
    }
}
