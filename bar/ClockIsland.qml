import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components
import qs.updater

// Status icons (only when something is worth noticing), volume, clock, control center.
Island {
    id: root
    property bool withControls: true
    kind: "clock"
    padding: 4
    spacing: 2
    readonly property bool showTime: Config.settings.barTime || Config.settings.clockDate
    readonly property bool alerts: withControls && Config.settings.barAlerts
    shown: showTime || (withControls && (Config.settings.barVolume || Config.settings.barControls
           || (alerts && (Audio.recorders.length > 0 || Sys.dnd || Sys.keepAwake || !(Sys.wiredDevice?.connected ?? true)))))

    SystemClock { id: clock; enabled: !GameMode.sleeping; precision: Config.settings.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes }

    component Status: IconButton {
        id: status
        property bool alert: false
        anchors.verticalCenter: parent.verticalCenter
        iconSize: 15
        size: 26
        opacity: visible ? 1 : 0
        onClicked: Ui.toggleAt("control", root)
        // Alerts sit on a faint red plate so they read as intentional.
        Rectangle {
            z: -1
            anchors.fill: parent
            radius: Theme.radius.sm
            color: Qt.alpha(Theme.color.danger, 0.14)
            visible: status.alert
        }
    }

    UpdatesStatus { island: root; visible: root.alerts && wanted }
    Status {
        visible: root.alerts && Audio.recorders.length > 0
        icon: "mic"
        alert: true
        color: Theme.color.danger
        tooltip: "Microphone in use: " + Audio.recorders.map(n => Audio.streamLabel(n)).join(", ")
    }
    Status {
        visible: root.alerts && Sys.headsetBattery >= 0 && Sys.headsetBattery <= 20
        icon: "headset"
        alert: true
        color: Theme.color.danger
        tooltip: (Sys.headsetName || "Headset") + " battery low: " + Sys.headsetBattery + "%"
    }
    Status {
        visible: root.alerts && Sys.dnd
        icon: "bellOff"
        color: Theme.color.textDim
        tooltip: Sys.dndUntil ? "Do not disturb until " + Sys.clockTime(new Date(Sys.dndUntil)) : "Do not disturb is on"
    }
    Status {
        visible: root.alerts && Sys.keepAwake
        icon: "coffee"
        color: Theme.color.textDim
        tooltip: "Keep awake is on: the screen won't turn off"
    }
    Status {
        visible: root.alerts && !(Sys.wiredDevice?.connected ?? true)
        icon: "ethernet"
        alert: true
        color: Theme.color.danger
        tooltip: "No network connection"
    }

    // Volume: scroll to change, middle-click to mute, click for sound settings.
    IconButton {
        visible: root.withControls && Config.settings.barVolume
        anchors.verticalCenter: parent.verticalCenter
        iconSize: 16
        icon: Audio.muted || Audio.volume === 0 ? "volMute" : Audio.volume < 0.4 ? "volLow" : "volHigh"
        color: Audio.muted ? Theme.color.textFaint : Theme.color.textDim
        buttons: Qt.LeftButton | Qt.MiddleButton
        tooltip: Audio.muted ? "Sound muted" : "Volume " + Math.round(Audio.volume * 100) + "%  ·  " + Audio.label(Audio.sink)
        onClicked: m => { if (m.button === Qt.MiddleButton) Audio.toggleMute(); else Ui.toggleAt("control", root); }
        onWheeled: dir => Audio.step(dir, false)
    }

    Item {
        visible: root.withControls && Config.settings.barVolume && root.showTime
        anchors.verticalCenter: parent.verticalCenter
        width: 11
        height: 14
        Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.color.divider }
    }

    // Date and time: click for the calendar.
    Item {
        id: timeBox
        visible: root.showTime
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: timeRow.implicitWidth
        implicitHeight: 26

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.sm
            color: Theme.color.hover
            opacity: timeMouse.containsMouse || Ui.open === "calendar" ? 1 : 0
            Behavior on opacity { HoverAnim { entering: timeMouse.containsMouse || Ui.open === "calendar" } }
        }
        Row {
            id: timeRow
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 8
            rightPadding: 8
            spacing: 7
            StyledText {
                visible: Config.settings.clockDate
                anchors.baseline: timeText.baseline
                text: Qt.formatDateTime(clock.date, "ddd d MMM")
                color: Theme.color.textDim
            }
            StyledText {
                id: timeText
                visible: Config.settings.barTime
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, (Config.settings.clock24h ? "HH:mm" : "h:mm") + (Config.settings.clockSeconds ? ":ss" : "") + (Config.settings.clock24h ? "" : " AP"))
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
        MouseArea {
            id: timeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.toggleAt("calendar", root)
        }
    }

    IconButton {
        visible: root.withControls && Config.settings.barControls
        anchors.verticalCenter: parent.verticalCenter
        icon: "sliders"
        iconSize: 15
        tooltip: Notifs.unread > 0 ? Notifs.unread + " new notification" + (Notifs.unread > 1 ? "s" : "") : "Control center"
        active: Ui.open === "control"
        onClicked: Ui.toggleAt("control", root)

        // Unread notifications dot.
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 3
            width: 7
            height: 7
            radius: 3.5
            color: Theme.color.accent
            border.width: 1.5
            border.color: Theme.color.surface
            scale: Notifs.unread > 0 ? 1 : 0
            Behavior on scale { Anim {} }
        }
    }
}
