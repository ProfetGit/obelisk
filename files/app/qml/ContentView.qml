import QtQuick
import ObeliskFiles

FocusScope {
    id: root
    required property var ctl
    readonly property var model: ctl.model
    readonly property bool gridMode: Config.viewMode === "grid"
    readonly property real iconSz: Config.iconSize
    readonly property int cellW: Math.max(96, iconSz + 40)
    readonly property int cellH: iconSz + 62
    readonly property real zoomT: Math.max(0, Math.min(1, (iconSz - 64) / 128))
    readonly property int listIconSz: Math.round(22 + zoomT * 18)
    readonly property int rowH: Math.round(28 + zoomT * 20)
    readonly property int headH: gridMode ? 0 : 32
    readonly property Item view: gridMode ? gridL.item : listL.item
    readonly property Item viewHost: gridMode ? gridL : listL
    readonly property real vx: viewHost.x
    readonly property real vy: viewHost.y
    readonly property int cols: Math.max(1, Math.floor(Math.max(1, gridMode && view ? view.width : width) / cellW))
    property int cur: -1
    property bool showCur: false
    property int hoverRow: -1
    property int dropRow: -1
    property int renameRow: -1
    property int navDir: 1
    property point lastMouse: Qt.point(-1, -1)
    property bool navPending: false
    signal contextRequested(int row, real x, real y)
    signal activated(int row)
    signal focusRequested()

    clip: true

    function hit(x, y) {
        const v = view;
        if (!v) return -1;
        const n = model.count;
        if (gridMode) {
            const cx = x - root.vx + v.contentX, cy = y - root.vy + v.contentY;
            if (cx < 0 || cy < 0) return -1;
            const c = Math.floor(cx / cellW), r = Math.floor(cy / cellH);
            if (c >= cols) return -1;
            const i = r * cols + c;
            if (i >= n) return -1;
            const lx = cx - c * cellW, ly = cy - r * cellH;
            if (lx < 3 || lx > cellW - 3 || ly < 3 || ly > cellH - 3) return -1;
            return i;
        }
        const cy = y - root.vy + v.contentY;
        if (cy < 0 || y < root.vy) return -1;
        const i = Math.floor(cy / rowH);
        return i >= 0 && i < n ? i : -1;
    }

    function rowsInRect(x0, y0, x1, y1) {
        const out = [];
        const n = model.count;
        if (gridMode) {
            const c0 = Math.max(0, Math.floor((x0 - 3) / cellW)), c1 = Math.min(cols - 1, Math.floor((x1 + 3) / cellW));
            const r0 = Math.max(0, Math.floor((y0 - 3) / cellH)), r1 = Math.floor((y1 + 3) / cellH);
            for (let r = r0; r <= r1; r++)
                for (let c = c0; c <= c1; c++) {
                    const i = r * cols + c;
                    if (i >= n) continue;
                    const tx = c * cellW + 3, ty = r * cellH + 3;
                    if (x1 >= tx && x0 <= tx + cellW - 6 && y1 >= ty && y0 <= ty + cellH - 6) out.push(i);
                }
        } else {
            const r0 = Math.max(0, Math.floor(y0 / rowH)), r1 = Math.min(n - 1, Math.floor(y1 / rowH));
            for (let r = r0; r <= r1; r++) out.push(r);
        }
        return out;
    }

    function reveal(row) {
        if (row < 0 || !view) return;
        scrollAnim.stop();
        view.positionViewAtIndex(row, gridMode ? GridView.Contain : ListView.Contain);
        cur = row;
    }

    function step(kind, extend) {
        const n = model.count;
        if (n === 0) return;
        let i = cur < 0 ? (kind === "up" || kind === "left" || kind === "end" ? n : -1) : cur;
        const pageRows = Math.max(1, Math.floor(view.height / (gridMode ? cellH : rowH)) - 1);
        if (kind === "down") i = gridMode ? i + cols : i + 1;
        else if (kind === "up") i = gridMode ? i - cols : i - 1;
        else if (kind === "right") i = gridMode ? i + 1 : i;
        else if (kind === "left") i = gridMode ? i - 1 : i;
        else if (kind === "home") i = 0;
        else if (kind === "end") i = n - 1;
        else if (kind === "pgdn") i = i + pageRows * (gridMode ? cols : 1);
        else if (kind === "pgup") i = i - pageRows * (gridMode ? cols : 1);
        if (cur < 0 && i < 0) i = 0;
        i = Math.max(0, Math.min(n - 1, i));
        if (gridMode && (kind === "down") && i === cur) return;
        showCur = true;
        model.click(i, false, extend);
        reveal(i);
    }

    function startRename(row) {
        if (row < 0 || ctl.isTrash) return;
        reveal(row);
        renameRow = row;
    }
    function commitRename(row, text) {
        renameRow = -1;
        const info = model.info(row);
        if (info.name !== undefined && text !== info.name) ctl.renameTo(row, text);
        focusRequested();
    }
    function cancelRename() {
        renameRow = -1;
        focusRequested();
    }

    function scrollBy(dy) {
        const v = view;
        if (!v) return;
        const maxY = Math.max(0, v.contentHeight - v.height);
        const base = scrollAnim.running ? scrollAnim.to : v.contentY;
        const to = Math.max(0, Math.min(maxY, base + dy));
        scrollAnim.stop();
        scrollAnim.target = v;
        scrollAnim.to = to;
        scrollAnim.start();
    }
    NumberAnimation { id: scrollAnim; property: "contentY"; duration: Math.round(170 / Theme.speed); easing.type: Easing.OutCubic }

    function wheelScroll(ev) {
        if (ev.modifiers & Qt.ControlModifier) {
            if (ev.angleDelta.y !== 0) Config.iconSize = Config.iconSize + (ev.angleDelta.y > 0 ? 16 : -16);
        } else if (ev.angleDelta.y !== 0 && ev.angleDelta.y % 120 === 0) scrollBy(-ev.angleDelta.y * 0.75);
        else if (view) {
            scrollAnim.stop();
            const dy = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : ev.angleDelta.y * 0.75;
            view.contentY = Math.max(0, Math.min(Math.max(0, view.contentHeight - view.height), view.contentY - dy));
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        NumberAnimation { id: enterAnim; target: stage; property: "opacity"; from: 0.82; to: 1; duration: 90; easing.type: Easing.OutQuad }

        Loader {
            id: gridL
            active: root.gridMode
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 6
            sourceComponent: GridView {
                id: gv
                interactive: false
                clip: true
                cellWidth: root.cellW
                cellHeight: root.cellH
                model: root.model
                cacheBuffer: 600
                boundsBehavior: Flickable.StopAtBounds
                delegate: GridTile { host: root }
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.anim.med } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.anim.fast } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: Theme.anim.med; easing.type: Easing.OutCubic } }
                onContentYChanged: root.refreshHover()
                Component.onCompleted: positionViewAtBeginning()
            }
        }
        Item {
            anchors.fill: parent
            visible: !root.gridMode
            ListHeader { id: lh; width: parent.width; ctl: root.ctl; visible: !root.gridMode }
            Loader {
                id: listL
                active: !root.gridMode
                x: 0
                y: root.headH
                width: parent.width
                height: parent.height - root.headH
                sourceComponent: ListView {
                    id: lv
                    interactive: false
                    clip: true
                    model: root.model
                    cacheBuffer: 600
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: ListRow { host: root }
                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.anim.med } }
                    remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.anim.fast } }
                    displaced: Transition { NumberAnimation { property: "y"; duration: Theme.anim.med; easing.type: Easing.OutCubic } }
                    onContentYChanged: root.refreshHover()
                }
            }
        }
    }

    function refreshHover() {
        if (lastMouse.x >= 0 && !input.pressed) hoverRow = hit(lastMouse.x, lastMouse.y);
    }

    Connections {
        target: root.ctl
        function onNavigated(d) { root.navDir = d; root.navPending = true; root.cur = -1; root.showCur = false; root.renameRow = -1; navFail.restart(); }
        function onRenameRow(row) { root.startRename(row); }
    }
    Timer { id: navFail; interval: 700; onTriggered: root.navPending = false }
    Connections {
        target: root.model
        function onListingReady() {
            if (root.navPending) {
                navFail.stop();
                root.navPending = false;
                enterAnim.restart();
                if (root.view) root.view.contentY = 0;
            }
        }
        function onRevealRequested(row) { Qt.callLater(() => root.reveal(row)); }
    }

    EmptyState {
        anchors.fill: parent
        anchors.topMargin: root.headH
        visible: root.model.count === 0 && !root.model.loading && !root.navPending
        readonly property bool searching: root.ctl.searchText.trim() !== ""
        glyph: root.model.error !== "" ? "warning2" : searching ? "search" : root.ctl.isTrash ? "trash" : "emptyFolder"
        text: root.model.error !== "" ? "Can't open this folder"
            : searching ? "No results for “" + root.ctl.searchText.trim() + "”"
            : root.ctl.isTrash ? "Trash is empty" : "This folder is empty"
        hint: root.model.error !== "" ? root.model.error : (searching && !root.ctl.recursiveSearch ? "Press Enter to search subfolders" : "")
    }

    Scrollbar { view: root.view; topInset: root.headH; z: 6 }

    Rectangle {
        id: band
        visible: input.banding
        color: Theme.color.accentSoft
        border.width: 1
        border.color: Theme.color.accent
        radius: 3
        z: 5
    }

    Item {
        id: dragProxy
        width: 1
        height: 1
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        Drag.hotSpot: Qt.point(32, 32)
        Drag.onDragFinished: dropAction => { Drag.active = false; input.dragStarted = false; }
    }

    MouseArea {
        id: input
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property int pressRow: -1
        property bool pressWasSelected: false
        property bool dragStarted: false
        property bool banding: false
        property point pressPos
        property point bandStart
        property bool additive: false

        function bandUpdate(x, y) {
            const v = root.view;
            const px = Math.max(root.vx, Math.min(root.vx + v.width, x)), py = Math.max(root.vy, Math.min(root.vy + v.height, y));
            const x0 = Math.min(bandStart.x, px - root.vx + v.contentX), x1 = Math.max(bandStart.x, px - root.vx + v.contentX);
            const y0 = Math.min(bandStart.y, py - root.vy + v.contentY), y1 = Math.max(bandStart.y, py - root.vy + v.contentY);
            band.x = x0 - v.contentX + root.vx;
            band.y = y0 - v.contentY + root.vy;
            band.width = x1 - x0;
            band.height = y1 - y0;
            root.model.setSelectionRows(root.rowsInRect(x0, y0, x1, y1), additive);
            if (y > root.vy + v.height - 24) autoScroll.dir = 1;
            else if (y < root.vy + 24) autoScroll.dir = -1;
            else autoScroll.dir = 0;
        }

        onPressed: m => {
            // This area overlaps the list header (for selection banding below it); let
            // clicks on the header itself fall through to its own sort-column buttons.
            if (!root.gridMode && m.y < root.headH) { m.accepted = false; return; }
            root.focusRequested();
            const i = root.hit(m.x, m.y);
            if (root.renameRow >= 0) {
                if (i === root.renameRow) { m.accepted = false; return; }
                root.renameRow = -1;
            }
            pressPos = Qt.point(m.x, m.y);
            dragStarted = false;
            const ctrl = (m.modifiers & Qt.ControlModifier) !== 0, shift = (m.modifiers & Qt.ShiftModifier) !== 0;
            if (m.button === Qt.RightButton) {
                if (i >= 0) {
                    if (!root.model.isSelected(i)) root.model.click(i, false, false);
                    root.cur = i;
                } else root.model.clearSelection();
                root.contextRequested(i, m.x, m.y);
                pressRow = -1;
                return;
            }
            if (m.button === Qt.MiddleButton) {
                if (i >= 0) { const inf = root.model.info(i); if (inf.isDir) root.ctl.newWindowAt(inf.path); }
                pressRow = -1;
                return;
            }
            if (i >= 0) {
                pressRow = i;
                if (!root.model.isSelected(i) || ctrl || shift) { root.model.click(i, ctrl, shift); pressWasSelected = false; }
                else pressWasSelected = true;
                root.cur = i;
                root.showCur = false;
            } else {
                pressRow = -1;
                additive = ctrl || shift;
                if (!additive) root.model.clearSelection();
                root.model.beginBand();
                const v = root.view;
                bandStart = Qt.point(m.x - root.vx + v.contentX, m.y - root.vy + v.contentY);
            }
        }
        onPositionChanged: m => {
            root.lastMouse = Qt.point(m.x, m.y);
            if (!pressed) { root.hoverRow = root.hit(m.x, m.y); return; }
            if (pressRow >= 0) {
                if (!dragStarted && root.renameRow < 0 && Math.hypot(m.x - pressPos.x, m.y - pressPos.y) > 8) {
                    dragStarted = true;
                    const inf = root.model.info(pressRow);
                    dragProxy.Drag.mimeData = { "text/uri-list": root.ctl.dragUriList() };
                    dragProxy.Drag.imageSource = "image://icon/" + inf.iconName + "?6";
                    dragProxy.Drag.active = true;
                }
            } else if (pressed && (m.buttons & Qt.LeftButton)) {
                if (!banding && Math.hypot(m.x - pressPos.x, m.y - pressPos.y) > 4) banding = true;
                if (banding) bandUpdate(m.x, m.y);
                lastBand = Qt.point(m.x, m.y);
            }
        }
        property point lastBand
        onReleased: m => {
            if (pressRow >= 0 && pressWasSelected && !dragStarted && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                root.model.click(pressRow, false, false);
            banding = false;
            autoScroll.dir = 0;
            pressRow = -1;
        }
        onCanceled: { banding = false; autoScroll.dir = 0; pressRow = -1; }
        onExited: { root.hoverRow = -1; root.lastMouse = Qt.point(-1, -1); }
        onWheel: ev => root.wheelScroll(ev)
        onDoubleClicked: m => {
            if (m.button !== Qt.LeftButton) return;
            const i = root.hit(m.x, m.y);
            if (i >= 0) { root.ctl.openRow(i); root.activated(i); }
        }
    }
    Timer {
        id: autoScroll
        property int dir: 0
        interval: 16
        repeat: true
        running: dir !== 0 && input.banding
        onTriggered: {
            const v = root.view;
            v.contentY = Math.max(0, Math.min(Math.max(0, v.contentHeight - v.height), v.contentY + dir * 14));
            input.bandUpdate(input.lastBand.x, input.lastBand.y);
        }
    }

    DropArea {
        id: dropArea
        anchors.fill: parent
        keys: ["text/uri-list"]
        onPositionChanged: drag => {
            const i = root.hit(drag.x, drag.y);
            root.dropRow = (i >= 0 && root.model.info(i).isDir && !root.model.isSelected(i)) ? i : -1;
        }
        onExited: root.dropRow = -1
        onDropped: drop => {
            if (!drop.hasUrls) return;
            const dest = root.dropRow >= 0 ? root.model.info(root.dropRow).path : root.ctl.path;
            root.ctl.dropUrls(drop.urls, dest, drop.proposedAction);
            drop.accept(Qt.CopyAction);
            root.dropRow = -1;
        }
    }
}
