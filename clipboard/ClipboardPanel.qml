import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// Meta+V, like Win+V: a small panel at the mouse with what you copied, newest first.
// Click (or Enter) pastes it into the app you were in (clipAutoPaste); "…" or right-click
// for paste / copy only / open link / pin / delete; typing searches; "Clear all" keeps pinned.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool hasPoint: Ui.clipX >= 0
    readonly property bool onThisScreen: hasPoint
        ? Ui.clipX >= modelData.x && Ui.clipX < modelData.x + modelData.width && Ui.clipY >= modelData.y && Ui.clipY < modelData.y + modelData.height
        : modelData.name === Config.mainScreen
    readonly property bool want: Ui.open === "clipboard" && onThisScreen

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: want || card.opacity > 0.01
    WlrLayershell.namespace: "obelisk-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Only the card takes clicks while closing; when open, a click anywhere else closes it.
    mask: Region { item: win.want ? catcher : card }

    readonly property string query: search.text.trim().toLowerCase()
    readonly property var items: query
        ? Clipboard.items.filter(i => i.kind === "text" ? i.text.toLowerCase().indexOf(query) >= 0 : "image picture".indexOf(query) >= 0)
        : Clipboard.items
    readonly property bool anyUnpinned: Clipboard.items.some(i => !i.pinned)
    property bool menuOpen: false
    property var menuItem: null
    property bool confirmClear: false
    property bool touched: false    // false until you move in the list: it then stays at the newest

    function isLink(it) { return it && it.kind === "text" && /^(https?:\/\/|www\.)\S+$/i.test(it.text.trim()); }
    function close() { menuOpen = false; Ui.close(); }
    function paste(i) {
        const it = items[i];
        if (!it) return;
        close();
        Clipboard.paste(it);
    }
    function openMenu(i, anchor) {
        const it = items[i];
        if (!it) return;
        list.currentIndex = i;
        menuItem = it;
        const e = Config.settings.clipAutoPaste
            ? [{ text: "Paste", icon: "paste", action: "paste" }, { text: "Copy only", icon: "copy", action: "copy" }]
            : [{ text: "Copy", icon: "copy", action: "copy" }];
        if (isLink(it)) e.push({ text: "Open link", icon: "open", action: "open" });
        e.push({ separator: true });
        e.push({ text: it.pinned ? "Unpin" : "Pin", icon: it.pinned ? "unpin" : "pin", action: "pin" });
        e.push({ text: "Delete", icon: "trash", action: "delete", danger: true });
        menu.entries = e;
        const p = anchor.mapToItem(card, anchor.width, anchor.height);
        menu.x = Math.max(8, Math.min(p.x - menu.width, card.width - menu.width - 8));
        menu.y = Math.max(8, Math.min(p.y + 4, card.height - menu.height - 8));
        menuOpen = true;
    }
    function runMenu(e) {
        menuOpen = false;
        const it = menuItem;
        if (!it) return;
        if (e.action === "paste") { close(); Clipboard.paste(it); }
        else if (e.action === "copy") { Clipboard.copy(it); close(); }
        else if (e.action === "open") { const t = it.text.trim(); Qt.openUrlExternally(/^www\./i.test(t) ? "https://" + t : t); close(); }
        else if (e.action === "pin") Clipboard.setPinned(it, !it.pinned);
        else if (e.action === "delete") remove(it);
    }
    function remove(it) { settling.restart(); touched = true; Clipboard.remove(it); }
    function select(i) {
        menuOpen = false;
        touched = true;
        list.currentIndex = Math.max(0, Math.min(items.length - 1, i));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }
    function toTop() { list.currentIndex = 0; list.positionViewAtBeginning(); }
    onItemsChanged: if (!touched) Qt.callLater(toTop)
    Timer { id: settling; interval: 400 }

    onWantChanged: {
        menuOpen = false;
        confirmClear = false;
        if (!want) return;
        touched = false;
        search.text = "";
        Clipboard.refresh();
        toTop();
        search.forceActiveFocus();
    }
    onQueryChanged: { touched = false; Qt.callLater(toTop); }
    Timer { id: clearTimeout; interval: 3000; onTriggered: win.confirmClear = false }

    // Where the card goes: just below-right of the pointer, kept on screen, flipped up if needed.
    readonly property real px: hasPoint ? Ui.clipX - modelData.x : modelData.width / 2 - card.width / 2
    readonly property real py: hasPoint ? Ui.clipY - modelData.y : modelData.height * 0.22
    readonly property bool flipUp: hasPoint && py + 12 + card.height > height - 12

    MouseArea {
        id: catcher
        anchors.fill: parent
        onClicked: win.close()
    }

    Item {
        id: card
        width: 380
        height: Math.min(560, header.height + field.height + 8 + Math.max(list.contentHeight, 150) + footer.height + 6)
        x: Math.round(Math.max(12, Math.min(win.px + (win.hasPoint ? 4 : 0), win.width - width - 12)))
        y: Math.round(win.flipUp ? Math.max(12, win.py - 8 - height) : Math.max(12, win.py + (win.hasPoint ? 12 : 0)))
        transformOrigin: win.flipUp ? Item.BottomLeft : Item.TopLeft
        layer.enabled: opacity < 1 || scale < 1
        layer.smooth: true
        opacity: win.want ? 1 : 0
        scale: win.want ? 1 : 0.95
        Behavior on opacity { AnimInOut { entering: win.want } }
        Behavior on scale { AnimInOut { entering: win.want } }
        Behavior on height { enabled: win.want; Anim {} }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: Theme.color.surface
            border.width: 1
            border.color: Theme.color.border
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.55)
                shadowBlur: 0.8
                shadowVerticalOffset: 8
                autoPaddingEnabled: true
            }
        }
        MouseArea { anchors.fill: parent; onClicked: { win.menuOpen = false; search.forceActiveFocus(); } }

        // ---- title, count, clear all ----
        Item {
            id: header
            width: parent.width
            height: 46

            Row {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Clipboard"
                    font.pixelSize: Theme.font.lg
                    font.weight: Font.DemiBold
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Clipboard.items.length > 0
                    text: win.query ? `${win.items.length} of ${Clipboard.items.length}` : Clipboard.items.length
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textFaint
                }
            }

            // Second click confirms; it forgets the click after 3 s.
            Rectangle {
                id: clearBtn
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                width: clearText.implicitWidth + 20
                radius: Theme.radius.sm
                visible: win.anyUnpinned
                color: win.confirmClear ? Qt.alpha(Theme.color.danger, 0.16) : clearMouse.containsMouse ? Theme.color.hover : "transparent"
                Behavior on color { HoverColor { entering: clearMouse.containsMouse || win.confirmClear } }
                Behavior on width { Anim { duration: Theme.anim.fast } }
                StyledText {
                    id: clearText
                    anchors.centerIn: parent
                    text: win.confirmClear ? "Click again to clear" : "Clear all"
                    font.pixelSize: Theme.font.sm
                    color: win.confirmClear ? Theme.color.danger : clearMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                }
                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        win.menuOpen = false;
                        if (!win.confirmClear) { win.confirmClear = true; clearTimeout.restart(); return; }
                        win.confirmClear = false;
                        search.text = "";
                        settling.restart();
                        win.touched = false;
                        Clipboard.clear();
                    }
                }
                Tooltip { text: "Pinned items stay"; show: clearMouse.containsMouse && !win.confirmClear }
            }
        }

        // ---- search (typing anywhere lands here) ----
        Rectangle {
            id: field
            x: 10
            y: header.height
            width: parent.width - 20
            height: 34
            radius: Theme.radius.md
            color: Theme.color.surface2
            border.width: 1
            border.color: search.activeFocus && search.text ? Qt.alpha(Theme.color.accent, 0.45) : Theme.color.border
            Behavior on border.color { HoverColor { entering: search.text !== "" } }

            Icon {
                id: searchIcon
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 15
                color: search.text ? Theme.color.text : Theme.color.textFaint
            }
            StyledText {
                anchors.left: searchIcon.right
                anchors.leftMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text === ""
                text: "Search what you copied"
                font.pixelSize: Theme.font.sm
                color: Theme.color.textFaint
            }
            TextInput {
                id: search
                anchors.left: searchIcon.right
                anchors.leftMargin: 9
                anchors.right: clearSearch.left
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.color.text
                font.family: Theme.font.family
                font.pixelSize: Theme.font.md
                selectionColor: Theme.color.accentSoft
                selectedTextColor: Theme.color.text
                clip: true
                cursorDelegate: Rectangle { width: 2; color: Theme.color.accent; radius: 1; visible: search.activeFocus }
                // List keys work while typing.
                Keys.onPressed: e => {
                    const n = win.items.length;
                    const page = Math.max(1, Math.floor(list.height / 70));
                    if (e.key === Qt.Key_Escape) {
                        if (win.menuOpen) win.menuOpen = false;
                        else if (search.text) search.text = "";
                        else win.close();
                    }
                    else if (e.key === Qt.Key_Down) win.select(list.currentIndex + 1);
                    else if (e.key === Qt.Key_Up) win.select(list.currentIndex - 1);
                    else if (e.key === Qt.Key_PageDown) win.select(list.currentIndex + page);
                    else if (e.key === Qt.Key_PageUp) win.select(list.currentIndex - page);
                    else if (e.key === Qt.Key_Home && !search.text) win.select(0);
                    else if (e.key === Qt.Key_End && !search.text) win.select(n - 1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.paste(list.currentIndex);
                    else if (e.key === Qt.Key_Delete && !search.text) { const it = win.items[list.currentIndex]; if (it) win.remove(it); }
                    else if (e.key === Qt.Key_Menu) { const d = list.currentItem; if (d) win.openMenu(list.currentIndex, d.moreButton); }
                    else return;
                    e.accepted = true;
                }
            }
            IconButton {
                id: clearSearch
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                size: 26
                icon: "close"
                iconSize: 12
                color: Theme.color.textDim
                opacity: search.text ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { Anim { duration: Theme.anim.fast } }
                onClicked: { search.text = ""; search.forceActiveFocus(); }
            }
        }

        // ---- entries ----
        ListView {
            id: list
            x: 10
            y: field.y + field.height + 8
            width: parent.width - 20
            height: parent.height - y - footer.height - 4
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Compares entries, so deleting or pinning one leaves the rest where they are.
            model: ScriptModel { values: win.items; objectProp: "uid" }
            currentIndex: 0
            highlightFollowsCurrentItem: false
            onContentYChanged: win.menuOpen = false
            onMovementStarted: win.touched = true
            SmoothWheel { view: list; onWheel: win.touched = true }

            // Only a deletion moves the rows; searching and opening show the result at once.
            remove: Transition { enabled: settling.running; NumberAnimation { property: "opacity"; to: 0; duration: Theme.anim.fast } }
            displaced: Transition {
                enabled: settling.running
                ParallelAnimation {
                    NumberAnimation { property: "y"; duration: Theme.anim.med; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "opacity"; to: 1; duration: Theme.anim.fast }
                }
            }

            // Thin bar that widens under the pointer; drag it or click the track to jump.
            ScrollBar.vertical: ScrollBar {
                id: bar
                policy: list.contentHeight > list.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                minimumSize: 0.08
                padding: 0
                width: 10
                background: Item {}
                contentItem: Rectangle {
                    implicitWidth: 10
                    radius: width / 2
                    color: bar.pressed ? Theme.color.textDim : bar.hovered ? Theme.color.textFaint : Qt.alpha(Theme.color.textFaint, 0.7)
                    opacity: bar.active || bar.hovered || bar.pressed || list.moving ? 1 : 0.35
                    Behavior on opacity { HoverAnim { entering: bar.active || bar.hovered } }
                    Behavior on color { HoverColor { entering: bar.hovered || bar.pressed } }
                    width: bar.hovered || bar.pressed ? 8 : 4
                    x: bar.width - width - 1
                    Behavior on width { HoverAnim { entering: bar.hovered || bar.pressed } }
                }
            }

            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool selected: list.currentIndex === index
                readonly property bool hovered: entryMouse.containsMouse || moreBtn.hovered
                readonly property bool link: win.isLink(modelData)
                readonly property alias moreButton: moreBtn
                width: list.width - (bar.visible ? 12 : 0)
                height: body.height + 24

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius.md
                    color: entry.hovered ? Theme.color.surface3 : Theme.color.surface2
                    border.width: 1
                    border.color: entry.selected ? Qt.alpha(Theme.color.accent, 0.6) : "transparent"
                    Behavior on color { HoverColor { entering: entry.hovered } }
                    Behavior on border.color { HoverColor { entering: entry.selected } }
                    scale: entryMouse.pressed ? 0.985 : 1
                    Behavior on scale { Anim { duration: Theme.anim.fast } }
                }

                MouseArea {
                    id: entryMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onEntered: { if (!win.menuOpen) list.currentIndex = entry.index; }
                    onClicked: m => {
                        if (m.button === Qt.RightButton) win.openMenu(entry.index, moreBtn);
                        else if (m.button === Qt.MiddleButton) Clipboard.setPinned(entry.modelData, !entry.modelData.pinned);
                        else win.paste(entry.index);
                    }
                }

                Column {
                    id: body
                    x: 12
                    y: 12
                    width: parent.width - 24 - (entry.modelData.pinned ? 56 : 34)
                    spacing: 6

                    Row {
                        visible: entry.modelData.kind === "text"
                        width: parent.width
                        spacing: 7
                        Icon {
                            id: linkIcon
                            visible: entry.link
                            y: 2
                            name: "link"
                            size: 14
                            color: Theme.color.accent
                        }
                        StyledText {
                            width: parent.width - (entry.link ? linkIcon.width + 7 : 0)
                            text: entry.modelData.text.replace(/\t/g, "    ").replace(/\n\s*\n/g, "\n").trim()
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            maximumLineCount: entry.link ? 2 : 4
                            elide: Text.ElideRight
                            font.pixelSize: Theme.font.md
                            lineHeight: 1.15
                            color: entry.link ? Theme.color.accent : Theme.color.text
                        }
                    }

                    Image {
                        id: pic
                        visible: entry.modelData.kind === "image"
                        source: entry.modelData.kind === "image" ? "file://" + entry.modelData.image : ""
                        readonly property real aspect: entry.modelData.h > 0 ? entry.modelData.w / entry.modelData.h : 1.6
                        width: visible ? Math.min(parent.width, 150 * aspect, entry.modelData.w || parent.width) : 0
                        height: visible ? Math.round(width / aspect) : 0
                        sourceSize: Qt.size(Math.max(1, width * 2), Math.max(1, height * 2))
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                        layer.enabled: visible
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: picMask }
                        Rectangle {
                            id: picMask
                            width: pic.width
                            height: pic.height
                            radius: Theme.radius.sm
                            visible: false
                            layer.enabled: true
                        }
                    }
                    StyledText {
                        visible: entry.modelData.kind === "image"
                        text: `Picture · ${entry.modelData.w} × ${entry.modelData.h}`
                        font.pixelSize: Theme.font.xs
                        color: Theme.color.textFaint
                    }
                }

                // Pinned mark stays; "…" shows on hover or when selected (like Windows).
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    y: 6
                    spacing: 0
                    Item {
                        visible: entry.modelData.pinned
                        width: 22
                        height: 28
                        Icon { anchors.centerIn: parent; name: "pin"; size: 14; color: Theme.color.accent }
                    }
                    IconButton {
                        id: moreBtn
                        icon: "more"
                        iconSize: 15
                        size: 28
                        color: Theme.color.textDim
                        opacity: entry.hovered || entry.selected ? 1 : 0
                        Behavior on opacity { HoverAnim { entering: entry.hovered || entry.selected } }
                        tooltip: "More options"
                        onClicked: win.openMenu(entry.index, moreBtn)
                    }
                }
            }
        }

        // Nothing copied yet / nothing found.
        Column {
            anchors.centerIn: list
            spacing: 8
            visible: Clipboard.loaded && win.items.length === 0
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: win.query ? "search" : "clipboard"; size: 28; color: Theme.color.textFaint }
            StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: win.query ? "No matches" : "Nothing copied yet"; color: Theme.color.textDim }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.query ? "Try fewer or different words." : "Copy something and it shows up here."
                font.pixelSize: Theme.font.sm
                color: Theme.color.textFaint
            }
        }

        // ---- how to use it ----
        Item {
            id: footer
            anchors.bottom: parent.bottom
            width: parent.width
            height: 30
            Rectangle { width: parent.width; height: 1; color: Theme.color.border }
            StyledText {
                anchors.centerIn: parent
                text: Config.settings.clipAutoPaste ? "Click to paste  ·  Right-click for more  ·  Esc to close" : "Click to copy  ·  Right-click for more  ·  Esc to close"
                font.pixelSize: Theme.font.xs
                color: Theme.color.textFaint
            }
        }

        PopMenu {
            id: menu
            upward: false
            shown: win.menuOpen
            z: 10
            onPicked: e => win.runMenu(e)
        }
    }
}
