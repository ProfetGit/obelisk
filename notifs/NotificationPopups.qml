import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// Pop-ups stacked in the bottom-right corner of the main screen, newest at the
// bottom. They slide in from the right, glide up as others arrive, and leave
// to the right.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool primary: modelData.name === Config.mainScreen
    readonly property int maxShown: 4

    screen: modelData
    anchors { right: true; bottom: true }
    implicitWidth: 420
    implicitHeight: 900
    exclusionMode: ExclusionMode.Ignore
    // Beside the assistant, never on top of its text box.
    readonly property bool besideAi: Ui.open === "ai" || (Config.settings.aiPinned && !GameMode.sleeping && !Ai.aside)
    property real shift: besideAi ? (Config.settings.aiWide ? 720 : 480) + 10 : 0
    Behavior on shift { Anim { duration: Theme.anim.slow } }
    margins.right: Math.round(shift)
    color: "transparent"
    visible: primary && (shown.count > 0 || menu.shown || leaving.running)
    Timer { id: leaving; interval: 600 }
    WlrLayershell.namespace: "obelisk-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    // Only takes the keyboard while you write in a quick-reply field.
    property bool replying: false
    onReplyingChanged: if (!replying) Tasks.giveBackKeyboard()
    WlrLayershell.keyboardFocus: replying ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // The control center lists them; don't stack pop-ups on top of it.
    readonly property bool hiddenByPanel: Ui.open === "control"

    // Only the cards take input.
    mask: Region {
        Region { item: list.count > 0 && !win.hiddenByPanel ? cardsArea : nothing }
        Region { item: menu.shown ? menu : nothing }
    }

    // Right-click a pop-up: the less common "stop showing this" choices.
    property var menuN: null
    property point menuAt: Qt.point(0, 0)
    function openMenu(n, at) {
        menuN = n;
        const kind = Notifs.kindOf(n);
        const app = n.appName || "this app";
        menu.entries = [
            { text: "Hide pop-ups from " + app, icon: "bellOff", action: "hide" },
            Notifs.isSilencedApp(n.appName)
                ? { text: "Turn sound back on for " + app, icon: "volHigh", action: "sound" }
                : { text: "No sound from " + app, icon: "volMute", action: "sound" }
        ].concat(kind ? [Notifs.isSilencedKind(kind)
                ? { text: "Sound back on for " + Notifs.kindLabel(kind), icon: "volHigh", action: "kind" }
                : { text: "No sound for " + Notifs.kindLabel(kind), icon: "volMute", action: "kind" }] : [])
         .concat([{ separator: true },
                  { text: "Dismiss", icon: "close", action: "dismiss" },
                  { text: "Clear all from " + app, icon: "trash", action: "clearapp" }]);
        menuAt = win.contentItem.mapFromItem(null, at.x, at.y);
        menu.shown = true;
        menuClose.restart();   // closes on its own if the pointer never goes to it
    }
    function runMenu(e) {
        menu.shown = false;
        const n = menuN;
        if (!n) return;
        if (e.action === "hide") Notifs.setMuted(n.appName, true);
        else if (e.action === "sound") Notifs.setSilencedApp(n.appName, !Notifs.isSilencedApp(n.appName));
        else if (e.action === "kind") Notifs.setSilencedKind(Notifs.kindOf(n), !Notifs.isSilencedKind(Notifs.kindOf(n)));
        else if (e.action === "dismiss") n.dismiss();
        else if (e.action === "clearapp") Notifs.dismissGroup(n.appName || "Notification");
    }
    property bool menuHovered: false
    Timer { id: menuClose; interval: win.menuHovered ? 900 : 5000; onTriggered: menu.shown = false }
    Item { id: nothing }

    ListModel { id: shown; onCountChanged: if (count === 0) leaving.restart() }

    // Where the stacked cards actually are (the list grows upward from the
    // bottom, so its contentItem rect is not where the cards are drawn).
    Item {
        id: cardsArea
        x: list.x
        width: list.width
        y: list.y + list.height - Math.min(list.height, list.contentHeight) - 4
        height: Math.min(list.height, list.contentHeight) + 8
    }

    function remove(id) {
        for (let i = 0; i < shown.count; i++)
            if (shown.get(i).nid === id) { shown.remove(i); return; }
    }

    Connections {
        target: Notifs
        function onPopup(id) {
            if (!win.primary) return;
            win.remove(id);
            // Newest sits in the corner; older ones glide up and the oldest leaves.
            shown.insert(0, { nid: id });
            while (shown.count > win.maxShown) shown.remove(shown.count - 1);
        }
        function onUnpop(id) { win.remove(id); }
    }

    ListView {
        id: list
        opacity: win.hiddenByPanel ? 0 : 1
        Behavior on opacity { AnimInOut { entering: !win.hiddenByPanel } }
        anchors.fill: parent
        anchors.margins: 14
        anchors.bottomMargin: 14
        verticalLayoutDirection: ListView.BottomToTop
        spacing: 10
        interactive: false
        model: shown

        delegate: Item {
            id: slot
            required property int nid
            required property int index
            width: list.width
            height: card.height

            NotificationCard {
                id: card
                width: parent.width
                n: slot.nid >= 0 ? Notifs.byId(slot.nid) : null
                summaryText: Notifs.summary === 1 ? "1 notification arrived" : Notifs.summary + " notifications arrived"
                onExpired: {
                    const done = n;
                    win.remove(slot.nid);
                    if (done?.transient) done.expire();
                }
                onMenuRequested: at => { if (n) win.openMenu(n, at); }
                onReplyingChanged: win.replying = replying
                Component.onDestruction: if (replying) win.replying = false
            }
        }

        add: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.anim.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
                NumberAnimation { property: "x"; from: 60; to: 0; duration: Theme.anim.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
            }
        }
        remove: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 0; duration: Theme.anim.med; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.exit }
                NumberAnimation { property: "x"; to: 70; duration: Theme.anim.med; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.exit }
            }
        }
        // Also finishes the entrance: a card pushed up while it still slides in would
        // otherwise stay half faded.
        displaced: Transition {
            ParallelAnimation {
                NumberAnimation { properties: "y"; duration: Theme.anim.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.standard }
                NumberAnimation { property: "opacity"; to: 1; duration: Theme.anim.med }
                NumberAnimation { property: "x"; to: 0; duration: Theme.anim.med }
            }
        }
    }

    PopMenu {
        id: menu
        upward: true
        // Above the pointer, kept inside the window (size is known only after layout).
        x: Math.max(8, Math.min(win.width - width - 8, win.menuAt.x - width + 24))
        y: Math.max(8, win.menuAt.y - height - 8)
        onPicked: e => win.runMenu(e)
        HoverHandler { onHoveredChanged: { win.menuHovered = hovered; if (hovered) menuClose.stop(); else menuClose.restart(); } }
    }
}
