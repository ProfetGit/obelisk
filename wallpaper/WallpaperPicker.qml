import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// Meta+Shift+W. The desktop is shown full screen (windows out of the way) with a sheet
// along the bottom: search, folders, a strip of wallpapers, and the everyday options
// (fit, slideshow, motion, colours, undo). Picking one crossfades it right there.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool want: Ui.open === "wallpaper" && modelData.name === Config.mainScreen

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: want || peek.opacity > 0.01
    WlrLayershell.namespace: "obelisk-wallpaper-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ---- what the strip shows ----
    readonly property string recent: "Recent"
    readonly property string generated: "Generated"
    readonly property var folders: (Array.from(Config.settings.wallpaperRecent || []).length ? [recent] : []).concat([generated]).concat(Wallpaper.folders)
    property string folder: generated
    readonly property string query: search.text.trim().toLowerCase()

    function presetEntry(p) { return { path: "flow:" + p.id, name: p.name, preset: p, folder: generated, kind: "flow", colours: p.colours }; }

    // ---- colours: dots to click, or a colour word typed in the search ----
    readonly property var colourDefs: [
        { id: "red", hex: "#d9534f", words: ["red"] },
        { id: "orange", hex: "#e8913a", words: ["orange", "peach"] },
        { id: "yellow", hex: "#e3c93a", words: ["yellow", "gold"] },
        { id: "green", hex: "#5cb85c", words: ["green"] },
        { id: "teal", hex: "#3fb3a8", words: ["teal", "cyan", "turquoise", "aqua"] },
        { id: "blue", hex: "#4a7fd6", words: ["blue", "navy"] },
        { id: "purple", hex: "#8a5cd6", words: ["purple", "violet", "lilac"] },
        { id: "pink", hex: "#d65ca8", words: ["pink", "magenta"] },
        { id: "brown", hex: "#8b5a3c", words: ["brown", "beige"] },
        { id: "white", hex: "#eeeeee", words: ["white", "light", "bright"] },
        { id: "grey", hex: "#8c8c8c", words: ["grey", "gray"] },
        { id: "black", hex: "#141416", words: ["black", "dark"] }
    ]
    property string colour: ""
    // A typed word that is a colour ("blue", "gray", "dark") searches by colour.
    readonly property var typedColour: colourDefs.find(c => c.words.indexOf(query) >= 0) ?? null
    readonly property string activeColour: colour || (typedColour ? typedColour.id : "")
    readonly property bool filtering: query !== "" || activeColour !== ""
    function entryFor(path, name, thumb) {
        if (path.startsWith("flow:")) return presetEntry(Wallpaper.preset(path));
        const it = Wallpaper.items.find(i => i.path === path);
        if (it) return it;
        return { path: path, name: name, thumb: thumb, ready: !!thumb, kind: Wallpaper.kindOf(path), folder: "" };
    }
    readonly property var entries: {
        if (filtering) {
            let all = Wallpaper.presets.map(presetEntry).concat(Wallpaper.items);
            if (activeColour) {
                all = all.filter(e => (e.colours || {})[activeColour] > 0);
                all.sort((a, b) => b.colours[activeColour] - a.colours[activeColour]);
            }
            if (query && !typedColour)
                all = all.filter(e => e.name.toLowerCase().indexOf(query) >= 0 || (e.folder || "").toLowerCase().indexOf(query) >= 0);
            return all;
        }
        if (folder === recent) return Array.from(Config.settings.wallpaperRecent || []).map(r => entryFor(r.path, r.name, r.thumb));
        if (folder === generated) return Wallpaper.presets.map(presetEntry);
        return Wallpaper.items.filter(i => i.folder === folder);
    }
    property int sel: 0

    // ---- screens, left to right ----
    readonly property var screens: Array.from(Quickshell.screens).slice().sort((a, b) => a.x - b.x)
    readonly property bool multi: screens.length > 1
    function screenLabel(name) {
        if (!multi) return "this screen";
        const i = screens.findIndex(s => s.name === name);
        return i === 0 ? "the left screen" : i === screens.length - 1 ? "the right screen" : "screen " + (i + 1);
    }
    // Which screens show this picture.
    function usedOn(path) { return screens.filter(s => Wallpaper.sourceFor(s.name) === path).map(s => s.name); }

    // ---- undo: everything as it was when the picker opened ----
    property var before: null
    readonly property bool changed: before !== null && JSON.stringify(Wallpaper.snapshot()) !== JSON.stringify(before)
        // (re-evaluated when these change)
        && Config.settings.wallpaper !== undefined && Config.settings.wallpaperScreens !== undefined

    function indexOf(src) { return entries.findIndex(e => e.path === src); }
    function openFolder(f) {
        search.text = "";
        colour = "";
        folder = f;
        sel = Math.max(0, indexOf(Wallpaper.sourceFor(modelData.name)));
        Qt.callLater(centre);
    }
    // After the strip has its model and real size (the window is 0 wide on its first frame).
    function centre() {
        if (strip.width <= 0) return;
        strip.positionViewAtIndex(sel, ListView.Center);
        chips.positionViewAtIndex(folders.indexOf(folder), ListView.Contain);
    }
    function moveFolder(d) {
        const i = Math.max(0, folders.indexOf(folder));
        openFolder(folders[(i + d + folders.length) % folders.length]);
    }
    function apply(i, screen) {
        const e = entries[i];
        if (!e) return;
        sel = i;
        Wallpaper.set(e.path, screen || "");
    }
    function step(d) {
        sel = Math.max(0, Math.min(entries.length - 1, sel + d));
        strip.positionViewAtIndex(sel, ListView.Contain);
    }

    onWantChanged: {
        menuOpen = false;
        if (!want) return;
        before = Wallpaper.snapshot();
        Wallpaper.refresh();
        Wallpaper.makeThumbs();
        openFolder(Wallpaper.folderOf(Wallpaper.sourceFor(modelData.name)) || generated);
        search.forceActiveFocus();
    }
    onQueryChanged: { sel = 0; strip.positionViewAtBeginning(); }
    onActiveColourChanged: { sel = 0; strip.positionViewAtBeginning(); }
    Connections {
        target: Wallpaper
        function onItemsChanged() { if (win.want && win.folder !== win.generated && !win.filtering) win.openFolder(win.folder); }
        // After "Browse…" the picker comes back to show the new picture.
        function onBrowsed() { Ui.show("wallpaper"); }
    }

    // Smooth sideways scrolling for a horizontal list: wheel up/down and touchpad both work,
    // steps add up while a glide is running.
    function glide(view, w, speed) {
        const d = Math.abs(w.angleDelta.y) >= Math.abs(w.angleDelta.x) ? w.angleDelta.y : -w.angleDelta.x;
        const pixel = w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0;
        const lo = -view.leftMargin, hi = Math.max(lo, view.contentWidth - view.width + view.rightMargin);
        const from = glider.running && glider.target === view ? glider.to : view.contentX;
        const to = Math.max(lo, Math.min(hi, from - d * speed));
        if (pixel) { glider.stop(); view.contentX = to; return; }
        glider.stop();
        glider.target = view;
        glider.from = view.contentX;
        glider.to = to;
        glider.start();
        w.accepted = true;
    }
    NumberAnimation { id: glider; property: "contentX"; duration: 260; easing.type: Easing.OutCubic }

    // ---- menus (tile, fit, slideshow) ----
    property bool menuOpen: false
    property string menuKind: ""
    property var menuEntry: null
    function showMenu(kind, entries, anchor, atX) {
        menuKind = kind;
        menu.entries = entries;
        const p = anchor.mapToItem(sheet, atX ?? 0, 0);
        menu.x = Math.max(8, Math.min(p.x, sheet.width - menu.width - 8));
        menu.y = Math.max(8, p.y - menu.height - 6);
        menuOpen = true;
    }
    function tileMenu(i, anchor, atX) {
        const e = entries[i];
        if (!e) return;
        sel = i;
        menuEntry = e;
        const m = [{ text: multi ? "Use on all screens" : "Use as wallpaper", icon: "check", action: "all" }];
        if (multi) for (const s of screens) m.push({ text: "Use on " + screenLabel(s.name) + " only", icon: "monitor", action: "screen:" + s.name });
        m.push({ separator: true });
        const f = e.folder || (e.preset ? generated : "");
        if (f) m.push({ text: "Slideshow from “" + f + "”", icon: "history", action: "slides:" + f });
        if (!e.preset) m.push({ text: "Show in file manager", icon: "open", action: "reveal" });
        if (folder === recent && !filtering) m.push({ text: "Remove from Recent", icon: "close", action: "forget" });
        showMenu("tile", m, anchor, atX);
    }
    readonly property var fits: [
        { id: "fill", text: "Fill", hint: "Covers the screen, edges may be cut" },
        { id: "fit", text: "Fit", hint: "Whole picture, soft blurred edges" },
        { id: "stretch", text: "Stretch", hint: "Covers the screen, may look squashed" },
        { id: "center", text: "Center", hint: "Actual size in the middle" },
        { id: "tile", text: "Tile", hint: "Repeated like tiles" }
    ]
    function fitName() { return fits.find(f => f.id === Config.settings.wallpaperFit)?.text ?? "Fill"; }
    readonly property var slideChoices: [
        { min: 0, text: "Off" }, { min: 5, text: "Every 5 minutes" }, { min: 15, text: "Every 15 minutes" },
        { min: 30, text: "Every 30 minutes" }, { min: 60, text: "Every hour" }, { min: 1440, text: "Every day" }
    ]
    function slideName() {
        const m = Config.settings.wallpaperSlideshow;
        if (!m) return "Slideshow off";
        return (slideChoices.find(c => c.min === m)?.text ?? `Every ${m} min`) + " · " + Config.settings.wallpaperSlideshowFolder;
    }
    function runMenu(e) {
        menuOpen = false;
        const a = e.action || "";
        if (menuKind === "tile") {
            const it = menuEntry;
            if (!it) return;
            if (a === "all") Wallpaper.set(it.path, "");
            else if (a.startsWith("screen:")) Wallpaper.set(it.path, a.slice(7));
            else if (a.startsWith("slides:")) Wallpaper.startSlideshow(Config.settings.wallpaperSlideshow || 30, a.slice(7));
            else if (a === "reveal") { Ui.close(); Quickshell.execDetached(["obelisk-files", "--select", it.path]); }
            else if (a === "forget") Config.settings.wallpaperRecent = Array.from(Config.settings.wallpaperRecent || []).filter(r => r.path !== it.path);
        } else if (menuKind === "fit") {
            Config.settings.wallpaperFit = a;
        } else if (menuKind === "slides") {
            const min = Number(a);
            if (!min) Config.settings.wallpaperSlideshow = 0;
            else Wallpaper.startSlideshow(min, filtering || folder === recent ? "" : folder);
        }
    }

    // `qs ipc -c obelisk call picker colour <name>` / `picker search <text>` open it filtered (tests).
    IpcHandler {
        target: "picker"
        enabled: win.modelData.name === Config.mainScreen
        function colour(name: string): int { Ui.show("wallpaper"); search.text = ""; win.colour = name; return win.entries.length; }
        function search(text: string): int { Ui.show("wallpaper"); win.colour = ""; search.text = text; return win.entries.length; }
    }

    // ---- the wallpaper itself, over the windows, so you see what you pick ----
    WallpaperView {
        id: peek
        anchors.fill: parent
        animate: win.want
        source: Wallpaper.sourceFor(win.modelData.name)
        opacity: win.want ? 1 : 0
        Behavior on opacity { AnimInOut { entering: win.want } }
        MouseArea { anchors.fill: parent; onClicked: { if (win.menuOpen) win.menuOpen = false; else Ui.close(); } }
    }

    // Soft shade behind the sheet so it reads on bright pictures.
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 460
        opacity: peek.opacity
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.55) }
        }
    }

    Item {
        id: sheet
        width: parent.width - 96
        height: 322
        x: 48
        y: parent.height - height - 28
        layer.enabled: opacity < 1
        opacity: win.want ? 1 : 0
        transform: Translate { y: win.want ? 0 : 24; Behavior on y { AnimInOut { entering: win.want } } }
        Behavior on opacity { AnimInOut { entering: win.want } }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg + 2
            color: Qt.alpha(Theme.color.surface, 0.95)
            border.width: 1
            border.color: Theme.color.border
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.55)
                shadowBlur: 0.9
                shadowVerticalOffset: 8
                autoPaddingEnabled: true
            }
        }
        MouseArea { anchors.fill: parent; onClicked: win.menuOpen = false }

        // ---- top row: search, folders, shuffle, browse ----
        Item {
            id: header
            x: 14
            y: 12
            width: parent.width - 28
            height: 30

            Rectangle {
                id: field
                width: 250
                height: 30
                radius: Theme.radius.full
                color: Theme.color.surface2
                border.width: 1
                border.color: search.text ? Qt.alpha(Theme.color.accent, 0.45) : Theme.color.border
                Behavior on border.color { HoverColor { entering: search.text !== "" } }
                Icon { id: sIcon; x: 11; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 14; color: search.text ? Theme.color.text : Theme.color.textFaint }
                StyledText {
                    anchors.left: sIcon.right; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: "Search by name or colour"
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textFaint
                }
                TextInput {
                    id: search
                    anchors.left: sIcon.right; anchors.leftMargin: 8
                    anchors.right: sClear.left; anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.color.text
                    font.family: Theme.font.family
                    font.pixelSize: Theme.font.sm
                    selectionColor: Theme.color.accentSoft
                    clip: true
                    cursorDelegate: Rectangle { width: 2; color: Theme.color.accent; radius: 1; visible: search.activeFocus }
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) {
                            if (win.menuOpen) win.menuOpen = false;
                            else if (search.text || win.colour) { search.text = ""; win.colour = ""; }
                            else Ui.close();
                        }
                        else if (e.key === Qt.Key_Left) win.step(-1);
                        else if (e.key === Qt.Key_Right) win.step(1);
                        else if (e.key === Qt.Key_Home && !search.text) win.step(-win.sel);
                        else if (e.key === Qt.Key_End && !search.text) win.step(win.entries.length);
                        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Down) win.moveFolder(1);
                        else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Up) win.moveFolder(-1);
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.apply(win.sel);
                        else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && win.changed) Wallpaper.restore(win.before);
                        else return;
                        e.accepted = true;
                    }
                }
                IconButton {
                    id: sClear
                    anchors.right: parent.right; anchors.rightMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    size: 24; icon: "close"; iconSize: 11
                    color: Theme.color.textDim
                    opacity: search.text ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { Anim { duration: Theme.anim.fast } }
                    onClicked: { search.text = ""; search.forceActiveFocus(); }
                }
            }

            Row {
                id: dots
                anchors.left: field.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: win.colourDefs
                    Item {
                        id: dot
                        required property var modelData
                        readonly property bool on: win.activeColour === modelData.id
                        width: 22
                        height: 22
                        Rectangle {
                            anchors.centerIn: parent
                            width: dot.on ? 22 : dotMouse.containsMouse ? 18 : 16
                            height: width
                            radius: width / 2
                            color: dot.modelData.hex
                            border.width: dot.on ? 2 : 1
                            border.color: dot.on ? Theme.color.text : Qt.alpha("white", dot.modelData.id === "black" ? 0.3 : 0.12)
                            Behavior on width { HoverAnim { entering: dot.on || dotMouse.containsMouse } }
                        }
                        MouseArea {
                            id: dotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (win.typedColour) search.text = "";
                                win.colour = dot.on ? "" : dot.modelData.id;
                                search.forceActiveFocus();
                            }
                        }
                        Tooltip { text: dot.on ? "Show all again" : dot.modelData.id.charAt(0).toUpperCase() + dot.modelData.id.slice(1) + " wallpapers"; show: dotMouse.containsMouse }
                    }
                }
            }

            ListView {
                id: chips
                anchors { left: dots.right; leftMargin: 12; right: tools.left; rightMargin: 12 }
                height: parent.height
                orientation: ListView.Horizontal
                spacing: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.folders
                opacity: win.filtering ? 0.5 : 1
                Behavior on opacity { Anim { duration: Theme.anim.fast } }
                delegate: Chip {
                    required property string modelData
                    label: modelData
                    icon: modelData === win.recent ? "history" : ""
                    on: !win.filtering && win.folder === modelData
                    onClicked: win.openFolder(modelData)
                }
                // The list swallows wheel events itself; this layer (clicks and hover pass through) scrolls it.
                Item {
                    anchors.fill: parent
                    z: 5
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        target: null
                        onWheel: w => win.glide(chips, w, 1)
                    }
                }
                // Fades at the ends say "there's more".
                Rectangle {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: 24
                    visible: !chips.atXBeginning
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.color.surface } GradientStop { position: 1; color: "transparent" } }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                    width: 24
                    visible: !chips.atXEnd
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Theme.color.surface } }
                }
            }

            Row {
                id: tools
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Chip {
                    label: "Surprise me"
                    icon: "shuffle"
                    onClicked: { Wallpaper.shuffle(win.filtering || win.folder === win.recent ? "" : win.folder); win.sel = Math.max(0, win.indexOf(Wallpaper.sourceFor(win.modelData.name))); Qt.callLater(win.centre); }
                    Tooltip { text: "A random wallpaper from this folder"; show: parent.hovered }
                }
                Chip {
                    label: "Browse…"
                    icon: "image"
                    onClicked: { Ui.close(); Wallpaper.browse(); }
                    Tooltip { text: "Use any picture on your computer"; show: parent.hovered }
                }
            }
        }

        // ---- the strip ----
        ListView {
            id: strip
            x: 14
            y: header.y + header.height + 8
            width: parent.width - 28
            height: 212
            // Room for the hover lift and the selection ring, which reach past the tile.
            leftMargin: 4
            rightMargin: 4
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 1200
            model: win.entries
            onWidthChanged: if (win.want) Qt.callLater(win.centre)

            Item {
                anchors.fill: parent
                z: 5
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    target: null
                    onWheel: w => win.glide(strip, w, 2.2)
                }
            }

            // Thin bar under the tiles; drag it or click the track to jump.
            ScrollBar.horizontal: ScrollBar {
                id: hbar
                policy: strip.contentWidth > strip.width ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                minimumSize: 0.05
                padding: 0
                height: 10
                background: Item {}
                contentItem: Rectangle {
                    implicitHeight: 10
                    radius: height / 2
                    color: hbar.pressed ? Theme.color.textDim : hbar.hovered ? Theme.color.textFaint : Qt.alpha(Theme.color.textFaint, 0.7)
                    opacity: hbar.active || hbar.hovered || hbar.pressed || strip.moving ? 1 : 0.4
                    height: hbar.hovered || hbar.pressed ? 8 : 4
                    y: hbar.height - height - 1
                    Behavior on height { HoverAnim { entering: hbar.hovered || hbar.pressed } }
                    Behavior on opacity { HoverAnim { entering: hbar.active || hbar.hovered } }
                }
            }

            delegate: Item {
                id: tile
                required property var modelData
                required property int index
                readonly property var on: win.usedOn(modelData.path)
                readonly property bool current: on.length > 0
                readonly property bool selected: win.sel === index
                readonly property bool hovered: tileMouse.containsMouse || moreBtn.hovered
                readonly property bool loaded: !!modelData.preset || img.status === Image.Ready
                width: 288
                height: 200

                Item {
                    id: frame
                    width: parent.width
                    height: 162
                    y: tile.hovered ? 6 : 10
                    Behavior on y { HoverAnim { entering: tile.hovered } }

                    Rectangle {
                        id: plate
                        anchors.fill: parent
                        radius: Theme.radius.md
                        color: Theme.color.surface2
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: maskShape }

                        // Gentle pulse until the preview is ready.
                        Rectangle {
                            anchors.fill: parent
                            color: Theme.color.surface3
                            visible: !tile.loaded
                            SequentialAnimation on opacity {
                                running: !tile.loaded && win.want
                                loops: Animation.Infinite
                                NumberAnimation { from: 0.2; to: 0.8; duration: 700; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 0.8; to: 0.2; duration: 700; easing.type: Easing.InOutSine }
                            }
                        }
                        Image {
                            id: img
                            anchors.fill: parent
                            visible: !tile.modelData.preset
                            source: !tile.modelData.preset && tile.modelData.ready ? "file://" + tile.modelData.thumb : ""
                            sourceSize: Qt.size(384, 216)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { Anim { duration: Theme.anim.fast } }
                        }
                        // Generated: the real scene, small, moving only while pointed at.
                        Loader {
                            anchors.fill: parent
                            active: !!tile.modelData.preset
                            sourceComponent: ShaderEffect {
                                id: mini
                                property real time: 40
                                property real mode: tile.modelData.preset.mode
                                property real seed: 3.7
                                property size res: Qt.size(width, height)
                                property color colA: tile.modelData.preset.a
                                property color colB: tile.modelData.preset.b
                                property color base: tile.modelData.preset.base
                                fragmentShader: Qt.resolvedUrl("shaders/flow.frag.qsb")
                                FrameAnimation {
                                    running: tile.hovered && win.want
                                    onTriggered: mini.time += Math.min(frameTime, 0.1) * 3
                                }
                            }
                        }
                    }
                    Rectangle { id: maskShape; anchors.fill: parent; radius: Theme.radius.md; visible: false; layer.enabled: true }

                    // Selection ring (keyboard/hover) and in-use ring.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: Theme.radius.md + 3
                        color: "transparent"
                        border.width: 2
                        border.color: tile.current ? Theme.color.accent : Theme.color.textDim
                        opacity: tile.current || tile.selected ? 1 : 0
                        Behavior on opacity { HoverAnim { entering: tile.current || tile.selected } }
                    }

                    // In use: a check, plus which screen when it's only on one of them.
                    Row {
                        visible: tile.current
                        anchors { right: parent.right; top: parent.top; margins: 8 }
                        spacing: 4
                        Rectangle {
                            visible: win.multi && tile.on.length < win.screens.length
                            height: 22
                            width: onText.implicitWidth + 14
                            radius: 11
                            color: Qt.rgba(0, 0, 0, 0.55)
                            StyledText {
                                id: onText
                                anchors.centerIn: parent
                                text: tile.on.length === 1 ? (win.screenLabel(tile.on[0]) === "the left screen" ? "Left screen" : "Right screen") : ""
                                font.pixelSize: Theme.font.xs
                                color: "white"
                            }
                        }
                        Rectangle {
                            width: 22; height: 22; radius: 11
                            color: Theme.color.accent
                            Icon { anchors.centerIn: parent; name: "check"; size: 14; strokeWidth: 2.4; color: Theme.color.accentText }
                        }
                    }

                    // "…" on hover, like the clipboard.
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; margins: 8 }
                        width: 28; height: 28; radius: 14
                        color: Qt.rgba(0, 0, 0, moreBtn.hovered ? 0.7 : 0.5)
                        opacity: tile.hovered ? 1 : 0
                        Behavior on opacity { HoverAnim { entering: tile.hovered } }
                        IconButton {
                            id: moreBtn
                            anchors.centerIn: parent
                            size: 28; icon: "more"; iconSize: 14
                            color: "white"
                            tooltip: "More options"
                            onClicked: win.tileMenu(tile.index, moreBtn, 0)
                        }
                    }

                    // Moving wallpapers get a small play mark.
                    Rectangle {
                        visible: tile.modelData.kind === "gif" || tile.modelData.kind === "video" || !!tile.modelData.preset
                        anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                        height: 20
                        width: mvRow.implicitWidth + 12
                        radius: 10
                        color: Qt.rgba(0, 0, 0, 0.5)
                        Row {
                            id: mvRow
                            anchors.centerIn: parent
                            spacing: 4
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: "play"; size: 10; color: "white" }
                            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Moving"; font.pixelSize: Theme.font.xs; color: "white" }
                        }
                    }

                    scale: tileMouse.pressed ? 0.97 : 1
                    Behavior on scale { Anim { duration: Theme.anim.fast } }
                }

                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 10 + frame.height + 8
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: win.filtering && tile.modelData.folder && tile.modelData.folder !== win.generated && tile.modelData.folder !== "Other" && tile.modelData.name.indexOf(tile.modelData.folder) < 0 ? `${tile.modelData.name}  ·  ${tile.modelData.folder}` : tile.modelData.name
                    font.pixelSize: Theme.font.sm
                    color: tile.current ? Theme.color.text : tile.hovered || tile.selected ? Theme.color.textDim : Theme.color.textFaint
                }

                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: { if (!win.menuOpen) win.sel = tile.index; }
                    onClicked: m => {
                        if (m.button === Qt.RightButton) win.tileMenu(tile.index, tileMouse, m.x);
                        else { win.menuOpen = false; win.apply(tile.index); }
                    }
                    z: -1
                }
            }
        }

        // Empty strip.
        Column {
            anchors.centerIn: strip
            spacing: 6
            visible: win.entries.length === 0
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: win.filtering ? "search" : "image"; size: 26; color: Theme.color.textFaint }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.activeColour && !(win.query && !win.typedColour) ? "No " + win.activeColour + " wallpapers"
                    : win.query ? "No wallpapers match “" + search.text.trim() + "”"
                    : Wallpaper.making ? "Making previews…" : "Nothing here yet"
                color: Theme.color.textDim
            }
        }

        // ---- bottom row: options, undo, how-to ----
        Item {
            id: bottom
            x: 14
            width: parent.width - 28
            height: 30
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Chip {
                    id: fitChip
                    label: "Fit: " + win.fitName()
                    icon: "fullscreen"
                    onClicked: win.showMenu("fit", win.fits.map(f => ({ text: f.text + "  —  " + f.hint, action: f.id, active: Config.settings.wallpaperFit === f.id })), fitChip, 0)
                    Tooltip { text: "How pictures fill the screen"; show: parent.hovered }
                }
                Chip {
                    id: slideChip
                    label: win.slideName()
                    icon: "history"
                    on: Config.settings.wallpaperSlideshow > 0
                    onClicked: win.showMenu("slides", win.slideChoices.map(c => ({ text: c.text, action: String(c.min), active: Config.settings.wallpaperSlideshow === c.min })), slideChip, 0)
                    Tooltip { text: "Change the wallpaper by itself, from the folder you're in"; show: parent.hovered }
                }
                Chip {
                    label: Config.settings.wallpaperMotion ? "Motion on" : "Motion paused"
                    icon: Config.settings.wallpaperMotion ? "play" : "pause"
                    onClicked: Config.settings.wallpaperMotion = !Config.settings.wallpaperMotion
                    Tooltip { text: "Moving wallpapers move or stand still (they always pause behind full-screen windows)"; show: parent.hovered }
                }
                Chip {
                    label: Config.settings.accentFromWallpaper ? "Colours follow wallpaper" : "Colours fixed"
                    dot: true
                    dotColor: Theme.color.accent
                    onClicked: {
                        Config.settings.accentFromWallpaper = !Config.settings.accentFromWallpaper;
                        if (Config.settings.accentFromWallpaper) Wallpaper.recolour();
                    }
                    Tooltip { text: "Let the desktop's highlight colour match the wallpaper"; show: parent.hovered }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Click to use  ·  Right-click for more  ·  Esc to close"
                    font.pixelSize: Theme.font.xs
                    color: Theme.color.textFaint
                }
                Chip {
                    label: "Undo"
                    icon: "undo"
                    opacity: win.changed ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { Anim { duration: Theme.anim.fast } }
                    onClicked: Wallpaper.restore(win.before)
                    Tooltip { text: "Go back to the wallpaper you had before (Ctrl+Z)"; show: parent.hovered }
                }
            }
        }

        PopMenu {
            id: menu
            upward: true
            shown: win.menuOpen
            z: 10
            onPicked: e => win.runMenu(e)
        }
    }
}
