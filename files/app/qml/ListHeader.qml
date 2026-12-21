import QtQuick
import ObeliskFiles

Item {
    id: root
    required property var ctl
    height: 32

    function toggle(key) {
        if (Config.sortKey === key) Config.sortAsc = !Config.sortAsc;
        else { Config.sortKey = key; Config.sortAsc = true; }
    }
    component Cell: Item {
        id: cell
        property string label
        property string key
        property bool alignRight: false
        height: root.height
        readonly property bool on: Config.sortKey === key
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            radius: Theme.radius.sm
            color: Theme.color.hover
            opacity: m.containsMouse ? 0.6 : 0
            Behavior on opacity { HoverAnim { entering: m.containsMouse } }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: cell.alignRight ? cell.width - width - 12 : 12
            spacing: 5
            layoutDirection: cell.alignRight ? Qt.RightToLeft : Qt.LeftToRight
            StyledText {
                text: cell.label
                font.pixelSize: Theme.font.sm
                font.weight: Font.Medium
                color: cell.on ? Theme.color.text : Theme.color.textDim
            }
            Icon {
                visible: cell.on
                anchors.verticalCenter: parent.verticalCenter
                name: Config.sortAsc ? "sortAsc" : "sortDesc"
                size: 12
                color: Theme.color.accent
            }
        }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.toggle(cell.key) }
    }

    Cell { x: 6; width: Config.nameColW - 6; label: "Name"; key: "name" }
    Cell { x: Config.nameColW; width: Config.sizeColW; label: "Size"; key: "size"; alignRight: true }
    Cell { x: Config.nameColW + Config.sizeColW; width: Config.modifiedColW; label: root.ctl.isTrash ? "Deleted" : "Modified"; key: "modified" }
    Cell { x: Config.nameColW + Config.sizeColW + Config.modifiedColW; width: Math.max(60, root.width - x - 6); label: "Type"; key: "type" }

    component Grip: Rectangle {
        id: grip
        property real startX
        property real startW
        property var getW
        property var applyW
        width: 8
        height: parent.height
        color: "transparent"
        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 16
            color: gripMouse.containsMouse || gripMouse.pressed ? Theme.color.accent : Theme.color.border
        }
        MouseArea {
            id: gripMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SplitHCursor
            onPressed: m => { grip.startX = grip.mapToItem(root, m.x, 0).x; grip.startW = grip.getW(); }
            onPositionChanged: m => {
                if (!pressed) return;
                const dx = grip.mapToItem(root, m.x, 0).x - grip.startX;
                grip.applyW(grip.startW + dx);
            }
        }
    }

    Grip {
        x: Config.nameColW - 4
        getW: () => Config.nameColW
        applyW: w => { Config.nameColW = Math.max(180, Math.min(root.width - 340, w)); }
    }
    Grip {
        x: Config.nameColW + Config.sizeColW - 4
        getW: () => Config.sizeColW
        applyW: w => { Config.sizeColW = Math.max(50, Math.min(220, w)); }
    }
    Grip {
        x: Config.nameColW + Config.sizeColW + Config.modifiedColW - 4
        getW: () => Config.modifiedColW
        applyW: w => { Config.modifiedColW = Math.max(60, Math.min(320, w)); }
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.color.border }
}
