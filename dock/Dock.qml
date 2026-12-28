import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import org.kde.taskmanager as TM
import qs.theme
import qs.services
import qs.components

// Auto-hide dock: slides up when the pointer touches the bottom edge under it;
// slides away after a short delay.
PanelWindow {
    id: dock
    required property ShellScreen modelData
    readonly property bool primary: modelData.name === Config.mainScreen

    readonly property int panelHeight: 64
    readonly property int gap: 8

    screen: modelData
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 520  // tall enough for the menu and window previews; input is masked
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: primary && (!GameMode.sleeping || panel.opacity > 0.01)
    WlrLayershell.namespace: "obelisk-dock"
    WlrLayershell.layer: WlrLayer.Top

    // ---- visibility -------------------------------------------------------
    property bool menuOpen: false
    readonly property bool pointerIn: rootHover.hovered

    // Name labels: wait until the pointer rests on an icon, then show them
    // instantly while it moves between icons; reset when it leaves the dock.
    property int hoverCount: 0
    readonly property bool anyIconHovered: hoverCount > 0
    property bool labelsArmed: false
    Timer { id: labelDelay; interval: 380; onTriggered: dock.labelsArmed = true }
    onAnyIconHoveredChanged: {
        if (anyIconHovered) { if (!labelsArmed) labelDelay.restart(); }
        else { labelDelay.stop(); labelDisarm.restart(); }
    }
    Timer { id: labelDisarm; interval: 250; onTriggered: if (!dock.anyIconHovered) dock.labelsArmed = false }
    readonly property bool wantShown: !GameMode.sleeping && Welcome.done && (pointerIn || menuOpen)
    property bool shown: false

    onWantShownChanged: {
        if (wantShown) { hideTimer.stop(); shown = true; }
        else hideTimer.restart();
    }
    Timer {
        id: hideTimer
        interval: GameMode.sleeping ? 0 : Config.settings.dockHideDelay
        onTriggered: { dock.shown = false; dock.menuOpen = false; }
    }

    onPointerInChanged: {
        if (!pointerIn) hoverCount = 0;
        if (!pointerIn && menuOpen) menuCloseTimer.restart(); else menuCloseTimer.stop();
    }
    Timer { id: menuCloseTimer; interval: 700; onTriggered: dock.menuOpen = false }

    // ---- window previews --------------------------------------------------
    property real previewX: 0
    property bool previewWanted: false
    readonly property bool previewShown: previewWanted && shown && !menuOpen
    property var pendingPreview: null
    // First one waits for the pointer to rest; after that they follow it.
    Timer { id: previewOpen; interval: dock.previewShown ? 90 : 330; onTriggered: dock.applyPreview() }
    Timer { id: previewClose; interval: 280; onTriggered: if (!previewHover.hovered && !dock.anyIconHovered) dock.previewWanted = false }
    function applyPreview() {
        const p = pendingPreview;
        if (!p || !p.item || !p.item.hovered) return;
        preview.appId = p.appId;
        previewX = p.item.mapToItem(dock.contentItem, p.item.width / 2, 0).x;
        previewWanted = true;
    }
    // Moving to a neighbour, its "entered" comes before this one's "left", so a
    // leave only counts while that icon is still the one being waited for.
    function previewHovered(item) {
        if (item.hovered) {
            previewClose.stop();
            if (item.windows > 0) {
                pendingPreview = { item: item, appId: item.model.AppId };
                previewOpen.restart();
            } else {
                pendingPreview = null;
                previewOpen.stop();
                previewWanted = false;
            }
        } else if (!pendingPreview || pendingPreview.item === item) {
            previewOpen.stop();
            previewClose.restart();
        }
    }
    function closePreview() { previewOpen.stop(); previewWanted = false; }

    mask: Region {
        Region { item: dock.previewShown ? previewZone : nothing }
        Region { item: dock.shown ? hotZone : trigger }
        Region { item: dock.menuOpen ? menu : nothing }
    }

    // ---- tell KWin where each app's icon is (minimize flies there) ----------
    // KWin takes the icon's spot in this window's surface, transforms included, so
    // publish only while the dock is fully shown; KWin keeps the last spot.
    function publishIcons() {
        if (!dock.primary || !dock.shown) return;
        for (let i = 0; i < list.count; i++) {
            const it = list.itemAtIndex(i);
            if (it) tasks.requestPublishDelegateGeometry(tasks.index(i, 0), Qt.rect(0, 0, it.width, it.height), it);
        }
    }
    Timer { id: publishTimer; interval: Theme.anim.slow + 250; onTriggered: dock.publishIcons() }
    onShownChanged: if (shown) publishTimer.restart(); else closePreview()
    Connections {
        target: list
        function onCountChanged() { publishTimer.restart(); }
        function onContentWidthChanged() { publishTimer.restart(); }
    }

    // ---- model ------------------------------------------------------------
    readonly property var taskModel: tasks
    TM.TasksModel {
        id: tasks
        groupMode: TM.TasksModel.GroupApplications
        groupInline: false
        groupingAppIdBlacklist: ["curseforge", "brave-browser"]
        groupingLauncherUrlBlacklist: ["applications:brave-browser.desktop", "applications:curseforge.desktop"]
        sortMode: TM.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        filterByScreen: false
        filterByVirtualDesktop: false
        filterByActivity: false
        Component.onCompleted: launcherList = Config.settings.pinned
        onLauncherListChanged: if (JSON.stringify(launcherList) !== JSON.stringify(Config.settings.pinned)) Config.settings.pinned = launcherList
    }

    function role(i, r) { return tasks.data(tasks.index(i, 0), r); }

    function activate(i) {
        const idx = tasks.index(i, 0);
        if (role(i, TM.AbstractTasksModel.IsLauncher)) { tasks.requestActivate(idx); return; }
        const n = role(i, TM.AbstractTasksModel.IsGroupParent) ? role(i, TM.AbstractTasksModel.ChildCount) : 0;
        if (n > 1) {
            let current = -1;
            for (let c = 0; c < n; c++)
                if (tasks.data(tasks.makeModelIndex(i, c), TM.AbstractTasksModel.IsActive)) current = c;
            tasks.requestActivate(tasks.makeModelIndex(i, (current + 1) % n));
        } else if (role(i, TM.AbstractTasksModel.IsActive)) {
            tasks.requestToggleMinimized(idx);
        } else {
            tasks.requestActivate(idx);
        }
    }

    // Scroll over an icon: step through that app's windows.
    function cycle(i, dir) {
        if (role(i, TM.AbstractTasksModel.IsLauncher)) return;
        const n = role(i, TM.AbstractTasksModel.IsGroupParent) ? role(i, TM.AbstractTasksModel.ChildCount) : 0;
        if (n < 2) { tasks.requestActivate(tasks.index(i, 0)); return; }
        let current = -1;
        for (let c = 0; c < n; c++)
            if (tasks.data(tasks.makeModelIndex(i, c), TM.AbstractTasksModel.IsActive)) current = c;
        tasks.requestActivate(tasks.makeModelIndex(i, (current + dir + n) % n));
    }

    // Drag to reorder: move the model live as the pointer crosses neighbours.
    function dragTo(i, listX) {
        const target = Math.max(0, Math.min(tasks.count - 1, Math.floor(listX / 54)));
        if (target !== i) tasks.move(i, target);
    }

    // Meta+N: show the dock briefly with that icon raised, then activate it.
    property int flashIndex: -1
    Timer { id: flashTimer; interval: 700; onTriggered: { dock.flashIndex = -1; if (!dock.wantShown) hideTimer.restart(); } }
    Connections {
        target: Ui
        function onDockActivate(n) {
            if (n < 1 || n > tasks.count || GameMode.sleeping) return;
            dock.activate(n - 1);
            dock.flashIndex = n - 1;
            hideTimer.stop();
            dock.shown = true;
            flashTimer.restart();
        }
    }

    // Pins changed elsewhere (launcher's "Pin to dock").
    Connections {
        target: Config.settings
        function onPinnedChanged() {
            if (JSON.stringify(tasks.launcherList) !== JSON.stringify(Config.settings.pinned))
                tasks.launcherList = Config.settings.pinned;
        }
    }

    function openMenu(i, item) {
        const idx = tasks.index(i, 0);
        const entries = [];
        const isGroup = role(i, TM.AbstractTasksModel.IsGroupParent);
        const n = isGroup ? role(i, TM.AbstractTasksModel.ChildCount) : (role(i, TM.AbstractTasksModel.IsWindow) ? 1 : 0);
        for (let c = 0; c < n; c++) {
            const w = isGroup ? tasks.makeModelIndex(i, c) : idx;
            entries.push({ text: tasks.data(w, Qt.DisplayRole), active: !!tasks.data(w, TM.AbstractTasksModel.IsActive), action: "window", target: w });
        }
        if (n) entries.push({ separator: true });
        const url = role(i, TM.AbstractTasksModel.LauncherUrlWithoutIcon);
        const pinned = role(i, TM.AbstractTasksModel.HasLauncher);
        entries.push({ text: n ? "New window" : "Open", icon: n ? "plus" : "open", action: "new", target: idx });
        if (url && url.toString()) entries.push({ text: pinned ? "Unpin from dock" : "Pin to dock", icon: pinned ? "unpin" : "pin", action: pinned ? "unpin" : "pin", url: url });
        if (n) entries.push({ text: n > 1 ? "Close all" : "Close", icon: "close", action: "close", target: idx, danger: true });
        if (n) {
            const pids = [];
            for (let c = 0; c < n; c++) {
                const w = isGroup ? tasks.makeModelIndex(i, c) : idx;
                const pid = tasks.data(w, TM.AbstractTasksModel.AppPid);
                if (pid > 0 && pids.indexOf(pid) < 0) pids.push(pid);
            }
            if (pids.length) entries.push({ text: "Force quit", confirm: "Click again to force quit", icon: "kill", action: "kill", pids: pids, danger: true });
        }
        menu.entries = entries;
        const p = item.mapToItem(dock.contentItem, item.width / 2, 0);
        menu.anchorX = p.x;
        menuOpen = true;
    }

    function runMenu(e) {
        menuOpen = false;
        if (e.action === "window") tasks.requestActivate(e.target);
        else if (e.action === "new") tasks.requestNewInstance(e.target);
        else if (e.action === "close") tasks.requestClose(e.target);
        else if (e.action === "pin") tasks.requestAddLauncher(e.url);
        else if (e.action === "unpin") tasks.requestRemoveLauncher(e.url);
        else if (e.action === "kill") Quickshell.execDetached(["kill", "-KILL"].concat(e.pids.map(String)));
    }

    // ---- visuals ----------------------------------------------------------
    Component.onCompleted: shown = wantShown

    // Everything sits in one item so a single hover handler sees the pointer
    // anywhere inside the input region (trigger strip, hot zone or menu).
    Item {
        anchors.fill: parent
        HoverHandler { id: rootHover }

        Item { id: nothing }

        // While shown, input + hover cover the panel plus a margin down to the screen
        // edge. Without the strip below the panel the pointer that revealed the dock
        // (at the very bottom) would sit outside the input region and hide it again.
        Item {
            id: hotZone
            x: panel.x - 16
            y: panel.y - 10
            width: panel.width + 32
            height: dock.height - y
        }

        Item {
            id: trigger
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(panel.width, 360)
            height: 2
        }

        Item {
            id: panel
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - dock.gap
            width: list.contentWidth + 16
            height: dock.panelHeight
            Behavior on width { Anim { duration: Theme.anim.slow } }

            opacity: dock.shown && list.count > 0 ? 1 : 0
            transform: Translate { y: dock.shown ? 0 : dock.panelHeight + dock.gap + 12; Behavior on y { AnimInOut { entering: dock.shown } } }
            Behavior on opacity { AnimInOut { entering: dock.shown } }

            // Background on its own layer so the shadow doesn't clip the icon labels.
            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.lg
                color: Theme.color.surface
                border.width: 1
                border.color: Theme.color.border
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.45)
                    shadowBlur: 0.6
                    shadowVerticalOffset: 3
                    autoPaddingEnabled: true
                }
            }


            ListView {
                id: list
                x: 8
                width: contentWidth
                height: parent.height
                orientation: ListView.Horizontal
                interactive: false
                spacing: 0
                model: tasks

                delegate: DockItem {
                    id: item
                    showLabel: !dock.menuOpen && dock.labelsArmed && windows === 0
                    onHoveredChanged: {
                        dock.hoverCount = Math.max(0, dock.hoverCount + (hovered ? 1 : -1));
                        dock.previewHovered(item);
                    }
                    flash: dock.flashIndex === index
                    z: dragging ? 10 : 0
                    onActivated: { dock.menuOpen = false; dock.closePreview(); dock.activate(index); }
                    onWheelStep: dir => dock.cycle(index, dir)
                    onDragMoved: x => { dock.closePreview(); dock.dragTo(index, x); }
                    onDragEnded: tasks.syncLaunchers()
                    onNewInstance: tasks.requestNewInstance(tasks.index(index, 0))
                    onMenuRequested: { dock.closePreview(); dock.openMenu(index, item); }
                }

                add: Transition {
                    ParallelAnimation {
                        AnimEnter { property: "opacity"; from: 0; to: 1 }
                        AnimEnter { property: "scale"; from: 0.6; to: 1 }
                    }
                }
                remove: Transition {
                    ParallelAnimation {
                        AnimExit { property: "opacity"; to: 0 }
                        AnimExit { property: "scale"; to: 0.6 }
                    }
                }
                // Also finishes the entrance, for apps that open right after each other.
                displaced: Transition {
                    ParallelAnimation {
                        Anim { properties: "x"; duration: Theme.anim.slow }
                        Anim { properties: "opacity,scale"; to: 1 }
                    }
                }
                move: Transition { Anim { properties: "x" } }
                moveDisplaced: Transition { Anim { properties: "x" } }
            }
        }

        // The card plus the gap down to the dock, so the pointer can travel up.
        Item {
            id: previewZone
            x: preview.x
            y: preview.y
            width: preview.width
            height: panel.y - preview.y
        }
        DockPreview {
            id: preview
            HoverHandler {
                id: previewHover
                enabled: dock.previewShown
                onHoveredChanged: if (hovered) previewClose.stop(); else previewClose.restart()
            }
            tasks: dock.taskModel
            shown: dock.previewShown
            maxWidth: dock.width - 32
            x: Math.round(Math.max(8, Math.min(dock.width - width - 8, dock.previewX - width / 2)))
            y: panel.y - height - 10
            onPicked: dock.closePreview()
            onCountChanged: if (count === 0) dock.closePreview()
            Behavior on x { enabled: preview.alive; Anim {} }
        }

        PopMenu {
            id: menu
            property real anchorX: 0
            shown: dock.menuOpen && dock.shown
            x: Math.round(Math.max(8, Math.min(dock.width - width - 8, anchorX - width / 2)))
            y: panel.y - height - 10
            onPicked: e => dock.runMenu(e)
        }
    }
}
