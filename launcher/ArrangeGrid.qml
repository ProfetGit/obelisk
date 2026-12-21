import QtQuick
import qs.theme
import qs.components

// Grid you can rearrange by dragging. Items: { kind: "app", entry } or
// { kind: "group", name, entries }. Dropping an app on the middle of another
// tile asks for a group (allowGroups); dropping it near a tile's edge moves it
// there; dragging it out of the grid (dragOutRemoves) asks to take it out.
Item {
    id: root
    property var items: []
    property int cols: 6
    property real cellW: 100
    property real cellH: 104
    property bool allowGroups: true
    property bool dragOutRemoves: false
    property int selected: -1

    signal activated(int index)
    signal hoveredIndex(int index)
    signal menuRequested(int index, point at)
    signal moved(int from, int to)
    signal merged(int from, int onto)
    signal draggedOut(int index)

    property int dragIndex: -1
    property int dropSlot: -1
    property int mergeTarget: -1
    property bool outside: false
    readonly property bool dragging: dragIndex >= 0

    implicitWidth: cols * cellW
    implicitHeight: Math.max(1, Math.ceil(items.length / cols)) * cellH * (items.length ? 1 : 0)

    function itemAt(i) { return rep.itemAt(i); }

    // Where tile i sits while a drag is previewing a move.
    function slotOf(i) {
        if (dragIndex < 0 || dropSlot < 0) return i;
        if (i === dragIndex) return dropSlot;
        if (dragIndex < dropSlot && i > dragIndex && i <= dropSlot) return i - 1;
        if (dragIndex > dropSlot && i >= dropSlot && i < dragIndex) return i + 1;
        return i;
    }
    function occupantOf(slot) {
        for (let i = 0; i < items.length; i++)
            if (i !== dragIndex && slotOf(i) === slot) return i;
        return -1;
    }
    function slotPos(slot) { return Qt.point((slot % cols) * cellW, Math.floor(slot / cols) * cellH); }

    function track(px, py) {
        const n = items.length;
        outside = dragOutRemoves && (px < -24 || py < -24 || px > width + 24 || py > height + 24);
        if (outside) { mergeTimer.stop(); mergeTarget = -1; return; }
        const col = Math.max(0, Math.min(cols - 1, Math.floor(px / cellW)));
        const row = Math.max(0, Math.floor(py / cellH));
        const slot = Math.min(n - 1, row * cols + col);
        const c = slotPos(slot);
        const centre = Math.abs(px - c.x - cellW / 2) < cellW * 0.26 && Math.abs(py - c.y - cellH / 2 + 6) < cellH * 0.26;
        const occ = occupantOf(slot);
        if (allowGroups && centre && occ >= 0 && items[dragIndex].kind === "app") {
            if (mergeCandidate !== occ) { mergeCandidate = occ; mergeTarget = -1; mergeTimer.restart(); }
            return;
        }
        mergeTimer.stop();
        mergeCandidate = -1;
        mergeTarget = -1;
        if (!centre || occ < 0) dropSlot = slot;
    }

    property int mergeCandidate: -1
    Timer { id: mergeTimer; interval: 260; onTriggered: root.mergeTarget = root.mergeCandidate }

    function finish() {
        const from = dragIndex, slot = dropSlot, onto = mergeTarget, out = outside;
        dragIndex = -1; dropSlot = -1; mergeTarget = -1; mergeCandidate = -1; outside = false;
        mergeTimer.stop();
        if (out) draggedOut(from);
        else if (onto >= 0) merged(from, onto);
        else if (slot >= 0 && slot !== from) moved(from, slot);
    }

    Repeater {
        id: rep
        model: root.items

        Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool isDragged: root.dragIndex === index
            readonly property bool isMergeTarget: root.mergeTarget === index
            readonly property point home: root.slotPos(root.slotOf(index))
            property real dragX: 0
            property real dragY: 0

            width: root.cellW
            height: root.cellH
            x: isDragged ? dragX : home.x
            y: isDragged ? dragY : home.y
            z: isDragged ? 10 : 0
            Behavior on x { enabled: !cell.isDragged; Anim {} }
            Behavior on y { enabled: !cell.isDragged; Anim {} }

            // Soft plate under a tile that will become a group.
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: 68
                height: 64
                radius: 16
                color: Theme.color.accentSoft
                border.width: 1
                border.color: Qt.alpha(Theme.color.accent, 0.5)
                opacity: cell.isMergeTarget ? 1 : 0
                scale: cell.isMergeTarget ? 1 : 0.85
                Behavior on opacity { Anim {} }
                Behavior on scale { Anim {} }
            }

            Item {
                anchors.fill: parent
                scale: cell.isDragged ? 1.08 : (cell.isMergeTarget ? 1.06 : 1)
                opacity: cell.isDragged ? (root.outside ? 0.45 : 0.92) : 1
                Behavior on scale { Anim {} }
                Behavior on opacity { Anim {} }

                Loader {
                    anchors.fill: parent
                    sourceComponent: cell.modelData.kind === "group" ? groupTile : appTile
                }
                Component {
                    id: appTile
                    AppCell {
                        entry: cell.modelData.entry
                        interactive: false
                        asyncIcon: false
                        pressed: area.pressed && !cell.isDragged
                        selected: root.selected === cell.index && !root.dragging
                    }
                }
                Component {
                    id: groupTile
                    GroupTile {
                        name: cell.modelData.name
                        entries: cell.modelData.entries
                        pressed: area.pressed && !cell.isDragged
                        selected: root.selected === cell.index && !root.dragging
                    }
                }
            }

            ParallelAnimation {
                id: settle
                Anim { id: settleX; target: cell; property: "dragX" }
                Anim { id: settleY; target: cell; property: "dragY" }
                onFinished: root.finish()
            }

            MouseArea {
                id: area
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point pressAt
                property point grab

                onPositionChanged: m => {
                    if (!root.dragging) root.hoveredIndex(cell.index);
                    if (!(m.buttons & Qt.LeftButton)) return;
                    const p = mapToItem(root, m.x, m.y);
                    if (!root.dragging) {
                        if (Math.hypot(p.x - pressAt.x, p.y - pressAt.y) < 8) return;
                        grab = Qt.point(pressAt.x - cell.x, pressAt.y - cell.y);
                        cell.dragX = cell.x;
                        cell.dragY = cell.y;
                        root.dragIndex = cell.index;
                        root.dropSlot = cell.index;
                    }
                    if (cell.isDragged) {
                        cell.dragX = p.x - grab.x;
                        cell.dragY = p.y - grab.y;
                        root.track(p.x, p.y);
                    }
                }
                onPressed: m => pressAt = mapToItem(root, m.x, m.y)
                onReleased: m => {
                    if (cell.isDragged) {
                        if (settle.running) return;
                        if (root.outside) { root.finish(); return; }
                        // Glide into the drop spot (or onto the group tile), then commit.
                        const t = root.slotPos(root.mergeTarget >= 0 ? root.slotOf(root.mergeTarget) : root.dropSlot);
                        settleX.to = t.x;
                        settleY.to = t.y;
                        settle.start();
                        return;
                    }
                    if (m.button === Qt.RightButton) root.menuRequested(cell.index, mapToItem(null, m.x, m.y));
                    else if (containsMouse) root.activated(cell.index);
                }
            }
        }
    }
}
