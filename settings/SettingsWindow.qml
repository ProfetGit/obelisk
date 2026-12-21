import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// Meta+, : Obelisk settings. A card over a soft scrim on the main screen; sections on
// the left, the chosen page on the right. Every change saves to settings.json at once
// and the shell follows live. Esc, ✕ or a click outside closes it.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool want: Ui.open === "settings" && modelData.name === Config.mainScreen

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: want || card.opacity > 0.01
    WlrLayershell.namespace: "obelisk-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var pages: [
        { key: "look", label: "Look", icon: "palette", file: "PageLook.qml" },
        { key: "wallpaper", label: "Wallpaper", icon: "image", file: "PageWallpaper.qml" },
        { key: "topbar", label: "Top bar", icon: "sliders", file: "PageTopBar.qml" },
        { key: "panels", label: "Dock and games", icon: "apps", file: "PagePanels.qml" },
        { key: "notifications", label: "Notifications", icon: "bell", file: "PageNotifications.qml" },
        { key: "launcher", label: "Launcher and clipboard", icon: "search", file: "PageLauncher.qml" },
        { key: "shortcuts", label: "Shortcuts", icon: "keyboard", file: "PageShortcuts.qml" },
        { key: "system", label: "Other settings", icon: "gear", file: "PageSystem.qml" },
        { key: "about", label: "About this computer", icon: "monitor", file: "PageAbout.qml" }
    ]
    // Kept while the shell runs, so it reopens where you left off.
    readonly property int page: SettingsUi.page
    // Which way the new page slides in (down the list = up from below).
    property int dir: 1
    function go(i) {
        if (i < 0 || i >= pages.length || i === page) return;
        dir = i > page ? 1 : -1;
        SettingsUi.page = i;
    }

    // ---- search: every row's title, the page it lives on, and other words people use ----
    readonly property var index: [
        ["Take the colour from the wallpaper", "look", "accent color colour theme tint wallpaper colors"],
        ["Apps use the colour too", "look", "accent kde gtk terminal apps dolphin highlight selection theme"],
        ["Pick a colour", "look", "accent color colour custom theme tint highlight"],
        ["Animation speed", "look", "animations motion fast slow speed effects"],
        ["Matches the desktop", "look", "lock screen lockscreen"],
        ["Welcome when you log in", "look", "startup start up boot login greeting intro splash animation"],
        ["How it fills the screen", "wallpaper", "background fit fill stretch center tile"],
        ["Let wallpapers move", "wallpaper", "background animated moving live motion"],
        ["Smoothness", "wallpaper", "fps frame rate smooth background"],
        ["Change the wallpaper by itself", "wallpaper", "slideshow rotate background shuffle"],
        ["Where it sits", "topbar", "customize customise top bar island move remove add pieces icons buttons music stats tray layout"],
        ["24-hour clock", "topbar", "time format am pm 12 hour"],
        ["Show seconds", "topbar", "clock time"],
        ["Show the date next to the time", "topbar", "clock calendar day"],
        ["Volume icon", "topbar", "sound top bar icon hide"],
        ["Warning icons", "topbar", "alerts status microphone updates top bar"],
        ["Temperatures", "topbar", "cpu gpu ram stats top bar"],
        ["Hide after the mouse leaves", "panels", "dock taskbar autohide delay"],
        ["Go quiet while a game is full screen", "panels", "gaming games fullscreen performance focus"],
        ["Do not disturb", "notifications", "dnd quiet focus silence mute notifications"],
        ["Play a sound", "notifications", "notification sound chime audio"],
        ["Send a test notification", "notifications", "test try notification"],
        ["Quieted apps", "notifications", "muted silenced apps notifications"],
        ["Search the web with", "launcher", "google duckduckgo brave bing startpage search engine browser"],
        ["Hidden apps", "launcher", "apps launcher hide unhide"],
        ["Paste right away", "launcher", "clipboard copy paste history"],
        ["Change a shortcut", "shortcuts", "keys keyboard shortcuts hotkeys keybinds"],
        ["Displays", "system", "monitor screen resolution refresh rate hz scale"],
        ["Night light", "system", "blue light warm colour evening"],
        ["Sound devices", "system", "audio speakers headset headphones microphone output input"],
        ["Lock screen timing", "system", "lock screensaver sleep timeout idle password"],
        ["Network", "system", "internet ethernet vpn"],
        ["Mouse", "system", "pointer cursor speed acceleration scroll"],
        ["Keyboard", "system", "layout language repeat typing"],
        ["Game controllers", "system", "gamepad joystick controller xbox playstation"],
        ["Date and time", "system", "time zone clock"],
        ["Language and region", "system", "language region locale format numbers currency"],
        ["Apps at start-up", "system", "autostart startup login boot"],
        ["Users", "system", "account password picture avatar"],
        ["Default apps", "system", "browser email default"],
        ["Processor", "about", "cpu about computer specs system info"],
        ["Graphics", "about", "gpu graphics card nvidia about specs"],
        ["Memory", "about", "ram memory about"],
        ["Storage", "about", "disk drive space free storage ssd"],
        ["Copy these details", "about", "help support info"],
        ["Check for updates", "about", "update upgrade software"],
        ["Restart the desktop", "about", "reload restart shell fix broken"]
    ]
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var results: {
        if (!query) return [];
        const words = query.split(/\s+/);
        const out = [];
        for (const [t, p, w] of index) {
            const hay = (t + " " + w + " " + pages.find(x => x.key === p).label).toLowerCase();
            if (!words.every(q => hay.indexOf(q) >= 0)) continue;
            const tl = t.toLowerCase();
            const score = (tl.startsWith(query) ? 3 : 0) + (tl.indexOf(query) >= 0 ? 2 : 0);
            out.push({ title: t, page: p, score: score });
        }
        out.sort((a, b) => b.score - a.score);
        return out.slice(0, 12);
    }
    property int sel: 0
    onQueryChanged: sel = 0
    function openResult(r) {
        if (!r) return;
        const i = pages.findIndex(p => p.key === r.page);
        search.text = "";
        SettingsUi.flash = "";
        go(i);
        Qt.callLater(() => SettingsUi.flash = r.title);
    }

    onWantChanged: if (want) { search.text = ""; search.forceActiveFocus(); flick.contentY = 0; }

    Connections {
        target: SettingsUi
        function onReveal(row) {
            const y = row.mapToItem(holder, 0, 0).y;
            scrollTo.to = Math.max(0, Math.min(flick.contentHeight - flick.height, y - 90));
            scrollTo.restart();
        }
        function onSaved() { savedPill.ping(); }
    }
    NumberAnimation { id: scrollTo; target: flick; property: "contentY"; duration: Theme.anim.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }

    IpcHandler {
        target: "settings"
        enabled: win.modelData.name === Config.mainScreen
        function open(): void { Ui.show("settings"); }
        function close(): void { if (Ui.open === "settings") Ui.close(); }
        function page(name: string): void {
            const i = win.pages.findIndex(p => p.key === name);
            if (i >= 0) win.go(i);
            Ui.show("settings");
        }
        // "wallpaper" = follow the wallpaper again, else a fixed "#rrggbb".
        function accent(v: string): string {
            if (v === "wallpaper") Wallpaper.followWallpaper(true); else Wallpaper.setAccent(v);
            return v;
        }
        function state(): string { return JSON.stringify({ open: win.want, page: win.pages[win.page].key, query: win.query, results: win.results.map(r => r.title) }); }
        // Type into the search box (for tests/screenshots).
        function find(text: string): void { Ui.show("settings"); search.text = text; }
        function pick(): void { win.openResult(win.results[win.sel]); }
    }

    // ---- scrim ----
    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Theme.color.scrim
        opacity: win.want ? 1 : 0
        Behavior on opacity { AnimInOut { entering: win.want } }
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }
    }

    // ---- card ----
    Item {
        id: card
        width: Math.min(980, win.width - 80)
        height: Math.min(680, win.height - 120)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: win.want ? 0 : 14
        layer.enabled: opacity < 1 || scale < 1
        layer.smooth: true
        opacity: win.want ? 1 : 0
        scale: win.want ? 1 : 0.97
        Behavior on opacity { AnimInOut { entering: win.want } }
        Behavior on scale { AnimInOut { entering: win.want } }
        Behavior on anchors.verticalCenterOffset { AnimInOut { entering: win.want } }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg + 4
            color: Theme.color.surface
            border.width: 1
            border.color: Theme.color.border
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.6)
                shadowBlur: 1.0
                shadowVerticalOffset: 12
                autoPaddingEnabled: true
            }
        }
        MouseArea { anchors.fill: parent; onClicked: search.forceActiveFocus() }

        // ---- sidebar ----
        Item {
            id: side
            width: 248
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Theme.radius.lg + 3
                color: Qt.darker(Theme.color.surface, 1.12)
                Rectangle {   // square off the inner edge
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.radius
                    color: parent.color
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.color.border
            }

            StyledText {
                id: heading
                x: 22
                y: 24
                text: "Settings"
                font.pixelSize: Theme.font.xl
                font.weight: Font.DemiBold
            }

            // Search: typing anywhere in the window lands here.
            Rectangle {
                id: searchBox
                anchors.top: heading.bottom
                anchors.topMargin: 16
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 13
                height: 36
                radius: Theme.radius.md
                color: Theme.color.surface2
                border.width: 1
                border.color: search.text ? Qt.alpha(Theme.color.accent, 0.5) : Theme.color.border
                Behavior on border.color { HoverColor { entering: search.text !== "" } }
                Icon {
                    id: searchIcon
                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    name: "search"
                    size: 15
                    color: Theme.color.textFaint
                }
                StyledText {
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: "Search settings"
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textFaint
                }
                TextInput {
                    id: search
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 9
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.color.text
                    font.family: Theme.font.family
                    font.pixelSize: Theme.font.md
                    selectionColor: Theme.color.accentSoft
                    selectedTextColor: Theme.color.text
                    clip: true
                    focus: true
                    cursorDelegate: Rectangle { width: 2; color: Theme.color.accent; radius: 1; visible: search.activeFocus }
                    Keys.onPressed: e => {
                        const q = win.query !== "";
                        if (e.key === Qt.Key_Escape) { if (search.text) search.text = ""; else Ui.close(); }
                        else if (q && e.key === Qt.Key_Down) win.sel = Math.min(win.results.length - 1, win.sel + 1);
                        else if (q && e.key === Qt.Key_Up) win.sel = Math.max(0, win.sel - 1);
                        else if (q && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) win.openResult(win.results[win.sel]);
                        else if (!q && (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier)))) win.go(win.page + 1);
                        else if (!q && (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab)) win.go(win.page - 1);
                        else if (e.key === Qt.Key_PageDown) flick.flick(0, -2400);
                        else if (e.key === Qt.Key_PageUp) flick.flick(0, 2400);
                        else return;
                        e.accepted = true;
                    }
                }
            }

            // Search results (replace the section list while typing).
            Column {
                anchors.top: searchBox.bottom
                anchors.topMargin: 10
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 13
                spacing: 2
                visible: win.query !== ""
                StyledText {
                    visible: win.results.length === 0
                    leftPadding: 12
                    topPadding: 8
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Nothing found for “" + search.text.trim() + "”. Try another word, like “sound”, “clock” or “dock”."
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textFaint
                }
                Repeater {
                    model: win.results
                    delegate: Rectangle {
                        id: res
                        required property var modelData
                        required property int index
                        readonly property bool selected: win.sel === index
                        width: parent.width
                        height: 46
                        radius: Theme.radius.md
                        color: selected ? Theme.color.accentSoft : rm.containsMouse ? Theme.color.hover : "transparent"
                        border.width: selected ? 1 : 0
                        border.color: Qt.alpha(Theme.color.accent, 0.28)
                        Behavior on color { HoverColor { entering: res.selected || rm.containsMouse } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            width: parent.width - 24
                            spacing: 1
                            StyledText { text: res.modelData.title; width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.font.md }
                            StyledText {
                                text: win.pages.find(p => p.key === res.modelData.page).label
                                font.pixelSize: Theme.font.xs
                                color: Theme.color.textFaint
                            }
                        }
                        MouseArea {
                            id: rm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: win.sel = res.index
                            onClicked: win.openResult(res.modelData)
                        }
                    }
                }
            }

            Item {
                id: navList
                visible: win.query === ""
                anchors.top: searchBox.bottom
                anchors.topMargin: 12
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 13
                height: win.pages.length * 42

                // Gliding highlight plate behind the chosen section.
                Rectangle {
                    width: parent.width
                    height: 38
                    y: win.page * 42
                    radius: Theme.radius.md
                    color: Theme.color.accentSoft
                    border.width: 1
                    border.color: Qt.alpha(Theme.color.accent, 0.28)
                    Behavior on y { Anim { duration: Theme.anim.slow; easing.bezierCurve: Theme.anim.enter } }
                }

                Repeater {
                    model: win.pages
                    delegate: Item {
                        id: nav
                        required property var modelData
                        required property int index
                        readonly property bool chosen: win.page === index
                        width: navList.width
                        height: 38
                        y: index * 42
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius.md
                            color: Theme.color.hover
                            opacity: navMouse.containsMouse && !nav.chosen ? 1 : 0
                            Behavior on opacity { HoverAnim { entering: navMouse.containsMouse } }
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            spacing: 12
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: nav.modelData.icon
                                size: 17
                                color: nav.chosen ? Theme.color.accent : Theme.color.textDim
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: nav.modelData.label
                                font.pixelSize: Theme.font.md
                                font.weight: nav.chosen ? Font.Medium : Font.Normal
                                color: nav.chosen || navMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                            }
                        }
                        MouseArea {
                            id: navMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { win.go(nav.index); search.forceActiveFocus(); }
                        }
                    }
                }
            }

            // Bottom: KDE's own settings for everything else.
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                anchors.rightMargin: 13
                height: 40
                radius: Theme.radius.md
                color: kdeMouse.containsMouse ? Theme.color.hover : "transparent"
                Behavior on color { HoverColor { entering: kdeMouse.containsMouse } }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12
                    spacing: 12
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "gear"; size: 17; color: Theme.color.textFaint }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "More in System Settings"
                        font.pixelSize: Theme.font.sm
                        color: kdeMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                    }
                }
                MouseArea {
                    id: kdeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings"]); }
                }
            }
        }

        // ---- page ----
        Item {
            id: content
            anchors.left: side.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            clip: true

            StyledText {
                id: pageTitle
                x: 36
                y: 24
                text: win.pages[win.page].label
                font.pixelSize: Theme.font.xl
                font.weight: Font.DemiBold
            }
            // "Saved" tick: changes save on their own; this just says so.
            Rectangle {
                id: savedPill
                anchors.left: pageTitle.right
                anchors.leftMargin: 14
                anchors.verticalCenter: pageTitle.verticalCenter
                height: 24
                width: savedRow.implicitWidth + 18
                radius: 12
                color: Theme.color.accentSoft
                opacity: 0
                function ping() { savedAnim.restart(); }
                Row {
                    id: savedRow
                    anchors.centerIn: parent
                    spacing: 5
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 13; color: Theme.color.accent }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Saved"; font.pixelSize: Theme.font.xs + 1; color: Theme.color.text }
                }
                SequentialAnimation {
                    id: savedAnim
                    NumberAnimation { target: savedPill; property: "opacity"; to: 1; duration: Theme.anim.fast; easing.type: Easing.OutCubic }
                    PauseAnimation { duration: 1400 }
                    NumberAnimation { target: savedPill; property: "opacity"; to: 0; duration: Theme.anim.slow; easing.type: Easing.InOutQuad }
                }
            }
            IconButton {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                icon: "close"
                size: 30
                iconSize: 16
                color: Theme.color.textDim
                tooltip: "Close (Esc)"
                onClicked: Ui.close()
            }

            Flickable {
                id: flick
                anchors.top: pageTitle.bottom
                anchors.topMargin: 18
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                contentWidth: width
                contentHeight: holder.height + 36
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 4000
                ScrollBar.vertical: ScrollBar {
                    id: bar
                    policy: flick.contentHeight > flick.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                    contentItem: Rectangle {
                        implicitWidth: bar.hovered || bar.pressed ? 6 : 4
                        radius: 3
                        color: bar.pressed ? Theme.color.textDim : Theme.color.textFaint
                        opacity: bar.active || bar.hovered ? 1 : 0.35
                        Behavior on opacity { HoverAnim { entering: bar.active || bar.hovered } }
                    }
                }

                Item {
                    id: holder
                    x: 36
                    width: flick.width - 72
                    height: loader.item ? loader.item.implicitHeight : 0

                    Loader {
                        id: loader
                        width: parent.width
                        // Unloaded while closed, so no page keeps ticking in the background.
                        active: win.visible
                        source: win.pages[win.page].file
                        onLoaded: {
                            flick.contentY = 0;
                            item.width = Qt.binding(() => holder.width);
                            enter.restart();
                        }
                    }
                    // New page: a short rise + fade, from the direction you moved in.
                    ParallelAnimation {
                        id: enter
                        NumberAnimation { target: loader; property: "opacity"; from: 0; to: 1; duration: Theme.anim.med; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
                        NumberAnimation { target: loader; property: "y"; from: 14 * win.dir; to: 0; duration: Theme.anim.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
                    }
                }
            }
        }
    }
}
