import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

Popout {
    id: root
    name: "control"
    cardWidth: 400

    onWantChanged: { if (want) { Sys.refresh(); outputs.open = false; inputs.open = false; quietOpen = false; } dndMenu.shown = false; }
    property bool quietOpen: false
    readonly property real screenH: Quickshell.screens.find(s => s.name === Config.mainScreen)?.height ?? 1080
    readonly property var quiet: Config.settings.silencedApps.map(a => ({ key: "silencedApps", value: a, icon: "volMute", label: a }))
        .concat(Config.settings.silencedKinds.map(k => ({ key: "silencedKinds", value: k, icon: "volMute", label: Notifs.kindLabel(k) })))
        .concat(Config.settings.mutedApps.map(a => ({ key: "mutedApps", value: a, icon: "bellOff", label: a })))

    function dndRightClick(item, at) {
        dndMenu.entries = [
            { text: "For 1 hour", icon: "bellOff", minutes: 60 },
            { text: "For 3 hours", icon: "bellOff", minutes: 180 },
            { text: "Until tomorrow morning", icon: "moon", minutes: -1 },
            { text: "Until I turn it off", icon: "bellOff", minutes: 0 }
        ].concat(Sys.dnd ? [{ separator: true }, { text: "Turn off now", icon: "bell", minutes: -2 }] : []);
        const p = root.mapFromItem(item, at.x, at.y);
        dndMenu.x = Math.min(p.x, root.width - dndMenu.width - 8);
        dndMenu.y = p.y + 4;
        dndMenu.shown = true;
    }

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
        property bool compact: false
        property string settingsPage: ""
        property string hint: ""
        signal clicked()
        signal rightClicked(point at)

        height: compact ? 66 : 60
        radius: compact ? Theme.radius.lg : height / 2
        color: on ? (tileMouse.containsMouse ? Qt.alpha(Theme.color.accent, 0.24) : Theme.color.accentSoft)
                  : tileMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
        border.width: 1
        border.color: on ? Qt.alpha(Theme.color.accent, 0.38) : Theme.color.border
        Behavior on color { HoverColor { entering: tile.on || tileMouse.containsMouse } }
        Behavior on border.color { HoverColor { entering: tile.on } }
        scale: tileMouse.pressed ? 0.96 : 1
        Behavior on scale { Anim { duration: Theme.anim.fast } }

        Rectangle {
            id: bubble
            x: tile.compact ? (tile.width - width) / 2 : 10
            y: tile.compact ? 8 : (tile.height - height) / 2
            width: tile.compact ? 30 : 40
            height: width
            radius: width / 2
            color: tile.on ? Theme.color.accent : Theme.color.surface3
            Behavior on color { CAnim {} }
            Icon {
                anchors.centerIn: parent
                name: tile.icon
                size: tile.compact ? 16 : 18
                strokeWidth: 1.8
                color: tile.on ? Theme.color.accentText : Theme.color.textDim
            }
        }
        StyledText {
            visible: tile.compact
            x: 4
            width: parent.width - 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7
            horizontalAlignment: Text.AlignHCenter
            text: tile.title
            font.pixelSize: Theme.font.xs
            font.weight: Font.Medium
            color: tile.on ? Theme.color.text : Theme.color.textDim
            elide: Text.ElideRight
        }
        Column {
            visible: !tile.compact
            anchors.left: bubble.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            StyledText { width: parent.width; text: tile.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
            StyledText { width: parent.width; text: tile.sub; visible: text !== ""; font.pixelSize: Theme.font.xs; color: Theme.color.textDim; elide: Text.ElideRight }
        }
        Tooltip { text: tile.compact ? tile.sub : tile.hint; show: tileMouse.containsMouse; pressed: tileMouse.pressed }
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

    component Card: Rectangle {
        width: parent.width
        radius: Theme.radius.lg
        color: Theme.color.surface2
        border.width: 1
        border.color: Theme.color.border
    }

    // Device name (click to switch), level, and the fat slider.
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

        Item {
            width: parent.width
            height: 20
            Item {
                id: device
                width: Math.min(name.implicitWidth + 28, parent.width - 52)
                height: parent.height
                StyledText {
                    id: name
                    x: 4
                    width: parent.width - 22
                    anchors.verticalCenter: parent.verticalCenter
                    text: Audio.label(row.current) + (row.battery >= 0 ? "  ·  battery " + row.battery + "%" : "")
                    font.pixelSize: Theme.font.sm
                    font.weight: Font.Medium
                    color: deviceMouse.containsMouse || row.open ? Theme.color.text : Theme.color.textDim
                    elide: Text.ElideRight
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    name: "chevronDown"
                    size: 14
                    color: deviceMouse.containsMouse || row.open ? Theme.color.text : Theme.color.textFaint
                    rotation: row.open ? 180 : 0
                    Behavior on rotation { Anim {} }
                }
                MouseArea {
                    id: deviceMouse
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.open = !row.open
                }
            }
            StyledText {
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: row.muted ? "Muted" : Math.round(row.value * 100) + "%"
                color: Theme.color.textDim
                font.pixelSize: Theme.font.sm
                font.features: { "tnum": 1 }
            }
        }

        FatSlider {
            width: parent.width
            icon: row.icon
            value: row.value
            dim: row.muted
            onMoved: v => row.moved(v)
            onIconClicked: row.muteClicked()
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

    // ---- quick toggles -------------------------------------------------------
    Column {
        width: parent.width
        spacing: 8

        Row {
            id: wideRow
            width: parent.width
            spacing: 8
            readonly property real cell: (width - spacing) / 2

            Tile {
                width: wideRow.cell
                icon: "ethernet"
                title: "Network"
                settingsPage: "kcm_networkmanagement"
                sub: Sys.wiredDevice?.connected ? "Connected" : "Disconnected"
                on: Sys.wiredDevice?.connected ?? false
                onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings", "kcm_networkmanagement"]); }
            }
            Tile {
                id: dndWide
                width: wideRow.cell
                icon: Sys.dnd ? "bellOff" : "bell"
                title: "Do not disturb"
                sub: Sys.dndLabel()
                on: Sys.dnd
                hint: "Right-click to pick for how long"
                onClicked: Sys.toggleDnd()
                onRightClicked: at => root.dndRightClick(dndWide, at)
            }
        }

        Row {
            id: smallRow
            width: parent.width
            spacing: 8
            readonly property real cell: (width - spacing * 2) / 3

            Tile {
                compact: true
                width: smallRow.cell
                icon: "moon"
                title: "Night light"
                settingsPage: "kcm_nightlight"
                sub: Sys.nightLight ? "Night light is on" : "Night light is off"
                on: Sys.nightLight
                onClicked: Sys.toggleNightLight()
            }
            Tile {
                compact: true
                width: smallRow.cell
                icon: "coffee"
                title: "Keep awake"
                sub: Sys.keepAwake ? "Screen stays on" : "Screen can turn off"
                on: Sys.keepAwake
                onClicked: Sys.keepAwake = !Sys.keepAwake
            }
            Tile {
                compact: true
                width: smallRow.cell
                icon: "camera"
                title: "Screenshot"
                settingsPage: "kcm_spectacle"
                sub: "Pick an area"
                onClicked: { Ui.close(); Qt.callLater(() => Quickshell.execDetached(["spectacle", "-r"])); }
            }
        }
    }

    // ---- sound ---------------------------------------------------------------
    Card {
        height: soundColumn.implicitHeight + 24
        Column {
            id: soundColumn
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 12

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

            Column {
                width: parent.width
                spacing: 10
                visible: Audio.streams.length > 0

                Rectangle { width: parent.width; height: 1; color: Theme.color.border }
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
        }
    }

    // ---- now playing ---------------------------------------------------------
    ClippingRectangle {
        width: parent.width
        height: Media.canSeek ? 108 : 88
        radius: Theme.radius.lg
        color: Theme.color.surface2
        visible: Media.present

        // The cover, blurred and dimmed, tints the whole card.
        Image {
            id: backdrop
            anchors.fill: parent
            source: Media.art
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            visible: backdrop.status === Image.Ready
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.15
            autoPaddingEnabled: false
            opacity: 0.42
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0.07, 0.07, 0.08, 0.2) }
                GradientStop { position: 1; color: Qt.rgba(0.07, 0.07, 0.08, 0.55) }
            }
        }
        Rectangle { anchors.fill: parent; radius: Theme.radius.lg; color: "transparent"; border.width: 1; border.color: Theme.color.islandEdge }

        ClippingRectangle {
            id: cover
            x: 12
            y: 12
            width: 64
            height: 64
            radius: Theme.radius.md
            color: Theme.color.surface3
            Icon { anchors.centerIn: parent; name: "music"; size: 22; color: Theme.color.textFaint; visible: art.status !== Image.Ready }
            Image {
                id: art
                anchors.fill: parent
                source: Media.art
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Ui.close(); Media.raise(); } }
        }
        Column {
            anchors.left: cover.right
            anchors.leftMargin: 12
            anchors.right: transport.left
            anchors.rightMargin: 8
            anchors.verticalCenter: cover.verticalCenter
            spacing: 2
            StyledText { width: parent.width; text: Media.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
            StyledText { width: parent.width; text: Media.artist; color: Qt.alpha(Theme.color.text, 0.68); font.pixelSize: Theme.font.sm; elide: Text.ElideRight }
        }
        Row {
            id: transport
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: cover.verticalCenter
            spacing: 4
            IconButton { anchors.verticalCenter: parent.verticalCenter; size: 28; icon: "previous"; iconSize: 13; onClicked: Media.previous() }
            Rectangle {
                width: 38
                height: 38
                radius: 19
                color: Theme.color.text
                scale: playMouse.pressed ? 0.9 : playMouse.containsMouse ? 1.06 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }
                Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; size: 16; color: Theme.color.base }
                MouseArea { id: playMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
            }
            IconButton { anchors.verticalCenter: parent.verticalCenter; size: 28; icon: "next"; iconSize: 13; onClicked: Media.next() }
        }
        Item {
            visible: Media.canSeek
            x: 12
            width: parent.width - 24
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            height: 18
            function clock(s) { const t = Math.max(0, Math.floor(s)); return Math.floor(t / 60) + ":" + String(t % 60).padStart(2, "0"); }
            StyledText { id: elapsed; width: 32; anchors.verticalCenter: parent.verticalCenter; text: parent.clock(Media.position); font.pixelSize: 10; font.features: { "tnum": 1 }; color: Qt.alpha(Theme.color.text, 0.6) }
            StyledText { id: total; width: 32; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: parent.clock(Media.length); font.pixelSize: 10; font.features: { "tnum": 1 }; color: Qt.alpha(Theme.color.text, 0.6) }
            Slider {
                anchors.left: elapsed.right
                anchors.right: total.left
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                value: Media.progress
                onMoved: v => { if (Media.active) { Media.active.position = v * Media.length; Media.position = v * Media.length; } }
            }
        }
    }

    // ---- notification history -----------------------------------------------
    Column {
        id: notifSection
        width: parent.width
        spacing: 8

        Item {
            width: parent.width
            height: 24
            StyledText {
                id: notifTitle
                x: 4
                anchors.verticalCenter: parent.verticalCenter
                text: "Notifications"
                font.weight: Font.DemiBold
            }
            Rectangle {
                visible: Notifs.history.length > 0
                anchors.left: notifTitle.right
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(18, countText.implicitWidth + 10)
                height: 18
                radius: 9
                color: Theme.color.accentSoft
                StyledText { id: countText; anchors.centerIn: parent; text: Notifs.history.length; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.color.accent }
            }
            Rectangle {
                visible: Notifs.history.length > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: clearText.implicitWidth + 20
                height: 24
                radius: 12
                color: clearMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                border.width: 1
                border.color: Theme.color.border
                Behavior on color { HoverColor { entering: clearMouse.containsMouse } }
                StyledText { id: clearText; anchors.centerIn: parent; text: "Clear all"; font.pixelSize: Theme.font.xs; color: clearMouse.containsMouse ? Theme.color.text : Theme.color.textDim }
                MouseArea { id: clearMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.dismissAll() }
            }
        }

        Card {
            visible: Notifs.history.length === 0
            height: 84
            Column {
                anchors.centerIn: parent
                spacing: 8
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: Sys.dnd ? "bellOff" : "check"; size: 20; color: Theme.color.textDim }
                StyledText { text: Sys.dnd ? "Do not disturb is on" : "You're all caught up"; color: Theme.color.textDim; font.pixelSize: Theme.font.sm }
            }
        }

        Item {
            visible: Notifs.history.length > 0
            width: parent.width
            // Takes whatever height the screen has left below the controls.
            height: Math.min(notifList.contentHeight, Math.max(220, root.screenH - 240 - notifSection.y - bottomArea.height))
            Behavior on height { Anim {} }

            Flickable {
                id: notifList
                anchors.fill: parent
                contentHeight: notifColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                SmoothWheel { view: notifList }
                Column {
                    id: notifColumn
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: Notifs.groups
                        NotifGroup { width: notifColumn.width }
                    }
                }
            }
            // Soft edge while there is more below, and a thin position mark.
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 28
                opacity: notifList.contentHeight - notifList.height - notifList.contentY > 4 ? 1 : 0
                Behavior on opacity { Anim {} }
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Theme.color.surface, 0) }
                    GradientStop { position: 1; color: Theme.color.surface }
                }
            }
            Rectangle {
                visible: notifList.contentHeight > notifList.height + 1
                x: parent.width + 6
                width: 3
                radius: 1.5
                height: Math.max(24, notifList.height * notifList.visibleArea.heightRatio)
                y: Math.max(0, Math.min(notifList.height - height, notifList.visibleArea.yPosition * notifList.height))
                color: Theme.color.textFaint
            }
        }
    }

    // ---- footer, with everything silenced or hidden folded into one pill -------
    Column {
        id: bottomArea
        width: parent.width
        spacing: 10

        Item {
            width: parent.width
            height: root.quietOpen && root.quiet.length > 0 ? chips.implicitHeight : 0
            visible: height > 0
            clip: true
            Behavior on height { Anim {} }
            Flow {
                id: chips
                width: parent.width
                spacing: 6
                Repeater {
                    model: root.quiet
                    Rectangle {
                        required property var modelData
                        height: 26
                        width: chipRow.implicitWidth + 18
                        radius: Theme.radius.full
                        color: chipMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                        border.width: 1
                        border.color: Theme.color.border
                        Behavior on color { HoverColor { entering: chipMouse.containsMouse } }
                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: 12; strokeWidth: 1.8; color: Theme.color.textDim }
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
                            text: modelData.key === "mutedApps" ? "Pop-ups are hidden. Click to show them again" : "Sound is off. Click to turn it back on"
                            show: chipMouse.containsMouse
                        }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.color.border }

        Item {
            width: parent.width
            height: 30
            Row {
                spacing: 4
                IconButton { size: 30; icon: "gear"; iconSize: 16; tooltip: "Obelisk settings (Meta+,)"; color: Theme.color.textDim; onClicked: Ui.show("settings") }
                IconButton { size: 30; icon: "monitor"; iconSize: 16; tooltip: "System Settings"; color: Theme.color.textDim; onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings"]); } }
            }
            Rectangle {
                visible: root.quiet.length > 0
                anchors.centerIn: parent
                width: quietRow.implicitWidth + 22
                height: 28
                radius: 14
                color: root.quietOpen ? Theme.color.accentSoft : quietMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                border.width: 1
                border.color: Theme.color.border
                Behavior on color { HoverColor { entering: quietMouse.containsMouse } }
                Row {
                    id: quietRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "volMute"; size: 13; strokeWidth: 1.8; color: Theme.color.textDim }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.quiet.length + " quieted"; font.pixelSize: Theme.font.xs; color: Theme.color.textDim }
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevronDown"; size: 12; color: Theme.color.textFaint; rotation: root.quietOpen ? 0 : 180; Behavior on rotation { Anim {} } }
                }
                MouseArea { id: quietMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.quietOpen = !root.quietOpen }
            }
            Row {
                anchors.right: parent.right
                spacing: 4
                IconButton { size: 30; icon: "lock"; iconSize: 16; tooltip: "Lock screen"; color: Theme.color.textDim; onClicked: { Ui.close(); Quickshell.execDetached(["loginctl", "lock-session"]); } }
                IconButton { size: 30; icon: "power"; iconSize: 16; tooltip: "Shut down, restart, sleep…"; color: Theme.color.textDim; onClicked: Ui.show("power") }
            }
        }
    }
}
