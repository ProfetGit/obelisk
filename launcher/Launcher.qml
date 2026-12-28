import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// Search first; an empty search shows frequent apps and every app as a grid.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool want: Ui.open === "launcher" && modelData.name === Config.mainScreen
    readonly property bool searching: input.text.trim() !== ""
    readonly property int cols: 6

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: want || card.opacity > 0.01
    WlrLayershell.namespace: "obelisk-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    component SectionLabel: StyledText {
        leftPadding: 12
        topPadding: 10
        bottomPadding: 4
        font.pixelSize: Theme.font.xs
        font.weight: Font.DemiBold
        font.letterSpacing: 0.6
        color: Theme.color.textFaint
    }

    property int sel: 0
    // Category filter for the grid ("" = everything, with favourites on top).
    readonly property var categoryDefs: [
        { label: "Internet", cats: ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging"] },
        { label: "Games", cats: ["Game"] },
        { label: "Media", cats: ["AudioVideo", "Audio", "Video", "Music", "Player"] },
        { label: "Graphics", cats: ["Graphics", "3DGraphics", "2DGraphics", "Photography"] },
        { label: "Office", cats: ["Office", "WordProcessor", "Spreadsheet"] },
        { label: "Development", cats: ["Development", "IDE"] },
        { label: "System", cats: ["System", "Settings", "Monitor", "PackageManager", "TerminalEmulator"] },
        { label: "Utilities", cats: ["Utility", "Accessories", "Archiving", "FileTools"] }
    ]
    function inCategory(app, def) { return (app.categories || []).some(c => def.cats.indexOf(c) >= 0); }
    readonly property var categories: categoryDefs.filter(d => Search.apps.some(a => inCategory(a, d)))
    property string category: ""
    readonly property var gridApps: {
        const d = categoryDefs.find(c => c.label === category);
        return d ? Search.apps.filter(a => inCategory(a, d)) : Search.apps;
    }

    readonly property var favs: category ? [] : Search.favourites
    readonly property var freq: category ? [] : Search.frequent.slice(0, cols)
    // Cells above "All apps": favourites, then one row of frequent apps.
    readonly property var top: favs.concat(freq)

    // Group pop-up: index into favs, -1 when closed.
    property int openGroup: -1
    property int groupSel: 0
    readonly property var groupItem: openGroup >= 0 && favs[openGroup] && favs[openGroup].kind === "group" ? favs[openGroup] : null
    // Kept while the pop-up fades out so its content doesn't vanish first.
    property var shownGroup: null
    onGroupItemChanged: {
        if (groupItem) shownGroup = groupItem;
        else openGroup = -1;
    }

    function activateFav(i) {
        const it = favs[i];
        if (!it) return;
        if (it.kind === "group") { groupSel = 0; openGroup = i; return; }
        Search.launchApp(it.entry);
        close();
    }
    readonly property var grid: gridLoader.item

    Timer { id: keepAlive; interval: 180000 }

    Connections {
        target: Ui
        function onLauncherQueryChanged() { if (win.want && Ui.launcherQuery) { input.text = Ui.launcherQuery; Ui.launcherQuery = ""; } }
    }

    onWantChanged: {
        if (!want) { keepAlive.restart(); menuOpen = false; openGroup = -1; }
        if (want) {
            input.text = Ui.launcherQuery;
            Ui.launcherQuery = "";
            category = "";
            sel = 0;
            if (grid) grid.positionViewAtBeginning();
            input.forceActiveFocus();
            Search.refreshGames();
        }
    }

    function close() { Ui.close(); }

    function launchSelected(alt) {
        if (searching) {
            const item = Search.results[list.currentIndex];
            if (!item || item.kind === "header") return;
            if (item.confirm && armedKey !== item.key) { armedKey = item.key; return; }
            armedKey = "";
            Search.launch(item, alt);
        } else if (groupItem) {
            const e = groupItem.entries[groupSel];
            if (!e) return;
            Search.launchApp(e);
        } else if (sel < favs.length) {
            activateFav(sel);
            return;
        } else {
            const e = sel < top.length ? top[sel] : gridApps[sel - top.length];
            if (!e) return;
            Search.launchApp(e);
        }
        close();
    }

    function moveGrid(d) { select(sel + d); }
    // Up and Down keep the column, also from one section into the next.
    function moveRow(dir) {
        const sizes = [favs.length, freq.length, gridApps.length];
        let s = 0, start = 0;
        while (s < 2 && sel >= start + sizes[s]) { start += sizes[s]; s++; }
        const i = sel - start, to = i + dir * cols;
        if (to >= 0 && to < sizes[s]) { select(start + to); return; }
        const lastRow = n => Math.floor((n - 1) / cols);
        if (dir > 0 && Math.floor(i / cols) < lastRow(sizes[s])) { select(start + sizes[s] - 1); return; }
        let n = s + dir;
        while (n >= 0 && n <= 2 && sizes[n] === 0) n += dir;
        if (n < 0 || n > 2) return;
        const first = sizes.slice(0, n).reduce((a, b) => a + b, 0);
        const row = dir > 0 ? 0 : lastRow(sizes[n]);
        select(first + Math.min(sizes[n] - 1, row * cols + i % cols));
    }
    function select(i) {
        sel = Math.max(0, Math.min(top.length + gridApps.length - 1, i));
        if (!grid) return;
        if (sel < top.length + cols) grid.positionViewAtBeginning();
        else grid.positionViewAtIndex(sel - top.length, GridView.Contain);
    }

    // A result that needs a second Enter/click (restart, shut down, log out).
    property string armedKey: ""
    Connections {
        target: list
        function onCurrentIndexChanged() { win.armedKey = ""; }
    }

    property var menuCtx: null
    property bool menuOpen: false

    function showMenu(entries, at, ctx) {
        menuCtx = ctx;
        appMenu.entries = entries;
        const p = card.mapFromItem(null, at.x, at.y);
        appMenu.x = Math.min(p.x, card.width - appMenu.width - 8);
        appMenu.y = Math.min(p.y + 4, card.height - appMenu.height - 8);
        menuOpen = true;
    }

    // Open, the app's own actions (e.g. "New private window"), then pin/favourite/hide/uninstall.
    function appMenuEntries(entry, extra) {
        const e = [{ text: "Open", icon: "open", action: "open" }];
        const acts = Array.from(entry.actions || []);
        for (let i = 0; i < acts.length && i < 6; i++) e.push({ text: acts[i].name, icon: "plus", action: "appaction", index: i });
        e.push({ separator: true });
        e.push(Search.isPinned(entry.id)
            ? { text: "Unpin from dock", icon: "unpin", action: "unpin" }
            : { text: "Pin to dock", icon: "pin", action: "pin" });
        for (const x of extra) e.push(x);
        e.push(Search.isHidden(entry.id)
            ? { text: "Show in launcher", icon: "open", action: "unhide" }
            : { text: "Hide from launcher", icon: "close", action: "hide" });
        const uninst = Search.uninstallInfo(entry.id);
        if (uninst) {
            e.push({ separator: true });
            e.push({ text: "Uninstall", confirm: "Click again to uninstall", icon: "trash", action: "uninstall", info: uninst, danger: true });
        }
        return e;
    }

    // Any app outside favourites (frequent, all apps, search results).
    function openAppMenu(entry, at) {
        if (!entry) return;
        showMenu(appMenuEntries(entry, [Search.isFavourite(entry.id)
            ? { text: "Remove from favourites", icon: "starFilled", action: "unfav" }
            : { text: "Add to favourites", icon: "star", action: "fav" }]), at, { entry: entry });
    }

    function openFavMenu(i, at) {
        const it = favs[i];
        if (!it) return;
        if (it.kind === "group") {
            showMenu([
                { text: "Open group", icon: "open", action: "opengroup" },
                { text: "Rename", icon: "edit", action: "rename" },
                { text: "Ungroup", icon: "ungroup", action: "ungroup" },
                { text: "Remove group from favourites", icon: "close", action: "removegroup", danger: true }
            ], at, { index: i });
        } else {
            showMenu(appMenuEntries(it.entry, [{ text: "Remove from favourites", icon: "starFilled", action: "unfav" }]), at, { entry: it.entry });
        }
    }

    function openGroupAppMenu(j, at) {
        const g = groupItem;
        if (!g || !g.entries[j]) return;
        showMenu(appMenuEntries(g.entries[j], [
            { text: "Take out of group", icon: "ungroup", action: "outofgroup" },
            { text: "Remove from favourites", icon: "starFilled", action: "unfav" }
        ]), at, { entry: g.entries[j], index: openGroup });
    }

    function runAppMenu(e) {
        menuOpen = false;
        const c = menuCtx;
        if (!c) return;
        if (e.action === "open") { Search.launchApp(c.entry); close(); }
        else if (e.action === "fav") {
            const id = c.entry.id;
            Search.toggleFavourite(id);
            // The favourites row grows above the grid: scroll up so the change is seen.
            Qt.callLater(() => {
                const i = favs.findIndex(a => a.kind === "app" && a.key === id);
                sel = Math.max(0, i);
                if (grid) grid.positionViewAtBeginning();
            });
        }
        else if (e.action === "unfav") Search.removeFavourite(c.entry.id);
        else if (e.action === "opengroup") activateFav(c.index);
        else if (e.action === "rename") { activateFav(c.index); Qt.callLater(() => groupTitle.forceActiveFocus()); }
        else if (e.action === "ungroup") Search.ungroup(c.index);
        else if (e.action === "removegroup") {
            for (const en of favs[c.index].entries) Search.removeFavourite(en.id);
        }
        else if (e.action === "outofgroup") Search.removeFromGroup(c.index, c.entry.id);
        else if (e.action === "appaction") { Array.from(c.entry.actions)[e.index].execute(); close(); }
        else if (e.action === "pin") Search.setPinned(c.entry.id, true);
        else if (e.action === "unpin") Search.setPinned(c.entry.id, false);
        else if (e.action === "hide" || e.action === "unhide") {
            const y = grid ? grid.contentY : 0;
            Search.setHidden(c.entry.id, e.action === "hide");
            if (grid) {
                sel = Math.min(sel, Math.max(0, top.length + gridApps.length - 1));
                grid.restoreY(y);
            }
        }
        else if (e.action === "uninstall") {
            const entry = c.entry;
            close();
            Search.uninstallApp(entry, e.info);
        }
    }

    function firstResult() {
        const r = Search.results;
        for (let i = 0; i < r.length; i++) if (r[i].kind !== "header") return i;
        return -1;
    }

    function moveList(d) {
        const r = Search.results;
        let i = list.currentIndex + d;
        while (i >= 0 && i < r.length && r[i].kind === "header") i += d;
        if (i >= 0 && i < r.length) pickResult(i);
        if (i <= firstResult()) list.positionViewAtBeginning();
    }

    // The result chosen with the arrows or the pointer, kept when slower results
    // (files, sums) join the list; "" = the first one.
    property string pickedKey: ""
    property string pickedFor: ""
    function resultKey(r) { return r ? r.key + (r.path ?? "") : ""; }
    function pickResult(i) {
        list.currentIndex = i;
        pickedKey = resultKey(Search.results[i]);
        pickedFor = Search.query;
    }

    function cellAt(i) {
        if (!grid) return null;
        if (i < top.length) {
            const h = grid.headerItem;
            if (!h) return null;
            return i < favs.length ? h.favGrid.itemAt(i) : h.freqRep.itemAt(i - favs.length);
        }
        return grid.itemAtIndex(i - top.length);
    }

    Connections {
        target: Search
        function onResultsChanged() {
            const kept = win.pickedKey && win.pickedFor === Search.query ? Search.results.findIndex(r => win.resultKey(r) === win.pickedKey) : -1;
            if (kept < 0) win.pickedKey = "";
            list.currentIndex = kept >= 0 ? kept : win.firstResult();
            win.armedKey = "";
        }
    }

    // Dim the desktop; click anywhere outside to close.
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: win.want ? 0.38 : 0
        Behavior on opacity { AnimInOut { entering: win.want } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }
    }

    Item {
        id: card
        width: 720
        height: 580
        x: Math.round((parent.width - width) / 2)
        y: Math.round(parent.height * 0.17)
        transformOrigin: Item.Top
        // While it glides in/out, draw the card as one picture so text moves
        // smoothly instead of snapping pixel by pixel; crisp again once settled.
        layer.enabled: opacity < 1 || scale < 1
        layer.smooth: true
        opacity: win.want ? 1 : 0
        scale: win.want ? 1 : 0.97
        transform: Translate { y: win.want ? 0 : 10; Behavior on y { AnimInOut { entering: win.want } } }
        Behavior on opacity { AnimInOut { entering: win.want } }
        Behavior on scale { AnimInOut { entering: win.want } }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg + 2
            color: Theme.color.surface
            border.width: 1
            border.color: Theme.color.border
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.6)
                shadowBlur: 0.9
                shadowVerticalOffset: 10
                autoPaddingEnabled: true
            }
        }

        MouseArea { anchors.fill: parent; onClicked: win.menuOpen = false }

        // ---- search field ----
        Item {
            id: field
            width: parent.width
            height: 60

            Icon {
                x: 22
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 18
                color: input.text ? Theme.color.text : Theme.color.textFaint
            }

            TextInput {
                id: input
                x: 54
                width: parent.width - 54 - 22
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.color.text
                font.family: Theme.font.family
                font.pixelSize: 18
                selectionColor: Theme.color.accentSoft
                selectedTextColor: Theme.color.text
                cursorDelegate: Rectangle {
                    width: 2
                    color: Theme.color.accent
                    radius: 1
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: input.activeFocus
                        PauseAnimation { duration: 500 }
                        Anim { to: 0.15; duration: 350 }
                        PauseAnimation { duration: 250 }
                        Anim { to: 1; duration: 350 }
                    }
                }
                clip: true
                onTextChanged: { Search.query = text; win.menuOpen = false; }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !input.text
                    text: "Search apps, games, files, or type math"
                    color: Theme.color.textFaint
                    font.pixelSize: 18
                }

                Keys.onPressed: e => {
                    const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
                    if (e.key === Qt.Key_Escape) {
                        if (win.menuOpen) win.menuOpen = false;
                        else if (win.groupItem) win.openGroup = -1;
                        else if (input.text) input.text = ""; else win.close();
                    } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                        win.launchSelected(shift);
                    } else if (win.groupItem && !win.searching) {
                        const n = win.groupItem.entries.length;
                        const d = e.key === Qt.Key_Right || e.key === Qt.Key_Tab ? 1
                                : e.key === Qt.Key_Left || e.key === Qt.Key_Backtab ? -1
                                : e.key === Qt.Key_Down ? groupGrid.cols : e.key === Qt.Key_Up ? -groupGrid.cols : 0;
                        if (!d) return;
                        win.groupSel = Math.max(0, Math.min(n - 1, win.groupSel + d));
                    } else if (win.searching) {
                        if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) win.moveList(1);
                        else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) win.moveList(-1);
                        else if (e.key === Qt.Key_PageDown) for (let k = 0; k < 5; k++) win.moveList(1);
                        else if (e.key === Qt.Key_PageUp) for (let k = 0; k < 5; k++) win.moveList(-1);
                        else return;
                    } else {
                        if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) win.moveGrid(1);
                        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) win.moveGrid(-1);
                        else if (e.key === Qt.Key_Down) win.moveRow(1);
                        else if (e.key === Qt.Key_Up) win.moveRow(-1);
                        else if (e.key === Qt.Key_PageDown) for (let k = 0; k < 4; k++) win.moveRow(1);
                        else if (e.key === Qt.Key_PageUp) for (let k = 0; k < 4; k++) win.moveRow(-1);
                        else if (e.key === Qt.Key_Home) win.select(0);
                        else if (e.key === Qt.Key_End) win.select(win.top.length + win.gridApps.length - 1);
                        else return;
                    }
                    e.accepted = true;
                }
            }
        }

        Rectangle { y: field.height; width: parent.width; height: 1; color: Theme.color.border }

        Item {
            id: body
            y: field.height + 1
            width: parent.width
            height: parent.height - y
            clip: true

            // ---- grid mode: only visible cells exist, and the whole grid is
            // released a few minutes after the launcher closes ----
            Loader {
                id: gridLoader
                anchors.fill: parent
                active: win.want || keepAlive.running
                sourceComponent: Component {
                    GridView {
                        id: grid
                        anchors.fill: parent
                        anchors.margins: 8
                        cellWidth: width / win.cols
                        cellHeight: 104
                        model: win.gridApps
                        cacheBuffer: 208
                        boundsBehavior: Flickable.StopAtBounds
                        opacity: win.searching ? 0 : 1
                        visible: opacity > 0
                        Behavior on opacity { Anim { duration: Theme.anim.fast } }
                        Behavior on contentY { id: scrollBehavior; Anim {} }

                        function restoreY(y) {
                            const maxY = Math.max(originY, originY + contentHeight - height);
                            scrollBehavior.enabled = false;
                            contentY = Math.max(originY, Math.min(y, maxY));
                            scrollBehavior.enabled = true;
                        }

                        header: Column {
                            property alias favGrid: favArrange
                            property alias freqRep: freqRepeater
                            width: grid.width

                            // Category chips.
                            Flow {
                                width: parent.width
                                leftPadding: 10
                                rightPadding: 10
                                topPadding: 6
                                bottomPadding: 2
                                spacing: 6
                                Repeater {
                                    model: [{ label: "All" }].concat(win.categories)
                                    Rectangle {
                                        id: chip
                                        required property var modelData
                                        readonly property bool on: (win.category || "All") === modelData.label
                                        height: 28
                                        width: chipText.implicitWidth + 24
                                        radius: Theme.radius.full
                                        color: on ? Theme.color.accentSoft : chipMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                                        border.width: 1
                                        border.color: on ? Qt.alpha(Theme.color.accent, 0.45) : Theme.color.border
                                        Behavior on color { HoverColor { entering: chip.on || chipMouse.containsMouse } }
                                        Behavior on border.color { HoverColor { entering: chip.on } }
                                        StyledText {
                                            id: chipText
                                            anchors.centerIn: parent
                                            text: chip.modelData.label
                                            font.pixelSize: Theme.font.sm
                                            font.weight: chip.on ? Font.Medium : Font.Normal
                                            color: chip.on ? Theme.color.text : Theme.color.textDim
                                        }
                                        MouseArea {
                                            id: chipMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.category = chip.modelData.label === "All" ? "" : chip.modelData.label;
                                                win.sel = 0;
                                                grid.positionViewAtBeginning();
                                            }
                                        }
                                    }
                                }
                            }

                            SectionLabel { text: "FAVOURITES"; visible: win.favs.length > 0 }
                            ArrangeGrid {
                                id: favArrange
                                cols: win.cols
                                cellW: grid.cellWidth
                                cellH: 104
                                items: win.favs
                                selected: win.sel < win.favs.length ? win.sel : -1
                                onHoveredIndex: i => win.sel = i
                                onActivated: i => { win.sel = i; win.activateFav(i); }
                                onMenuRequested: (i, at) => win.openFavMenu(i, at)
                                onMoved: (from, to) => { Search.moveFavourite(from, to); win.sel = to; }
                                onMerged: (from, onto) => { Search.groupFavourites(from, onto); win.sel = onto > from ? onto - 1 : onto; }
                            }
                            SectionLabel { text: "FREQUENT"; visible: win.freq.length > 0 }
                            Row {
                                Repeater {
                                    id: freqRepeater
                                    model: win.freq
                                    AppCell {
                                        required property int index
                                        required property var modelData
                                        width: grid.cellWidth
                                        height: 104
                                        entry: modelData
                                        selected: win.sel === index + win.favs.length
                                        onHovered: win.sel = index + win.favs.length
                                        onClicked: { win.sel = index + win.favs.length; win.launchSelected(false); }
                                        onMenuRequested: at => win.openAppMenu(modelData, at)
                                    }
                                }
                            }
                            SectionLabel { text: win.category ? win.category.toUpperCase() : "ALL APPS" }
                        }

                        delegate: AppCell {
                            required property int index
                            required property var modelData
                            width: grid.cellWidth
                            height: 104
                            entry: modelData
                            selected: win.sel === index + win.top.length
                            onHovered: win.sel = index + win.top.length
                            onClicked: { win.sel = index + win.top.length; win.launchSelected(false); }
                            onMenuRequested: at => win.openAppMenu(modelData, at)
                        }

                        Rectangle {
                            id: gridHighlight
                            parent: grid.contentItem
                            readonly property Item target: (win.want, grid.count, grid.headerItem, grid.contentY, win.cellAt(win.sel))
                            // Delegates live in contentItem, so their x/y are already in its coordinates;
                        // header cells sit in a Row inside the header.
                        readonly property point pos: !target ? Qt.point(0, 0)
                            : target.parent === grid.contentItem ? Qt.point(target.x, target.y)
                            : Qt.point(grid.headerItem.x + target.parent.x + target.x, grid.headerItem.y + target.parent.y + target.y)
                            x: pos.x + 4
                            y: pos.y + 4
                            width: grid.cellWidth - 8
                            height: 96
                            radius: Theme.radius.md
                            color: Theme.color.surface3
                            // Glides between cells; appears in place (no slide in from a stale spot).
                            property bool glide: false
                            onTargetChanged: { if (!target) glide = false; else Qt.callLater(() => gridHighlight.glide = true); }
                            opacity: target ? 1 : 0
                            scale: target ? 1 : 0.94
                            Behavior on x { enabled: gridHighlight.glide; SnapAnim {} }
                            Behavior on y { enabled: gridHighlight.glide; SnapAnim {} }
                            Behavior on opacity { SnapAnim { entering: gridHighlight.target !== null } }
                            Behavior on scale { SnapAnim { entering: gridHighlight.target !== null } }
                        }
                    }
                }
            }

            // ---- search mode ----
            ListView {
                id: list
                anchors.fill: parent
                anchors.margins: 8
                opacity: win.searching ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { Anim { duration: Theme.anim.fast } }
                model: Search.results
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                // Own highlight instead of ListView's built-in smoothed one: same quick
                // glide as the app grid.
                highlightFollowsCurrentItem: false
                highlight: Rectangle {
                    id: listHighlight
                    width: list.width
                    readonly property Item cur: list.currentItem
                    y: cur ? cur.y : 0
                    height: cur ? cur.height : 0
                    radius: Theme.radius.md
                    color: Theme.color.surface3
                    opacity: cur && list.currentIndex >= 0 ? 1 : 0
                    property bool glide: false
                    onCurChanged: { if (!cur) glide = false; else glideOn.restart(); }
                    Timer { id: glideOn; interval: 0; onTriggered: listHighlight.glide = true }
                    Behavior on y { enabled: listHighlight.glide; SnapAnim {} }
                    Behavior on height { enabled: listHighlight.glide; SnapAnim {} }
                    Behavior on opacity { SnapAnim {} }
                }

                delegate: Loader {
                    id: slot
                    required property var modelData
                    required property int index
                    width: list.width
                    sourceComponent: modelData.kind === "header" ? headerRow : resultRow

                    Component {
                        id: headerRow
                        SectionLabel { text: slot.modelData.name.toUpperCase(); height: 30 }
                    }
                    Component {
                        id: resultRow
                        ResultRow {
                            modelData: slot.modelData
                            index: slot.index
                            selected: list.currentIndex === slot.index
                            armed: win.armedKey !== "" && win.armedKey === slot.modelData.key
                            onHovered: if (list.currentIndex !== slot.index) win.pickResult(slot.index)
                            onClicked: alt => { if (list.currentIndex !== slot.index) win.pickResult(slot.index); win.launchSelected(alt); }
                            onMenuRequested: at => win.openAppMenu(slot.modelData.entry, at)
                        }
                    }
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: win.searching && win.firstResult() < 0
                    text: "Nothing found"
                    color: Theme.color.textFaint
                }
            }
        }

        // ---- group pop-up ----
        Item {
            id: groupLayer
            x: body.x
            y: body.y
            width: body.width
            height: body.height
            z: 5
            readonly property bool open: win.groupItem !== null
            visible: groupBox.opacity > 0.01

            Rectangle {
                anchors.fill: parent
                color: Theme.color.surface
                opacity: groupLayer.open ? 0.78 : 0
                Behavior on opacity { AnimInOut { entering: groupLayer.open } }
                MouseArea { anchors.fill: parent; onClicked: win.openGroup = -1 }
            }

            Rectangle {
                id: groupBox
                anchors.centerIn: parent
                width: groupGrid.cols * groupGrid.cellW + 32
                height: groupTitle.height + groupGrid.height + 52
                radius: Theme.radius.lg
                color: Theme.color.surface2
                border.width: 1
                border.color: Theme.color.border
                layer.enabled: opacity < 1 || scale < 1
                layer.smooth: true
                opacity: groupLayer.open ? 1 : 0
                scale: groupLayer.open ? 1 : 0.94
                Behavior on opacity { AnimInOut { entering: groupLayer.open } }
                Behavior on scale { AnimInOut { entering: groupLayer.open } }

                MouseArea { anchors.fill: parent }

                TextInput {
                    id: groupTitle
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 18
                    width: Math.min(parent.width - 48, Math.max(120, contentWidth + 8))
                    horizontalAlignment: TextInput.AlignHCenter
                    text: win.shownGroup?.name ?? ""
                    color: Theme.color.text
                    font.family: Theme.font.family
                    font.pixelSize: Theme.font.lg
                    font.weight: Font.DemiBold
                    selectByMouse: true
                    selectionColor: Theme.color.accentSoft
                    maximumLength: 40
                    onActiveFocusChanged: if (activeFocus) selectAll()
                    onAccepted: input.forceActiveFocus()
                    onEditingFinished: if (win.openGroup >= 0 && text !== win.shownGroup?.name) Search.renameGroup(win.openGroup, text)
                    Keys.onEscapePressed: { text = win.shownGroup?.name ?? ""; input.forceActiveFocus(); }

                    Rectangle {
                        anchors.top: parent.bottom
                        anchors.topMargin: 3
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 2
                        radius: 1
                        width: groupTitle.activeFocus ? parent.width : 0
                        color: Theme.color.accent
                        Behavior on width { Anim {} }
                    }
                }

                ArrangeGrid {
                    id: groupGrid
                    x: 16
                    anchors.top: groupTitle.bottom
                    anchors.topMargin: 18
                    cols: Math.max(1, Math.min(4, items.length))
                    cellW: 104
                    cellH: 104
                    allowGroups: false
                    dragOutRemoves: true
                    items: (win.shownGroup?.entries ?? []).map(e => ({ kind: "app", entry: e }))
                    selected: win.groupSel
                    onHoveredIndex: i => win.groupSel = i
                    onActivated: i => { win.groupSel = i; win.launchSelected(false); }
                    onMenuRequested: (i, at) => win.openGroupAppMenu(i, at)
                    onMoved: (from, to) => { Search.moveInGroup(win.openGroup, from, to); win.groupSel = to; }
                    onDraggedOut: i => Search.removeFromGroup(win.openGroup, items[i].entry.id)
                }
            }
        }

        // Right-click menu for an app; clicking anywhere else in the card closes it.
        MouseArea {
            anchors.fill: parent
            visible: win.menuOpen
            onClicked: win.menuOpen = false
            onWheel: win.menuOpen = false
        }
        PopMenu {
            id: appMenu
            upward: false
            shown: win.menuOpen
            z: 10
            onPicked: e => win.runAppMenu(e)
        }
    }
}
