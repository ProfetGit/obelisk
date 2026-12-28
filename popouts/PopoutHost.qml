import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// The pop-up card under the bar, one per screen, always mapped (no surface
// creation when opening, so the very first frames of the motion are shown).
// Opening: the card grows out of the island that was clicked. Switching from
// one pop-up to another: the card morphs to the new size and place.
PanelWindow {
    id: host
    required property ShellScreen modelData
    readonly property bool primary: modelData.name === Config.mainScreen
    readonly property int barHeight: 42

    readonly property var pages: [stats, control, calendar, windowMenu, updates, music, downloads]
    // The card shows on the screen whose island was clicked.
    readonly property bool here: Ui.anchorScreen === "" ? primary : Ui.anchorScreen === modelData.name
    readonly property Item page: here ? (pages.find(p => p.want) ?? null) : null
    readonly property bool open: page !== null

    // Size/place of the card; kept from the last page while it closes.
    property real cardW: 380
    property real cardH: 200
    property real cardX: 0
    // Animate size/place only while the card is already showing (switching
    // pages, content growing); opening from closed appears in place.
    readonly property bool morph: sheet.opacity > 0.5

    function anchorCentre() {
        return Ui.anchorWidth === 0 ? modelData.width - 8 - cardW / 2 : Ui.anchorX + Ui.anchorWidth / 2;
    }
    function place(w) {
        // The screen's width: the window has none yet the first time a card opens.
        const c = Ui.anchorWidth === 0 ? modelData.width - 8 - w / 2 : Ui.anchorX + Ui.anchorWidth / 2;
        return Math.round(Math.max(8, Math.min(modelData.width - w - 8, c - w / 2)));
    }

    onPageChanged: {
        if (!page) return;
        cardW = page.cardWidth;
        cardX = place(page.cardWidth);
    }
    Binding { target: host; property: "cardH"; value: host.page?.cardHeight ?? 0; when: host.open; restoreMode: Binding.RestoreNone }

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // Gone once it has faded out: only then does KWin give the keyboard back to your window.
    visible: open || sheet.opacity > 0.01
    // Opened by resting on the bar, not by a click: your typing stays in your window.
    // (A function: as a property it can lag behind `open`, long enough to grab the keyboard.)
    function peek() { return (Ui.open === "music" && !Ui.musicPinned) || (Ui.open === "downloads" && !Ui.downloadsPinned); }
    WlrLayershell.namespace: "obelisk-popout"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open && !peek() ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Closed: no input at all. Open: everything below the bar (outside clicks close).
    Item { id: nothing }
    Item { id: belowBar; y: host.barHeight; width: host.width; height: host.height - host.barHeight }
    mask: Region { item: host.open ? belowBar : nothing }

    MouseArea {
        anchors.fill: parent
        enabled: host.open
        onClicked: Ui.close()
    }
    Item {
        anchors.fill: parent
        focus: host.open
        Keys.onEscapePressed: Ui.close()
    }

    Item {
        id: sheet
        x: host.cardX
        y: host.barHeight + 6
        width: host.cardW
        height: host.cardH
        Behavior on x { enabled: host.morph; Anim { duration: Theme.anim.slow } }
        Behavior on width { enabled: host.morph; Anim { duration: Theme.anim.slow } }
        Behavior on height { enabled: host.morph; Anim { duration: Theme.anim.slow } }

        // Grow from the clicked island: scale around the point under it.
        opacity: host.open ? 1 : 0
        property real grow: host.open ? 1 : 0.92
        property real drop: host.open ? 0 : -10
        transform: [
            Scale {
                origin.x: Math.max(0, Math.min(sheet.width, host.anchorCentre() - sheet.x))
                origin.y: 0
                xScale: sheet.grow
                yScale: sheet.grow
            },
            Translate { y: sheet.drop }
        ]
        Behavior on opacity { AnimInOut { entering: host.open; duration: host.open ? Theme.anim.med : Theme.anim.fast } }
        Behavior on grow { AnimInOut { entering: host.open } }
        Behavior on drop { AnimInOut { entering: host.open } }

        // While moving, draw as one picture so text glides; crisp when settled.
        layer.enabled: opacity < 1 || grow < 1
        layer.smooth: true

        // Shadow drawn once on its own, so hover changes inside don't redo the blur.
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: Theme.color.surface
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.55)
                shadowBlur: 0.7
                shadowVerticalOffset: 6
                autoPaddingEnabled: true
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: Theme.color.surface
            border.width: 1
            border.color: Theme.color.border
        }

        MouseArea { anchors.fill: parent }
        HoverHandler {
            enabled: host.open
            onHoveredChanged: { Ui.musicHoverPopout = hovered; Ui.downloadsHoverPopout = hovered; }
        }
        Item {
            anchors.fill: parent
            clip: true
            StatsPopout { id: stats }
            ControlPopout { id: control }
            CalendarPopout { id: calendar }
            WindowPopout { id: windowMenu }
            UpdatesPopout { id: updates }
            MusicPopout { id: music }
            DownloadsPopout { id: downloads }
        }
    }
}
