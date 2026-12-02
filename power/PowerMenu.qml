import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// Lock / sleep / log out / restart / shut down. The last three count down
// (click again to go now, Esc or click outside to cancel).
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool want: Ui.open === "power" && modelData.name === Config.mainScreen

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: want || scrim.opacity > 0.01
    WlrLayershell.namespace: "obelisk-power"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var shutdownCmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown"]
    readonly property var actions: [
        { key: "lock", label: "Lock", icon: "lock", cmd: ["loginctl", "lock-session"] },
        { key: "sleep", label: "Sleep", icon: "moon", cmd: ["systemctl", "suspend"] },
        { key: "logout", label: "Log out", icon: "logout", verb: "Logging out", cmd: shutdownCmd.concat(["org.kde.Shutdown.logout"]) },
        { key: "restart", label: "Restart", icon: "refresh", verb: "Restarting", cmd: shutdownCmd.concat(["org.kde.Shutdown.logoutAndReboot"]) },
        { key: "shutdown", label: "Shut down", icon: "power", verb: "Shutting down", cmd: shutdownCmd.concat(["org.kde.Shutdown.logoutAndShutdown"]) }
    ]
    readonly property var firmware: ({ key: "firmware", label: "Restart to BIOS", verb: "Restarting to BIOS", cmd: ["systemctl", "reboot", "--firmware-setup"] })
    property bool firmwareOk: false
    readonly property int count: actions.length + (firmwareOk ? 1 : 0)
    function actionAt(i) { return i < actions.length ? actions[i] : firmware; }

    readonly property int countdownMs: 5000
    property int sel: 4
    property var armed: null
    property real progress: 0
    readonly property int secsLeft: Math.max(1, Math.ceil((1 - progress) * countdownMs / 1000))

    NumberAnimation {
        id: countdown
        target: win
        property: "progress"
        from: 0
        to: 1
        duration: win.countdownMs
        onFinished: if (win.armed) win.run(win.armed)
    }

    function disarm() { countdown.stop(); armed = null; progress = 0; }
    function run(a) {
        disarm();
        Ui.close();
        if (dry) return;
        // Log out / restart / shut down / BIOS: the kind sequence (close apps first, then end).
        if (a.verb) Session.start(a.key);
        else Quickshell.execDetached(a.cmd);
    }

    // `qs ipc -c obelisk call power preview <n>`: open with tile n pressed, but
    // nothing actually runs (for screenshots/tests).
    property bool dry: false
    IpcHandler {
        target: "power"
        enabled: win.modelData.name === Config.mainScreen
        function preview(i: int): void { win.dry = true; Ui.show("power"); win.sel = i; win.activate(i); }
        function state(): string { return JSON.stringify({ open: win.want, sel: win.sel, armed: win.armed?.key ?? "", progress: win.progress.toFixed(2), dry: win.dry, firmware: win.firmwareOk }); }
    }
    function activate(i) {
        const a = actionAt(i);
        if (!a) return;
        if (!a.verb || (armed && armed.key === a.key)) { run(a); return; }
        armed = a;
        progress = 0;
        countdown.restart();
    }
    function move(d) {
        disarm();
        if (sel >= actions.length) { sel = actions.length - 1; return; }
        sel = (sel + d + actions.length) % actions.length;
    }

    onWantChanged: {
        disarm();
        if (!want) dry = false;
        if (want) {
            sel = 4;
            uptimeFile.reload();
            keys.forceActiveFocus();
        }
    }

    FileView { id: uptimeFile; path: "/proc/uptime"; blockLoading: true }
    readonly property string uptime: {
        const s = parseFloat(uptimeFile.text() || "0");
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return "Up " + (d ? d + " d " : "") + (d || h ? h + " h " : "") + m + " min";
    }

    Process {
        running: true
        command: ["bootctl", "reboot-to-firmware"]
        stdout: StdioCollector { onStreamFinished: win.firmwareOk = text.trim() !== "not supported" && text.trim() !== "" }
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { if (win.armed) win.disarm(); else Ui.close(); }
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) win.move(-1);
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) win.move(1);
            else if (e.key === Qt.Key_Down && win.firmwareOk) { win.disarm(); win.sel = win.actions.length; }
            else if (e.key === Qt.Key_Up && win.sel >= win.actions.length) { win.disarm(); win.sel = win.actions.length - 1; }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) win.activate(win.sel);
            else return;
            e.accepted = true;
        }
    }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: "black"
        opacity: win.want ? 0.62 : 0
        Behavior on opacity { AnimInOut { entering: win.want } }
        MouseArea {
            anchors.fill: parent
            onClicked: { if (win.armed) win.disarm(); else Ui.close(); }
        }
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -40
        spacing: 22

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14

            Repeater {
                model: win.actions

                Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool selected: win.sel === index
                    readonly property bool isArmed: win.armed !== null && win.armed.key === modelData.key
                    width: 112
                    height: 112

                    opacity: win.want ? 1 : 0
                    transform: Translate {
                        y: win.want ? 0 : 14
                        Behavior on y {
                            SequentialAnimation {
                                PauseAnimation { duration: win.want ? tile.index * 28 : 0 }
                                AnimInOut { entering: win.want }
                            }
                        }
                    }
                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation { duration: win.want ? tile.index * 28 : 0 }
                            AnimInOut { entering: win.want }
                        }
                    }

                    Rectangle {
                        id: plate
                        anchors.fill: parent
                        radius: Theme.radius.lg + 4
                        color: tile.isArmed ? Theme.color.accentSoft : tile.selected ? Theme.color.surface3 : Theme.color.surface
                        border.width: 1
                        border.color: tile.isArmed ? Theme.color.accent : tile.selected ? Theme.color.hover : Theme.color.border
                        scale: mouse.pressed ? 0.96 : 1
                        Behavior on color { HoverColor { entering: tile.selected || tile.isArmed } }
                        Behavior on border.color { HoverColor { entering: tile.selected || tile.isArmed } }
                        Behavior on scale { Anim { duration: Theme.anim.fast } }

                        Item {
                            id: badge
                            width: 56
                            height: 56
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 16

                            Icon {
                                anchors.centerIn: parent
                                name: tile.modelData.icon
                                size: 28
                                color: tile.selected ? Theme.color.text : Theme.color.textDim
                                opacity: tile.isArmed ? 0 : 1
                                scale: tile.isArmed ? 0.7 : 1
                                Behavior on opacity { Anim { duration: Theme.anim.fast } }
                                Behavior on scale { Anim {} }
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: win.secsLeft
                                font.pixelSize: Theme.font.xl
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                                color: Theme.color.accent
                                opacity: tile.isArmed ? 1 : 0
                                scale: tile.isArmed ? 1 : 1.3
                                Behavior on opacity { Anim { duration: Theme.anim.fast } }
                                Behavior on scale { Anim {} }
                            }

                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                opacity: tile.isArmed ? 1 : 0
                                Behavior on opacity { Anim { duration: Theme.anim.fast } }

                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Qt.alpha(Theme.color.accent, 0.18)
                                    strokeWidth: 2.5
                                    PathAngleArc { centerX: 28; centerY: 28; radiusX: 26; radiusY: 26; startAngle: 0; sweepAngle: 360 }
                                }
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Theme.color.accent
                                    strokeWidth: 2.5
                                    capStyle: ShapePath.RoundCap
                                    PathAngleArc {
                                        centerX: 28; centerY: 28; radiusX: 26; radiusY: 26
                                        startAngle: -90
                                        sweepAngle: tile.isArmed ? 360 * (1 - win.progress) : 360
                                    }
                                }
                            }
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 82
                            text: tile.modelData.label
                            font.pixelSize: Theme.font.md
                            color: tile.isArmed ? Theme.color.accent : tile.selected ? Theme.color.text : Theme.color.textDim
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: win.sel = tile.index
                        onClicked: win.activate(tile.index)
                    }
                }
            }
        }

        FadeText {
            anchors.horizontalCenter: parent.horizontalCenter
            value: win.armed
                ? win.armed.verb + " in " + win.secsLeft + " s  ·  click again to go now  ·  Esc to cancel"
                : win.uptime
            font.pixelSize: Theme.font.sm
            color: win.armed ? Theme.color.text : Theme.color.textFaint
            opacity: win.want ? 1 : 0
            Behavior on opacity { AnimInOut { entering: win.want } }
        }

        // Small link for the overclocking tune-ups: next boot goes straight to the BIOS.
        Rectangle {
            id: fw
            readonly property bool selected: win.sel === win.actions.length
            readonly property bool isArmed: win.armed !== null && win.armed.key === "firmware"
            visible: win.firmwareOk
            anchors.horizontalCenter: parent.horizontalCenter
            width: fwRow.implicitWidth + 24
            height: 30
            radius: Theme.radius.full
            color: isArmed ? Theme.color.accentSoft : selected ? Theme.color.surface3 : "transparent"
            border.width: 1
            border.color: isArmed ? Theme.color.accent : selected ? Theme.color.hover : "transparent"
            opacity: win.want ? 1 : 0
            Behavior on opacity { AnimInOut { entering: win.want } }
            Behavior on color { HoverColor { entering: fw.selected || fw.isArmed } }
            Behavior on border.color { HoverColor { entering: fw.selected || fw.isArmed } }

            Row {
                id: fwRow
                anchors.centerIn: parent
                spacing: 7
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "cpu"
                    size: 14
                    color: fw.isArmed ? Theme.color.accent : fw.selected ? Theme.color.textDim : Theme.color.textFaint
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.firmware.label
                    font.pixelSize: Theme.font.sm
                    color: fw.isArmed ? Theme.color.accent : fw.selected ? Theme.color.textDim : Theme.color.textFaint
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: win.sel = win.actions.length
                onClicked: win.activate(win.actions.length)
            }
        }
    }
}
