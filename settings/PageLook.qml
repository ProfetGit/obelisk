import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    id: page
    spacing: 22

    readonly property var swatches: [
        { hex: "#9aa0ad", name: "Graphite" }, { hex: "#8c9099", name: "Steel" },
        { hex: "#69abc0", name: "Tide" }, { hex: "#5cc0a4", name: "Teal" },
        { hex: "#a0bf84", name: "Moss" }, { hex: "#c9b27a", name: "Sand" },
        { hex: "#d08866", name: "Ember" }, { hex: "#c97b84", name: "Rose" },
        { hex: "#a68ad8", name: "Violet" }, { hex: "#7f8fd6", name: "Iris" }
    ]
    readonly property string current: String(Config.colors.accent).toLowerCase()
    readonly property bool fixed: !Config.settings.accentFromWallpaper
    readonly property bool customChosen: fixed && !swatches.some(s => s.hex === current)
    property bool customOpen: customChosen

    // Custom colour from two sliders: hue (rainbow) and strength. Lightness stays
    // fixed so text on the accent always reads.
    property real hue: 0.6
    property real strength: 0.4
    readonly property color customColor: Qt.hsla(hue, 0.15 + strength * 0.5, 0.64, 1)
    function hex(c) {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    Timer { id: applyCustom; interval: 280; onTriggered: { Wallpaper.setAccent(page.hex(page.customColor)); SettingsUi.saved(); } }
    function openCustom() {
        const c = Qt.color(current);
        hue = c.hslHue < 0 ? 0.6 : c.hslHue;
        strength = Math.max(0, Math.min(1, (c.hslSaturation - 0.15) / 0.5));
        customOpen = true;
    }

    Group {
        title: "Accent colour"
        note: "The accent tints buttons, sliders, highlights and the lock screen."
        SettingRow {
            title: "Take the colour from the wallpaper"
            sub: Config.settings.accentFromWallpaper
                ? "Changes by itself when you pick a new wallpaper"
                : "Off — using the colour you picked below"
            Switch {
                checked: Config.settings.accentFromWallpaper
                onToggled: c => { page.customOpen = false; Wallpaper.followWallpaper(c); SettingsUi.saved(); }
            }
        }
        SettingRow {
            title: "Apps use the colour too"
            sub: Config.settings.appsFollowAccent
                ? "Highlights in KDE apps (Dolphin, Kate, System Settings), GTK apps and the terminal follow it. Browsers and Discord keep their own."
                : "Off — apps keep their own grey highlights"
            Switch {
                checked: Config.settings.appsFollowAccent
                onToggled: c => SettingsUi.set("appsFollowAccent", c)
            }
        }
        SettingRow {
            title: "Pick a colour"
            sub: "Choosing one turns off the wallpaper colour"
            below: true
            ColumnLayout {
                width: parent.width
                spacing: 6
                Flow {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: page.swatches.concat([{ hex: "", name: "Custom" }])
                        delegate: Item {
                            id: sw
                            required property var modelData
                            readonly property bool isCustom: modelData.hex === ""
                            readonly property bool chosen: isCustom ? page.customChosen || page.customOpen : page.fixed && page.current === modelData.hex
                            width: 60
                            height: 60
                            Rectangle {
                                id: dot
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 2
                                width: 32
                                height: 32
                                radius: 16
                                color: sw.isCustom ? (page.customChosen ? page.current : "transparent") : sw.modelData.hex
                                scale: swm.pressed ? 0.9 : swm.containsMouse ? 1.08 : 1
                                Behavior on scale { HoverAnim { entering: swm.containsMouse } }
                                // Custom: a rainbow ring until a custom colour is in use.
                                Rectangle {
                                    visible: sw.isCustom && !page.customChosen
                                    anchors.fill: parent
                                    radius: width / 2
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#d07070" }
                                        GradientStop { position: 0.25; color: "#c9b27a" }
                                        GradientStop { position: 0.5; color: "#5cc0a4" }
                                        GradientStop { position: 0.75; color: "#7f8fd6" }
                                        GradientStop { position: 1.0; color: "#c97bb4" }
                                    }
                                }
                                Icon {
                                    visible: sw.isCustom && !page.customChosen
                                    anchors.centerIn: parent
                                    name: "plus"
                                    size: 16
                                    color: "#0e0e10"
                                }
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.width + 8
                                    height: width
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Theme.color.text
                                    opacity: sw.chosen ? 0.9 : 0
                                    Behavior on opacity { Anim {} }
                                }
                                Icon {
                                    anchors.centerIn: parent
                                    name: "check"
                                    size: 16
                                    color: "#0e0e10"
                                    opacity: sw.chosen && !(sw.isCustom && !page.customChosen) ? 1 : 0
                                    Behavior on opacity { Anim {} }
                                }
                            }
                            StyledText {
                                anchors.top: dot.bottom
                                anchors.topMargin: 6
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: sw.modelData.name
                                font.pixelSize: Theme.font.xs
                                color: sw.chosen || swm.containsMouse ? Theme.color.text : Theme.color.textFaint
                            }
                            MouseArea {
                                id: swm
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (sw.isCustom) { if (page.customOpen) page.customOpen = false; else page.openCustom(); return; }
                                    page.customOpen = false;
                                    Wallpaper.setAccent(sw.modelData.hex);
                                    SettingsUi.saved();
                                }
                            }
                        }
                    }
                }

                // Custom colour: rainbow and strength sliders with a live preview.
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: page.customOpen ? customBox.implicitHeight + 6 : 0
                    clip: true
                    opacity: page.customOpen ? 1 : 0
                    Behavior on Layout.preferredHeight { Anim {} }
                    Behavior on opacity { Anim {} }
                    ColumnLayout {
                        id: customBox
                        width: parent.width
                        y: 6
                        spacing: 12
                        RowLayout {
                            spacing: 14
                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 44
                                radius: 12
                                color: page.customColor
                                border.width: 1
                                border.color: Qt.alpha("#ffffff", 0.12)
                                StyledText {
                                    anchors.centerIn: parent
                                    text: "Aa"
                                    font.weight: Font.DemiBold
                                    color: "#0e0e10"
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 22
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 10
                                        radius: 5
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: Qt.hsla(0.0, 0.5, 0.64, 1) }
                                            GradientStop { position: 0.17; color: Qt.hsla(0.17, 0.5, 0.64, 1) }
                                            GradientStop { position: 0.33; color: Qt.hsla(0.33, 0.5, 0.64, 1) }
                                            GradientStop { position: 0.5; color: Qt.hsla(0.5, 0.5, 0.64, 1) }
                                            GradientStop { position: 0.67; color: Qt.hsla(0.67, 0.5, 0.64, 1) }
                                            GradientStop { position: 0.83; color: Qt.hsla(0.83, 0.5, 0.64, 1) }
                                            GradientStop { position: 1.0; color: Qt.hsla(1.0, 0.5, 0.64, 1) }
                                        }
                                    }
                                    Rectangle {
                                        width: 18
                                        height: 18
                                        radius: 9
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: page.hue * (parent.width - width)
                                        color: page.customColor
                                        border.width: 2
                                        border.color: Theme.color.text
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        preventStealing: true
                                        cursorShape: Qt.PointingHandCursor
                                        function set(x) { page.hue = Math.max(0, Math.min(0.999, x / width)); applyCustom.restart(); }
                                        onPressed: m => set(m.x)
                                        onPositionChanged: m => { if (pressed) set(m.x); }
                                    }
                                }
                                RowLayout {
                                    spacing: 10
                                    StyledText { text: "Soft"; font.pixelSize: Theme.font.xs; color: Theme.color.textFaint }
                                    Slider {
                                        Layout.fillWidth: true
                                        value: page.strength
                                        onMoved: v => { page.strength = v; applyCustom.restart(); }
                                    }
                                    StyledText { text: "Bold"; font.pixelSize: Theme.font.xs; color: Theme.color.textFaint }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Group {
        title: "Motion"
        SettingRow {
            title: "Animation speed"
            sub: "How quickly menus, pop-ups and the dock glide in and out. Watch the bar below."
            below: true
            ColumnLayout {
                width: parent.width
                spacing: 12
                Row {
                    spacing: 6
                    Repeater {
                        model: [{ v: 0.75, l: "Slower" }, { v: 1, l: "Normal" }, { v: 1.4, l: "Faster" }]
                        delegate: Chip {
                            required property var modelData
                            label: modelData.l
                            on: Math.abs(Config.settings.animSpeed - modelData.v) < 0.01
                            onClicked: { SettingsUi.set("animSpeed", modelData.v); demo.restart(); }
                        }
                    }
                }
                // A little preview: a block glides across at the chosen speed.
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Theme.radius.md
                    color: Theme.color.surface
                    border.width: 1
                    border.color: Theme.color.border
                    Rectangle {
                        id: demoBlock
                        y: 7
                        x: 7
                        width: 56
                        height: 20
                        radius: 6
                        color: Theme.color.accent
                        property bool goRight: false
                        states: State { when: demoBlock.goRight; PropertyChanges { demoBlock.x: demoBlock.parent.width - demoBlock.width - 7 } }
                        transitions: Transition { AnimInOut { property: "x"; entering: demoBlock.goRight } }
                    }
                    Timer {
                        id: demo
                        interval: 1300
                        repeat: true
                        running: true
                        triggeredOnStart: true
                        onTriggered: demoBlock.goRight = !demoBlock.goRight
                    }
                }
            }
        }
    }

    Group {
        title: "Starting up"
        SettingRow {
            title: "Welcome when you log in"
            sub: "A short greeting while your apps open, then the desktop opens up from the middle. Any key or click skips it."
            below: true
            Row {
                spacing: 10
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: Config.settings.welcome
                    onToggled: c => SettingsUi.set("welcome", c)
                }
                Chip {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Play it now"
                    icon: "play"
                    onClicked: { Ui.close(); Welcome.play(); }
                }
            }
        }
    }

    Group {
        title: "Lock screen"
        SettingRow {
            title: "Matches the desktop"
            sub: "Shows your wallpaper, the accent colour, the time and what's playing. To choose when the screen locks, open “Lock screen timing” under Other settings."
            Icon { name: "lock"; size: 18; color: Theme.color.textDim }
        }
    }

    ResetRow { pageKey: "look" }
}
