import QtQuick
import ObeliskFiles
import QtQuick.Window

Window {
    id: win
    required property var ctl
    property real t0: 0
    property bool frameReported: false
    readonly property bool picker: ctl.pickerMode !== ""
    readonly property int pickerH: picker ? 56 : 0

    width: Config.windowW
    height: Config.windowH
    minimumWidth: 760
    minimumHeight: 480
    visible: true
    readonly property real corner: visibility === Window.Maximized || visibility === Window.FullScreen ? 0 : 10
    color: "transparent"
    title: ctl.windowTitle
    onWidthChanged: sizeSave.restart()
    onHeightChanged: sizeSave.restart()
    Timer { id: sizeSave; interval: 600; onTriggered: Config.saveWindowSize(win.width, win.height) }
    onClosing: close => { if (picker) ctl.cancelPicker(); }
    onFrameSwapped: {
        if (!frameReported) {
            frameReported = true;
            ctl.firstFrame();
        }
    }

    function testCmd(name, arg) {
        if (name === "name") pickerBar.setName(arg);
        else if (name === "menuItem") { const p = content.mapToItem(root, 260, 200); menu.show(itemEntries(ctl.model.info(Number(arg))), p.x, p.y); }
        else if (name === "menuBg") { menu.show(bgEntries(), 400, 250); }
        else if (name === "menuView") menu.show(viewEntries(), win.width - 250, 60);
        else if (name === "menuSub") { menu.show(bgEntries(), 400, 250); Qt.callLater(() => menu.showSub(menu.entries.find(x => x.sub), 270)); }
        else if (name === "props") ctl.showProperties(arg);
        else if (name === "propsOpen") { ctl.showProperties(arg); props.open = true; }
        else if (name === "menuOpenWith") { menu.show(itemEntries(ctl.model.info(Number(arg))), 300, 160); Qt.callLater(() => menu.showSub(menu.entries.find(x => x.sub), 30)); }
        else if (name === "closeMenu") menu.close();
        else if (name === "pickAccept") acceptPicker();
        else if (name === "scroll") content.scrollBy(Number(arg));
        else if (name === "confirmDelete") askDelete();
        else if (name === "toast") toast.show("Moved 3 items to Trash", true);
        else if (name === "conflict") ctl.ops.conflictAsked("report.pdf", false, "/tmp");
        else if (name === "view") Config.viewMode = arg;
        else if (name === "size") Config.iconSize = Number(arg);
        else if (name === "rename") content.startRename(Number(arg));
        else if (name === "crumbEdit") header.breadcrumb.startEdit();
        else if (name === "search") { header.search.focusField(); header.search.text = arg; }
        else if (name === "key") root.forceActiveFocus();
        else if (name === "trashSel") ctl.trashSelection();
        else if (name === "undo") ctl.undo();
        else if (name === "newFolder") ctl.newItem(true);
        else if (name === "cut") ctl.cutSelection();
        else if (name === "copy") ctl.copySelection();
        else if (name === "paste") ctl.paste();
        else if (name === "selectAll") ctl.model.selectAll();
        else if (name === "click") ctl.model.click(Number(arg), false, false);
    }


    Connections {
        target: win.ctl
        function onToast(t, u) { toast.show(t, u); }
        function onPropertiesRequested(path) { win.ctl.showProperties(path); props.open = true; }
        function onPickNameRequested(n) { pickerBar.setName(n); }
    }
    Connections {
        target: win.ctl.ops
        function onChanged() { win.ctl.places.updateTrash(); }
        function onTrashUnsupported(paths) {
            confirm.ask("No Trash on this drive",
                        (paths.length === 1 ? "This item is" : paths.length + " items are") + " on a drive that can't use the Trash. Delete " + (paths.length === 1 ? "it" : "them") + " permanently instead?",
                        "Delete", true, () => win.ctl.ops.deletePermanently(paths));
        }
    }

    function askDelete() {
        const n = ctl.model.selectedCount;
        if (n === 0) return;
        confirm.ask(ctl.isTrash ? "Delete permanently?" : "Delete permanently?",
                    (n === 1 ? "This item" : n + " items") + " will be deleted for good. This can't be undone.",
                    "Delete", true, () => ctl.deleteSelection());
    }
    function askEmpty() {
        const n = ctl.places.trashCount;
        confirm.ask("Empty the trash?", n + (n === 1 ? " item" : " items") + " will be deleted for good. This can't be undone.",
                    "Empty trash", true, () => ctl.emptyTrash());
    }
    function trashOrDelete() {
        if (ctl.isTrash) askDelete(); else ctl.trashSelection();
    }

    function sortSub() {
        const k = Config.sortKey;
        return [
            { id: "sort", arg: "name", text: "Name", active: k === "name", checked: k === "name" },
            { id: "sort", arg: "size", text: "Size", checked: k === "size" },
            { id: "sort", arg: "modified", text: "Modified", checked: k === "modified" },
            { id: "sort", arg: "type", text: "Type", checked: k === "type" },
            { separator: true },
            { id: "asc", text: "Ascending", checked: Config.sortAsc },
            { id: "desc", text: "Descending", checked: !Config.sortAsc },
            { separator: true },
            { id: "foldersFirst", text: "Folders first", checked: Config.foldersFirst }
        ];
    }
    function viewEntries() {
        return [
            { header: true, text: "SORT BY" },
            { id: "sort", arg: "name", text: "Name", icon: "sort", checked: Config.sortKey === "name" },
            { id: "sort", arg: "size", text: "Size", icon: "sort", checked: Config.sortKey === "size" },
            { id: "sort", arg: "modified", text: "Modified", icon: "sort", checked: Config.sortKey === "modified" },
            { id: "sort", arg: "type", text: "Type", icon: "sort", checked: Config.sortKey === "type" },
            { separator: true },
            { id: "toggleOrder", text: Config.sortAsc ? "Ascending" : "Descending", icon: Config.sortAsc ? "sortAsc" : "sortDesc" },
            { id: "foldersFirst", text: "Folders first", icon: "folder", checked: Config.foldersFirst },
            { separator: true },
            { id: "hidden", text: "Show hidden files", icon: Config.showHidden ? "eye" : "eyeOff", hint: "Ctrl+H", checked: Config.showHidden },
            { separator: true },
            { id: "iconSize", type: "slider", text: "Icon size", value: (Config.iconSize - 64) / 128 }
        ];
    }
    function bgEntries() {
        const trash = ctl.isTrash;
        if (trash) return [
            { id: "emptyTrash", text: "Empty trash", icon: "trash", danger: true, disabled: ctl.places.trashCount === 0 },
            { separator: true },
            { id: "selectAll", text: "Select all", icon: "selectAll", hint: "Ctrl+A" },
            { id: "reload", text: "Reload", icon: "refresh", hint: "F5" }
        ];
        return [
            { id: "newFolder", text: "New folder", icon: "folderPlus", hint: "Ctrl+Shift+N" },
            { id: "newFile", text: "New empty file", icon: "filePlus" },
            { separator: true },
            { id: "paste", text: "Paste", icon: "paste", hint: "Ctrl+V", disabled: !ctl.canPaste },
            { id: "selectAll", text: "Select all", icon: "selectAll", hint: "Ctrl+A" },
            { separator: true },
            { id: "terminal", arg: ctl.path, text: "Open terminal here", icon: "terminal" },
            { id: "hidden", text: "Show hidden files", icon: Config.showHidden ? "eye" : "eyeOff", hint: "Ctrl+H", checked: Config.showHidden },
            { text: "Sort by", icon: "sort", sub: sortSub() },
            { separator: true },
            { id: "reload", text: "Reload", icon: "refresh", hint: "F5" },
            { id: "props", arg: ctl.path, text: "Properties", icon: "info" }
        ];
    }
    function openWithEntries(info) {
        const apps = ctl.appsFor(info.path);
        if (apps.length === 0) return [{ id: "none", text: "No applications found", disabled: true }];
        const out = [{ header: true, text: "OPEN WITH" }];
        for (const a of apps) out.push({ id: "openWith", arg: a.id, text: a.name, appIcon: a.icon, hint: a.isDefault ? "Default" : "" });
        out.push({ separator: true });
        out.push({ header: true, text: "SET AS DEFAULT" });
        for (const a of apps) out.push({ id: "setDefault", arg: a.id, text: a.name, appIcon: a.icon, checked: a.isDefault });
        return out;
    }
    function itemEntries(info) {
        const n = ctl.model.selectedCount;
        const multi = n > 1;
        if (ctl.isTrash) return [
            { id: "restore", text: "Restore", icon: "restore" },
            { id: "deleteForever", text: "Delete permanently", icon: "trash", danger: true, hint: "Shift+Del" },
            { separator: true },
            { id: "props", arg: info.path, text: "Properties", icon: "info" },
            { separator: true },
            { id: "emptyTrash", text: "Empty trash", icon: "trash", danger: true }
        ];
        const e = [];
        if (!win.picker || info.isDir) e.push({ id: "open", text: info.isDir && !multi ? "Open" : "Open", icon: "open", hint: "Enter" });
        if (info.isDir && !multi) e.push({ id: "newWindow", arg: info.path, text: "Open in new window", icon: "newWindow" });
        if (!win.picker) e.push({ text: "Open with", icon: "open", sub: openWithEntries(info) });
        if (!win.picker && (multi ? ctl.model.selectedPaths().every(p => ctl.isArchive(p)) : !info.isDir && ctl.isArchive(info.path))) {
            e.push({ id: "extract", text: multi ? "Extract all here" : "Extract here", icon: "archive" });
            e.push({ id: "extractTo", text: "Extract to…", icon: "archive" });
        }
        e.push({ separator: true });
        e.push({ id: "cut", text: "Cut", icon: "cut", hint: "Ctrl+X" });
        e.push({ id: "copy", text: "Copy", icon: "copy", hint: "Ctrl+C" });
        if (info.isDir && !multi) e.push({ id: "pasteInto", arg: info.path, text: "Paste into folder", icon: "paste", hint: "Ctrl+V", disabled: !ctl.canPaste });
        e.push({ separator: true });
        if (!multi) e.push({ id: "rename", text: "Rename", icon: "rename", hint: "F2" });
        e.push({ id: "trash", text: "Move to Trash", icon: "trash", hint: "Del" });
        e.push({ id: "deleteForever", text: "Delete permanently", icon: "trash", danger: true, hint: "Shift+Del" });
        e.push({ separator: true });
        e.push({ id: "copyPath", text: "Copy path", icon: "link" });
        if (info.isDir && !multi && !ctl.places.isBookmarked(info.path)) e.push({ id: "bookmark", arg: info.path, text: "Add to sidebar", icon: "bookmark" });
        e.push({ id: "terminal", arg: info.isDir && !multi ? info.path : ctl.path, text: "Open terminal here", icon: "terminal" });
        e.push({ id: "props", arg: info.path, text: "Properties", icon: "info" });
        return e;
    }

    function act(id, arg) {
        switch (id) {
        case "open": ctl.openSelected(); break;
        case "newWindow": ctl.newWindowAt(arg); break;
        case "openWith": { const sel = ctl.model.selectedPaths(); for (const p of sel) ctl.openWith(p, arg); break; }
        case "setDefault": { const sel = ctl.model.selectedPaths(); if (sel.length) ctl.setDefaultApp(sel[0], arg); break; }
        case "cut": ctl.cutSelection(); break;
        case "copy": ctl.copySelection(); break;
        case "paste": ctl.paste(); break;
        case "pasteInto": ctl.pasteInto(arg); break;
        case "rename": content.startRename(ctl.model.selectedRows()[0] ?? -1); break;
        case "extract": ctl.extractSelected(); break;
        case "extractTo": ctl.extractSelectedTo(); break;
        case "trash": ctl.trashSelection(); break;
        case "deleteForever": askDelete(); break;
        case "restore": ctl.restoreSelection(); break;
        case "emptyTrash": askEmpty(); break;
        case "copyPath": ctl.copyPathToClipboard(); break;
        case "bookmark": ctl.addBookmark(arg); break;
        case "terminal": ctl.terminalHere(arg); break;
        case "props": ctl.showProperties(arg); props.open = true; break;
        case "newFolder": ctl.newItem(true); break;
        case "newFile": ctl.newItem(false); break;
        case "selectAll": ctl.model.selectAll(); break;
        case "reload": ctl.reload(); break;
        case "hidden": Config.showHidden = !Config.showHidden; break;
        case "sort": Config.sortKey = arg; break;
        case "asc": Config.sortAsc = true; break;
        case "desc": Config.sortAsc = false; break;
        case "toggleOrder": Config.sortAsc = !Config.sortAsc; break;
        case "foldersFirst": Config.foldersFirst = !Config.foldersFirst; break;
        case "filter": ctl.filterIndex = Number(arg); break;
        case "removeBookmark": ctl.places.removeBookmark(arg); break;
        case "eject": ctl.places.eject(arg); break;
        }
    }

    function acceptPicker() {
        const r = ctl.acceptPicker(pickerBar.nameText, false);
        if (r === "exists") {
            const files = ctl.pickerMode === "save-files";
            confirm.ask("Replace existing file?", files ? "Some files with these names already exist in this folder. Replacing them overwrites their contents."
                         : "“" + pickerBar.nameText.trim() + "” already exists in this folder. Replacing it overwrites its contents.",
                        "Replace", false, () => ctl.acceptPicker(pickerBar.nameText, true));
        } else if (r === "invalid") toast.show("That name isn't valid", false);
        else if (r === "none" && ctl.pickerMode === "open") toast.show(ctl.pickerDirectory ? "Select a folder" : "Select a file first", false);
    }

    property string typed: ""
    Timer { id: typedReset; interval: 900; onTriggered: win.typed = "" }

    function overlayOpen() { return menu.open || props.open || confirm.open || conflict.open; }

    Rectangle {
        anchors.fill: parent
        radius: win.corner
        color: Theme.color.base
    }

    FocusScope {
        id: root
        anchors.fill: parent
        focus: true

        Keys.onPressed: ev => {
            const ctrl = (ev.modifiers & Qt.ControlModifier) !== 0, shift = (ev.modifiers & Qt.ShiftModifier) !== 0, alt = (ev.modifiers & Qt.AltModifier) !== 0;
            ev.accepted = true;
            if (menu.open) { if (ev.key === Qt.Key_Escape) menu.close(); return; }
            if (conflict.open) return;
            if (confirm.open) {
                if (ev.key === Qt.Key_Escape) confirm.open = false;
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) confirm.accept();
                return;
            }
            if (props.open) { if (ev.key === Qt.Key_Escape || ev.key === Qt.Key_Return) props.close(); return; }
            if (ctrl) {
                switch (ev.key) {
                case Qt.Key_A: ctl.model.selectAll(); return;
                case Qt.Key_C: ctl.copySelection(); return;
                case Qt.Key_X: ctl.cutSelection(); return;
                case Qt.Key_V: ctl.paste(); return;
                case Qt.Key_Z: ctl.undo(); return;
                case Qt.Key_L: header.breadcrumb.startEdit(); return;
                case Qt.Key_F: header.search.focusField(); return;
                case Qt.Key_H: Config.showHidden = !Config.showHidden; return;
                case Qt.Key_1: Config.viewMode = "grid"; return;
                case Qt.Key_2: Config.viewMode = "list"; return;
                case Qt.Key_N: if (shift) ctl.newItem(true); else if (!win.picker) ctl.newWindow(); return;
                case Qt.Key_W: if (win.picker) ctl.cancelPicker(); else win.close(); return;
                case Qt.Key_Q: if (!win.picker) win.close(); return;
                case Qt.Key_Home: content.step("home", shift); return;
                case Qt.Key_End: content.step("end", shift); return;
                }
            }
            if (alt) {
                if (ev.key === Qt.Key_Left) ctl.back();
                else if (ev.key === Qt.Key_Right) ctl.forward();
                else if (ev.key === Qt.Key_Up) ctl.up();
                else if (ev.key === Qt.Key_Home) ctl.navigate(ctl.places.homePath());
                else ev.accepted = false;
                return;
            }
            switch (ev.key) {
            case Qt.Key_Escape:
                if (ctl.searchText !== "") { header.search.clear(); ctl.cancelSearchRun(); }
                else if (win.picker) ctl.cancelPicker();
                else ctl.model.clearSelection();
                return;
            case Qt.Key_Return: case Qt.Key_Enter:
                if (win.picker && ctl.pickerMode !== "open" && ctl.model.selectedCount === 0) { acceptPicker(); return; }
                if (win.picker && ctl.pickerMode === "open" && ctl.model.selectedCount === 0 && ctl.pickerDirectory) { acceptPicker(); return; }
                ctl.openSelected(); return;
            case Qt.Key_Backspace: ctl.back(); return;
            case Qt.Key_Delete:
                if (shift) askDelete(); else trashOrDelete();
                return;
            case Qt.Key_F2: content.startRename(ctl.model.selectedRows()[0] ?? -1); return;
            case Qt.Key_F5: ctl.reload(); return;
            case Qt.Key_Left: content.step("left", shift); return;
            case Qt.Key_Right: content.step("right", shift); return;
            case Qt.Key_Up: content.step("up", shift); return;
            case Qt.Key_Down: content.step("down", shift); return;
            case Qt.Key_Home: content.step("home", shift); return;
            case Qt.Key_End: content.step("end", shift); return;
            case Qt.Key_PageUp: content.step("pgup", shift); return;
            case Qt.Key_PageDown: content.step("pgdn", shift); return;
            case Qt.Key_Menu: menu.show(bgEntries(), 300, 200); return;
            }
            if (ev.text.length === 1 && ev.text >= " " && !ctrl && !alt) {
                win.typed += ev.text;
                typedReset.restart();
                const r = ctl.model.findPrefix(win.typed, win.typed.length === 1 ? Math.max(0, content.cur + 1) : Math.max(0, content.cur));
                if (r >= 0) { ctl.model.click(r, false, false); content.showCur = true; content.reveal(r); }
                return;
            }
            ev.accepted = false;
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.BackButton | Qt.ForwardButton
            onPressed: m => { if (m.button === Qt.BackButton) win.ctl.back(); else win.ctl.forward(); }
        }

        Sidebar {
            id: sidebar
            corner: win.corner
            width: 220
            height: parent.height
            ctl: win.ctl
            onMenuRequested: (kind, path, x, y) => {
                const e = [];
                if (kind === "trash") e.push({ id: "emptyTrash", text: "Empty trash", icon: "trash", danger: true, disabled: win.ctl.places.trashCount === 0 });
                else {
                    e.push({ id: "newWindow", arg: path, text: "Open in new window", icon: "newWindow" });
                    if (kind === "bookmark") e.push({ id: "removeBookmark", arg: path, text: "Remove from sidebar", icon: "close" });
                    if (kind === "drive" && path !== "/") e.push({ id: "eject", arg: path, text: "Eject", icon: "eject" });
                }
                menu.show(e, x, y);
            }
        }

        Item {
            id: main
            x: 220
            width: parent.width - 220
            height: parent.height

            Header {
                id: header
                z: 10
                width: parent.width
                ctl: win.ctl
                onMenuRequested: (x, y) => menu.show(win.viewEntries(), x, y)
                onFocusRestore: root.forceActiveFocus()
            }
            Rectangle { y: header.height; width: parent.width; height: 1; color: Theme.color.border }
            ContentView {
                id: content
                y: header.height + 1
                width: parent.width
                height: parent.height - header.height - 1 - status.height - win.pickerH
                ctl: win.ctl
                onContextRequested: (row, x, y) => {
                    const p = content.mapToItem(root, x, y);
                    if (row >= 0) menu.show(win.itemEntries(win.ctl.model.info(row)), p.x, p.y);
                    else menu.show(win.bgEntries(), p.x, p.y);
                }
                onFocusRequested: root.forceActiveFocus()
            }
            StatusBar {
                id: status
                y: parent.height - height - win.pickerH
                width: parent.width
                ctl: win.ctl
            }
            PickerBar {
                id: pickerBar
                corner: win.corner
                visible: win.picker
                y: parent.height - height
                width: parent.width
                ctl: win.ctl
                onAcceptRequested: win.acceptPicker()
                onFocusRestore: root.forceActiveFocus()
                onFilterMenuRequested: (x, y) => {
                    const e = win.ctl.filterNames.map((n, i) => ({ id: "filter", arg: i, text: n, checked: i === win.ctl.filterIndex }));
                    menu.show(e, x, y, true);
                }
            }
            Component.onCompleted: if (win.picker && win.ctl.pickerMode === "save") Qt.callLater(pickerBar.focusName)
        }

        ProgressIsland {
            ops: win.ctl.ops
            x: parent.width - width - 16
            y: parent.height - status.height - win.pickerH - height - 14
            z: 50
        }
        Toast {
            id: toast
            x: main.x + (main.width - width) / 2
            y: parent.height - status.height - win.pickerH - height - 18
            z: 60
            onUndoClicked: win.ctl.undo()
        }

        MenuLayer {
            id: menu
            onPicked: e => win.act(e.id, e.arg)
            onSliderMoved: (id, v) => { if (id === "iconSize") Config.iconSize = Math.round((64 + v * 128) / 16) * 16; }
        }
        ConfirmSheet { id: confirm }
        ConflictSheet { id: conflict; ops: win.ctl.ops }
        PropertiesSheet {
            id: props
            ctl: win.ctl
            onChangeDefault: (x, y) => {
                const apps = win.ctl.props.apps ?? [];
                const path = win.ctl.props.path;
                menu.show(apps.map(a => ({ id: "setDefault2", arg: a.id, text: a.name, appIcon: a.icon, checked: a.isDefault })), x, y);
            }
        }
        Connections {
            target: menu
            function onPicked(e) { if (e.id === "setDefault2") win.ctl.setDefaultApp(win.ctl.props.path, e.arg); }
        }

        ResizeEdges {
            anchors.fill: parent
            z: 1000
        }
    }
}
