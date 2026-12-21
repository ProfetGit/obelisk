import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.theme
import qs.services
import qs.components

// The top bar editor: a map of the bar (drag pieces around), a shelf of pieces to
// add, and the switches for whichever piece is picked. Changes show on the bar at once.
ColumnLayout {
    id: page
    spacing: 22

    readonly property string sel: BarLayout.has(BarLayout.selected) ? BarLayout.selected : (BarLayout.placed[0]?.id ?? "")
    readonly property var info: BarLayout.type(sel)

    SystemClock { id: now; precision: SystemClock.Seconds }

    // Switches offered for each piece.
    readonly property var options: ({
        apps: [
            { key: "barAppsButton", title: "Apps button", sub: "Opens the list of all your apps" },
            { key: "barAiButton", title: "Assistant button", sub: "Opens the AI panel, same as Meta+Z" },
            { key: "barAppsName", title: "Name of the current window", sub: "Click it on the bar to minimise, maximise or close" }
        ],
        stats: [
            { key: "barStatCpu", title: "Processor", sub: "How busy it is" },
            { key: "barStatGpu", title: "Graphics card", sub: "How busy it is" },
            { key: "barStatRam", title: "Memory", sub: "How full it is" },
            { key: "barStatTemps", title: "Temperatures", sub: "Next to processor and graphics card" }
        ],
        clock: [
            { key: "barTime", title: "Time", sub: "Click it on the bar for a calendar" },
            { key: "clockDate", title: "Show the date next to the time", sub: Qt.formatDateTime(now.date, "ddd d MMM") },
            { key: "clock24h", title: "24-hour clock", sub: "18:30 instead of 6:30 PM" },
            { key: "clockSeconds", title: "Show seconds", sub: "" },
            { key: "barVolume", title: "Volume icon", sub: "Scroll on it to change the volume" },
            { key: "barAlerts", title: "Warning icons", sub: "Appear only when needed: microphone in use, no network, updates" },
            { key: "barControls", title: "Control center button", sub: "Also opens with Meta+A" }
        ]
    })

    function followSearch() {
        const f = SettingsUi.flash;
        if (!f) return;
        for (const id in options) if (options[id].some(o => o.title === f) && BarLayout.has(id)) BarLayout.selected = id;
    }
    Component.onCompleted: followSearch()
    Connections { target: SettingsUi; function onFlashChanged() { page.followSearch(); } }

    // ---- map of the bar -------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            wrapMode: Text.WordWrap
            text: "Click a piece to change it. Drag it to move it. Your bar updates right away."
            font.pixelSize: Theme.font.sm
            color: Theme.color.textDim
        }
        Item {
            id: map
            Layout.fillWidth: true
            readonly property real gap: 8
            readonly property real colW: (width - gap * 2) / 3
            readonly property int rows: Math.max(3, Math.max(BarLayout.layout.left.length, BarLayout.layout.center.length, BarLayout.layout.right.length) + 1)
            property int hoverZone: -1
            implicitHeight: 34 + rows * 44

            Repeater {
                model: BarLayout.zones
                Rectangle {
                    required property string modelData
                    required property int index
                    x: index * (map.colW + map.gap)
                    width: map.colW
                    height: map.height
                    radius: Theme.radius.md
                    color: map.hoverZone === index ? Theme.color.accentSoft : Theme.color.base
                    border.width: 1
                    border.color: map.hoverZone === index ? Qt.alpha(Theme.color.accent, 0.5) : Theme.color.border
                    Behavior on color { CAnim {} }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 9
                        text: BarLayout.zoneNames[parent.modelData]
                        font.pixelSize: Theme.font.xs
                        font.weight: Font.DemiBold
                        color: Theme.color.textFaint
                    }
                }
            }

            Repeater {
                model: BarLayout.placed
                Rectangle {
                    id: piece
                    required property var modelData
                    readonly property var t: BarLayout.type(modelData.id)
                    readonly property int zi: BarLayout.zones.indexOf(modelData.zone)
                    readonly property real homeX: zi * (map.colW + map.gap) + 6
                    readonly property real homeY: 32 + modelData.index * 44
                    readonly property bool picked: page.sel === modelData.id
                    x: homeX
                    y: homeY
                    z: grab.drag.active ? 10 : 1
                    width: map.colW - 12
                    height: 38
                    radius: Theme.radius.md - 2
                    color: picked ? Theme.color.surface3 : grab.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                    border.width: picked ? 2 : 1
                    border.color: picked ? Theme.color.accent : Theme.color.border
                    scale: grab.drag.active ? 1.04 : 1
                    Behavior on scale { Anim { duration: Theme.anim.fast } }
                    Icon {
                        x: 11
                        anchors.verticalCenter: parent.verticalCenter
                        name: piece.t.icon
                        size: 15
                        color: piece.picked ? Theme.color.accent : Theme.color.textDim
                    }
                    StyledText {
                        x: 34
                        width: parent.width - 40
                        anchors.verticalCenter: parent.verticalCenter
                        text: piece.t.name
                        elide: Text.ElideRight
                        font.pixelSize: Theme.font.sm
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        id: grab
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag.target: piece
                        drag.threshold: 6
                        onPositionChanged: if (drag.active) map.hoverZone = Math.max(0, Math.min(2, Math.floor((piece.x + piece.width / 2) / (map.colW + map.gap))))
                        onReleased: {
                            const id = piece.modelData.id;
                            BarLayout.selected = id;
                            if (map.hoverZone < 0) return;
                            const zone = BarLayout.zones[map.hoverZone];
                            const index = Math.max(0, Math.round((piece.y - 32) / 44));
                            map.hoverZone = -1;
                            piece.x = Qt.binding(() => piece.homeX);
                            piece.y = Qt.binding(() => piece.homeY);
                            BarLayout.place(id, zone, index);
                        }
                    }
                }
            }
        }
    }

    // ---- pieces you can add ---------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        StyledText { Layout.leftMargin: 4; text: "Add to the bar"; font.pixelSize: Theme.font.sm; font.weight: Font.Medium; color: Theme.color.textDim }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: BarLayout.missing
                Chip {
                    required property var modelData
                    label: modelData.name
                    icon: "plus"
                    onClicked: BarLayout.add(modelData.id)
                }
            }
            StyledText {
                visible: BarLayout.missing.length === 0
                leftPadding: 4
                text: "Everything is on the bar already. Remove a piece below and it shows up here."
                font.pixelSize: Theme.font.sm
                color: Theme.color.textFaint
            }
        }
    }

    // ---- the picked piece -----------------------------------------------
    Group {
        visible: page.info !== null
        title: page.info ? page.info.name : ""
        note: page.sel === "music" ? "Shows while something plays, or as a “Play music” button if Cadence is installed. Scroll on it for volume, middle-click to pause." : ""

        SettingRow {
            title: "Where it sits"
            sub: page.info?.desc ?? ""
            below: true
            first: true
            Row {
                spacing: 6
                Chip { label: "Move left"; icon: "chevronLeft"; onClicked: BarLayout.step(page.sel, -1) }
                Chip { label: "Move right"; icon: "chevronRight"; onClicked: BarLayout.step(page.sel, 1) }
                Chip { label: "Remove from bar"; icon: "close"; onClicked: BarLayout.remove(page.sel) }
            }
        }

        Repeater {
            model: page.options[page.sel] ?? []
            SettingRow {
                id: opt
                required property var modelData
                title: modelData.title
                sub: modelData.sub
                Switch {
                    checked: Config.settings[opt.modelData.key]
                    onToggled: c => SettingsUi.set(opt.modelData.key, c)
                }
            }
        }

        // Background apps: one switch per icon that is running now.
        Repeater {
            model: page.sel === "tray" ? SystemTray.items : []
            SettingRow {
                id: trayRow
                required property SystemTrayItem modelData
                title: modelData.title || modelData.tooltipTitle || modelData.id
                sub: BarLayout.trayHidden(modelData) ? "Hidden" : "Shown on the bar"
                Switch {
                    checked: !BarLayout.trayHidden(trayRow.modelData)
                    onToggled: c => BarLayout.setTrayHidden(trayRow.modelData, !c)
                }
            }
        }

        SettingRow {
            visible: page.sel === "tray" && SystemTray.items.values.length === 0
            title: "No background apps right now"
            sub: "Their icons get a switch here while they run"
        }

        // My buttons: what's there, then what can be added.
        Repeater {
            model: page.sel === "shortcuts" ? Config.settings.barShortcuts : []
            SettingRow {
                id: btnRow
                required property string modelData
                readonly property bool isApp: modelData.startsWith("app:")
                title: isApp ? (DesktopEntries.byId(modelData.slice(4))?.name ?? modelData.slice(4)) : (BarLayout.action(modelData.slice(7))?.name ?? modelData)
                sub: isApp ? "App" : "Quick action"
                Row {
                    spacing: 4
                    IconButton { size: 28; icon: "chevronLeft"; tooltip: "Move left"; color: Theme.color.textDim; onClicked: BarLayout.moveButton(btnRow.modelData, -1) }
                    IconButton { size: 28; icon: "chevronRight"; tooltip: "Move right"; color: Theme.color.textDim; onClicked: BarLayout.moveButton(btnRow.modelData, 1) }
                    IconButton { size: 28; icon: "close"; tooltip: "Remove"; color: Theme.color.textDim; onClicked: BarLayout.removeButton(btnRow.modelData) }
                }
            }
        }
        SettingRow {
            visible: page.sel === "shortcuts"
            title: "Add a quick action"
            below: true
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: BarLayout.actions.filter(a => Config.settings.barShortcuts.indexOf("action:" + a.id) < 0)
                    Chip {
                        required property var modelData
                        label: modelData.name
                        icon: modelData.icon
                        onClicked: BarLayout.addButton("action:" + modelData.id)
                    }
                }
            }
        }
        SettingRow {
            id: appRow
            visible: page.sel === "shortcuts"
            title: "Add an app"
            sub: "Type its name, then click it"
            below: true
            readonly property var found: {
                const q = appSearch.text.trim().toLowerCase();
                if (!q) return [];
                return Search.allApps.filter(a => a.name.toLowerCase().indexOf(q) >= 0 && Config.settings.barShortcuts.indexOf("app:" + a.id) < 0).slice(0, 8);
            }
            Column {
                width: parent.width
                spacing: 8
                Rectangle {
                    width: parent.width
                    height: 34
                    radius: Theme.radius.sm
                    color: Theme.color.base
                    border.width: 1
                    border.color: appSearch.activeFocus ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
                    TextInput {
                        id: appSearch
                        x: 10
                        width: parent.width - 20
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.color.text
                        font.family: Theme.font.family
                        font.pixelSize: Theme.font.md
                        clip: true
                        Keys.onEscapePressed: { if (text) text = ""; else Ui.close(); }
                        StyledText { visible: !appSearch.text; anchors.verticalCenter: parent.verticalCenter; text: "App name, for example “browser”"; font.pixelSize: Theme.font.sm; color: Theme.color.textFaint }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: m => { appSearch.forceActiveFocus(); m.accepted = false; } }
                }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: appRow.found
                        Chip {
                            required property var modelData
                            label: modelData.name
                            icon: "plus"
                            onClicked: { BarLayout.addButton("app:" + modelData.id); appSearch.text = ""; }
                        }
                    }
                    StyledText { visible: appSearch.text.trim() !== "" && appRow.found.length === 0; text: "No app by that name"; font.pixelSize: Theme.font.sm; color: Theme.color.textFaint }
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        wrapMode: Text.WordWrap
        text: "Tip: right-click an empty spot on any piece of the bar to come straight here."
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
    }

    ResetRow { pageKey: "topbar" }
}
