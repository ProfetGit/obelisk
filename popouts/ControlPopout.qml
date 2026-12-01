import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components
import qs.notifs

Popout {
    id: root
    name: "control"
    cardWidth: 392

    onWantChanged: { if (want) { Sys.refresh(); outputs.open = false; inputs.open = false; } dndMenu.shown = false; }

    // Do-not-disturb durations (right-click the tile). Floats over the content.
    MouseArea {
        parent: root
        anchors.fill: parent
        z: 19
        visible: dndMenu.shown
        onClicked: dndMenu.shown = false
    }
    PopMenu {
        id: dndMenu
        parent: root
        z: 20
        upward: false
        onPicked: e => {
            dndMenu.shown = false;
            if (e.minutes === -2) Sys.setDnd(false, 0);
            else Sys.setDnd(true, e.minutes);
        }
    }

    // ---- building blocks ---------------------------------------------------
    component Tile: Rectangle {
        id: tile
        property string icon
        property string title
        property string sub
        property bool on: false
        property string settingsPage: ""
        signal clicked()
        signal rightClicked(point at)

        width: (parent.width - 8) / 2
        height: 58
        radius: Theme.radius.md
        color: on ? Theme.color.accentSoft : tileMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
        border.width: 1
        border.color: on ? Qt.alpha(Theme.color.accent, 0.4) : Theme.color.border
        Behavior on color { HoverColor { entering: tile.on || tileMouse.containsMouse } }
        Behavior on border.color { HoverColor { entering: tile.on } }
        scale: tileMouse.pressed ? 0.97 : 1
        Behavior on scale { Anim { duration: Theme.anim.fast } }

        Rectangle {
            id: bubble
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: 34
            radius: 17
            color: tile.on ? Theme.color.accent : Theme.color.surface3
            Behavior on color { CAnim {} }
            Icon {
                anchors.centerIn: parent
                name: tile.icon
                size: 17
                strokeWidth: 1.8
                color: tile.on ? Theme.color.accentText : Theme.color.textDim
            }
        }
        Column {
            anchors.left: bubble.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            StyledText { width: parent.width; text: tile.title; font.weight: Font.Medium; elide: Text.ElideRight }
            StyledText { width: parent.width; text: tile.sub; visible: text !== ""; font.pixelSize: Theme.font.xs; color: Theme.color.textDim; elide: Text.ElideRight }
        }
        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: m => {
                if (m.button === Qt.RightButton) {
                    if (tile.settingsPage) { Ui.close(); Quickshell.execDetached(["systemsettings", tile.settingsPage]); }
                    else tile.rightClicked(Qt.point(m.x, m.y));
                } else tile.clicked();
            }
        }
    }

    component SectionTitle: StyledText {
        font.pixelSize: Theme.font.xs
        font.weight: Font.DemiBold
        font.letterSpacing: 0.6
        color: Theme.color.textFaint
    }

    // Volume row with a mute button, slider, percent and a device picker.
    component SoundRow: Column {
        id: row
        property string icon
        property real value
        property bool muted
        property var devices: []
        property var current: null
        property bool open: false
        property int battery: -1
        signal muteClicked()
        signal moved(real v)
        signal picked(var node)

        width: parent.width
        spacing: 6

        Row {
            width: parent.width
            spacing: 8
            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: row.icon
                iconSize: 17
                color: row.muted ? Theme.color.textFaint : Theme.color.text
                onClicked: row.muteClicked()
            }
            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 26 - 44 - 26 - 24
                value: row.value
                dim: row.muted
                onMoved: v => row.moved(v)
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                horizontalAlignment: Text.AlignRight
                text: row.muted ? "Muted" : Math.round(row.value * 100) + "%"
                color: Theme.color.textDim
                font.pixelSize: Theme.font.sm
                font.features: { "tnum": 1 }
            }
            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevronDown"
                iconSize: 15
                color: Theme.color.textDim
                active: row.open
                rotation: row.open ? 180 : 0
                Behavior on rotation { Anim {} }
                onClicked: row.open = !row.open
            }
        }

        StyledText {
            leftPadding: 34
            width: parent.width
            text: Audio.label(row.current) + (row.battery >= 0 ? "   ·   battery " + row.battery + "%" : "")
            color: Theme.color.textFaint
            font.pixelSize: Theme.font.xs
            elide: Text.ElideRight
        }

        // Device list folds open below.
        Item {
            width: parent.width
            height: row.open ? list.implicitHeight : 0
            clip: true
            opacity: row.open ? 1 : 0
            Behavior on height { Anim { duration: Theme.anim.slow } }
            Behavior on opacity { Anim {} }

            Column {
                id: list
                width: parent.width
                topPadding: 2
                Repeater {
                    model: row.devices
                    Rectangle {
                        required property var modelData
                        readonly property bool isCurrent: modelData === row.current
                        width: list.width
                        height: 32
                        radius: Theme.radius.sm
                        color: devMouse.containsMouse ? Theme.color.surface3 : Qt.alpha(Theme.color.surface3, 0)
                        Behavior on color { HoverColor { entering: devMouse.containsMouse } }
                        Icon {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            name: "check"
                            size: 14
                            color: Theme.color.accent
                            opacity: parent.isCurrent ? 1 : 0
                        }
                        StyledText {
                            x: 34
                            width: parent.width - 44
                            anchors.verticalCenter: parent.verticalCenter
                            text: Audio.label(parent.modelData)
                            color: parent.isCurrent ? Theme.color.text : Theme.color.textDim
                            font.pixelSize: Theme.font.sm
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: devMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { row.picked(parent.modelData); row.open = false; }
                        }
                    }
                }
            }
        }
    }

    component Divider: Rectangle { width: parent.width; height: 1; color: Theme.color.border }

    // ---- quick toggles -------------------------------------------------------
    Flow {
        width: parent.width
        spacing: 8

        Tile {
            visible: Sys.wifiDevice !== null
            icon: "wifi"
            title: "Wi-Fi"
            settingsPage: "kcm_networkmanagement"
            sub: !Sys.wifiOn ? "Off" : Sys.wifiNetwork ? Sys.wifiNetwork.name : "Not connected"
            on: Sys.wifiOn
            onClicked: Sys.toggleWifi()
        }
        Tile {
            visible: Sys.wifiDevice === null
            icon: "ethernet"
            title: "Network"
            settingsPage: "kcm_networkmanagement"
            sub: Sys.wiredDevice?.connected ? "Wired · Connected" : "Disconnected"
            on: Sys.wiredDevice?.connected ?? false
            onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings", "kcm_networkmanagement"]); }
        }
        Tile {
            visible: Sys.btAdapter !== null
            icon: "bluetooth"
            title: "Bluetooth"
            settingsPage: "kcm_bluetooth"
            sub: !Sys.btOn ? "Off" : Sys.btConnected.length ? Sys.btConnected[0].name : "On"
            on: Sys.btOn
            onClicked: Sys.toggleBluetooth()
        }
        Tile {
            icon: "moon"
            title: "Night light"
            settingsPage: "kcm_nightlight"
            sub: Sys.nightLight ? "On" : "Off"
            on: Sys.nightLight
            onClicked: Sys.toggleNightLight()
        }
        Tile {
            icon: Sys.dnd ? "bellOff" : "bell"
            id: dndTile
            title: "Do not disturb"
            sub: Sys.dndLabel()
            onRightClicked: at => {
                dndMenu.entries = [
                    { text: "For 1 hour", icon: "bellOff", minutes: 60 },
                    { text: "For 3 hours", icon: "bellOff", minutes: 180 },
                    { text: "Until tomorrow morning", icon: "moon", minutes: -1 },
                    { text: "Until I turn it off", icon: "bellOff", minutes: 0 }
                ].concat(Sys.dnd ? [{ separator: true }, { text: "Turn off now", icon: "bell", minutes: -2 }] : []);
                const p = root.mapFromItem(dndTile, at.x, at.y);
                dndMenu.x = Math.min(p.x, root.width - dndMenu.width - 8);
                dndMenu.y = p.y + 4;
                dndMenu.shown = true;
            }
            on: Sys.dnd
            onClicked: Sys.toggleDnd()
        }
        Tile {
            icon: "coffee"
            title: "Keep awake"
            sub: Sys.keepAwake ? "Screen stays on" : "Off"
            on: Sys.keepAwake
            onClicked: Sys.keepAwake = !Sys.keepAwake
        }
        Tile {
            icon: "camera"
            title: "Screenshot"
            sub: "Pick an area"
            settingsPage: "kcm_spectacle"
            onClicked: { Ui.close(); Qt.callLater(() => Quickshell.execDetached(["spectacle", "-r"])); }
        }
    }

    Divider {}

    // ---- sound ---------------------------------------------------------------
    SoundRow {
        id: outputs
        icon: Audio.muted || Audio.volume === 0 ? "volMute" : Audio.volume < 0.4 ? "volLow" : "volHigh"
        value: Audio.volume
        muted: Audio.muted
        devices: Audio.sinks
        current: Audio.sink
        // Wireless headset battery when the headset is the output.
        battery: Sys.headsetBattery >= 0 && Sys.headsetName && Audio.label(Audio.sink).indexOf(Sys.headsetName.split(" ").slice(0, 2).join(" ")) >= 0 ? Sys.headsetBattery : -1
        onMuteClicked: Audio.toggleMute()
        onMoved: v => Audio.setVolume(v)
        onPicked: n => Audio.useSink(n)
    }
    SoundRow {
        id: inputs
        icon: Audio.micMuted ? "micOff" : "mic"
        value: Audio.micVolume
        muted: Audio.micMuted
        devices: Audio.sources
        current: Audio.source
        onMuteClicked: Audio.toggleMicMute()
        onMoved: v => Audio.setMicVolume(v)
        onPicked: n => Audio.useSource(n)
    }

    // ---- per-app volume ------------------------------------------------------
    Column {
        width: parent.width
        spacing: 8
        visible: Audio.streams.length > 0

        SectionTitle { text: "APPS" }
        Repeater {
            model: Audio.streamGroups.slice(0, 5)
            Row {
                required property var modelData
                readonly property bool muted: Audio.groupMuted(modelData)
                readonly property real level: Audio.groupVolume(modelData)
                width: parent.width
                spacing: 10
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    Image {
                        anchors.fill: parent
                        sourceSize: Qt.size(40, 40)
                        source: Quickshell.iconPath(modelData.icon, "audio-volume-high")
                        opacity: parent.parent.muted ? 0.35 : 1
                        Behavior on opacity { Anim {} }
                    }
                    Icon {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: -3
                        visible: parent.parent.muted
                        name: "volMute"
                        size: 12
                        color: Theme.color.danger
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Audio.toggleGroupMute(modelData)
                    }
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 96
                    text: modelData.name + (modelData.nodes.length > 1 ? "  ×" + modelData.nodes.length : "")
                    font.pixelSize: Theme.font.sm
                    elide: Text.ElideRight
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 20 - 96 - 44 - 30
                    value: parent.level
                    dim: parent.muted
                    onMoved: v => Audio.setGroupVolume(modelData, v)
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    horizontalAlignment: Text.AlignRight
                    text: parent.muted ? "Muted" : Math.round(parent.level * 100) + "%"
                    color: Theme.color.textDim
                    font.pixelSize: Theme.font.sm
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    // ---- now playing ---------------------------------------------------------
    Rectangle {
        width: parent.width
        height: 96
        radius: Theme.radius.md
        color: Theme.color.surface2
        border.width: 1
        border.color: Theme.color.border
        visible: Media.present

        ClippingRectangle {
            id: cover
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 64
            height: 64
            radius: Theme.radius.sm
            color: Theme.color.surface3
            Image {
                anchors.fill: parent
                source: Media.art
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors.left: cover.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.top: cover.top
            anchors.topMargin: -2
            spacing: 2
            StyledText { width: parent.width; text: Media.title; font.weight: Font.Medium; elide: Text.ElideRight }
            StyledText { width: parent.width; text: Media.artist; color: Theme.color.textDim; font.pixelSize: Theme.font.sm; elide: Text.ElideRight }
            Row {
                spacing: 2
                IconButton { icon: "previous"; iconSize: 13; onClicked: Media.previous() }
                IconButton { icon: Media.playing ? "pause" : "play"; iconSize: 14; onClicked: Media.toggle() }
                IconButton { icon: "next"; iconSize: 13; onClicked: Media.next() }
            }
        }
        Slider {
            visible: Media.active?.canSeek ?? false
            anchors.bottom: parent.bottom
            anchors.left: cover.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.bottomMargin: 2
            height: 14
            value: Media.progress
            onMoved: v => { if (Media.active) { Media.active.position = v * Media.length; Media.position = v * Media.length; } }
        }
    }

    // ---- notification history -----------------------------------------------
    Column {
        width: parent.width
        spacing: 8

        Item {
            width: parent.width
            height: 22
            SectionTitle {
                anchors.verticalCenter: parent.verticalCenter
                text: "NOTIFICATIONS"
            }
            StyledText {
                id: clearAll
                visible: Notifs.history.length > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Clear all"
                rightPadding: 2
                font.pixelSize: Theme.font.sm
                color: clearMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                Behavior on color { HoverColor { entering: clearMouse.containsMouse } }
                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifs.dismissAll()
                }
            }
        }

        StyledText {
            visible: Notifs.history.length === 0
            width: parent.width
            topPadding: 4
            bottomPadding: 4
            horizontalAlignment: Text.AlignHCenter
            text: Sys.dnd ? "Do not disturb is on" : "You're all caught up"
            color: Theme.color.textFaint
            font.pixelSize: Theme.font.sm
        }

        Flickable {
            visible: Notifs.history.length > 0
            width: parent.width
            height: Math.min(contentHeight, 260)
            contentHeight: notifColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Behavior on height { Anim {} }

            Column {
                id: notifColumn
                width: parent.width
                spacing: 10
                Repeater {
                    model: Notifs.groups
                    Column {
                        id: group
                        required property var modelData
                        property bool expanded: false
                        width: notifColumn.width
                        spacing: 6

                        // App header: name, count, mute, clear.
                        Item {
                            width: parent.width
                            height: 22
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: group.modelData.app + (group.modelData.items.length > 1 ? "  ·  " + group.modelData.items.length : "")
                                font.pixelSize: Theme.font.xs
                                font.weight: Font.DemiBold
                                color: Theme.color.textDim
                            }
                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                IconButton {
                                    readonly property bool on: Notifs.isSilencedApp(group.modelData.app)
                                    size: 22
                                    icon: "volMute"
                                    iconSize: 12
                                    active: on
                                    color: Theme.color.textDim
                                    tooltip: on ? "Sounds from " + group.modelData.app + " are off (click to turn back on)" : "No sound from " + group.modelData.app
                                    onClicked: Notifs.setSilencedApp(group.modelData.app, !on)
                                }
                                IconButton {
                                    readonly property bool on: Notifs.isMuted(group.modelData.app)
                                    size: 22
                                    icon: "bellOff"
                                    iconSize: 12
                                    active: on
                                    color: Theme.color.textDim
                                    tooltip: on ? "Pop-ups from " + group.modelData.app + " are hidden (click to show again)" : "Hide pop-ups from " + group.modelData.app
                                    onClicked: Notifs.setMuted(group.modelData.app, !on)
                                }
                                IconButton {
                                    size: 22
                                    icon: "close"
                                    iconSize: 12
                                    color: Theme.color.textDim
                                    tooltip: "Clear " + group.modelData.app
                                    onClicked: Notifs.dismissGroup(group.modelData.app)
                                }
                            }
                        }
                        Repeater {
                            model: group.expanded ? group.modelData.items : group.modelData.items.slice(0, 2)
                            NotificationCard {
                                required property var modelData
                                width: group.width
                                compact: true
                                n: modelData
                            }
                        }
                        StyledText {
                            visible: group.modelData.items.length > 2
                            text: group.expanded ? "Show less" : "Show " + (group.modelData.items.length - 2) + " more"
                            font.pixelSize: Theme.font.xs
                            color: moreMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                            leftPadding: 4
                            MouseArea {
                                id: moreMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: group.expanded = !group.expanded
                            }
                        }
                    }
                }
            }
        }

        // Everything silenced or hidden; click a chip to undo.
        Flow {
            readonly property var quiet: Config.settings.silencedApps.map(a => ({ key: "silencedApps", value: a, icon: "volMute", label: a }))
                .concat(Config.settings.silencedKinds.map(k => ({ key: "silencedKinds", value: k, icon: "volMute", label: Notifs.kindLabel(k) })))
                .concat(Config.settings.mutedApps.map(a => ({ key: "mutedApps", value: a, icon: "bellOff", label: a })))
            visible: quiet.length > 0
            width: parent.width
            spacing: 6
            StyledText {
                height: 24
                verticalAlignment: Text.AlignVCenter
                text: "Quiet:"
                font.pixelSize: Theme.font.xs
                color: Theme.color.textFaint
            }
            Repeater {
                model: parent.quiet
                Rectangle {
                    required property var modelData
                    height: 24
                    width: chipRow.implicitWidth + 16
                    radius: Theme.radius.full
                    color: chipMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                    border.width: 1
                    border.color: Theme.color.border
                    Behavior on color { HoverColor { entering: chipMouse.containsMouse } }
                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 5
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: 11; strokeWidth: 1.8; color: Theme.color.textDim }
                        StyledText { anchors.verticalCenter: parent.verticalCenter; text: modelData.label; font.pixelSize: Theme.font.xs }
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "close"; size: 10; color: Theme.color.textFaint }
                    }
                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.toggleList(modelData.key, modelData.value, false)
                    }
                    Tooltip {
                        text: modelData.key === "mutedApps" ? "Pop-ups hidden — click to show again" : "Sound off — click to turn back on"
                        show: chipMouse.containsMouse
                    }
                }
            }
        }
    }

    // ---- footer --------------------------------------------------------------
    Item {
        width: parent.width
        height: 28
        Row {
            spacing: 4
            IconButton {
                icon: "sliders"
                iconSize: 16
                tooltip: "Obelisk settings (Meta+,)"
                color: Theme.color.textDim
                onClicked: Ui.show("settings")
            }
            IconButton {
                icon: "gear"
                iconSize: 16
                tooltip: "System Settings"
                color: Theme.color.textDim
                onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings"]); }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 4
            IconButton {
                icon: "lock"
                iconSize: 16
                tooltip: "Lock screen"
                color: Theme.color.textDim
                onClicked: { Ui.close(); Quickshell.execDetached(["loginctl", "lock-session"]); }
            }
            IconButton {
                icon: "power"
                iconSize: 16
                tooltip: "Shut down, restart, sleep…"
                color: Theme.color.textDim
                onClicked: Ui.show("power")
            }
        }
    }
}
