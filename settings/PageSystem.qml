import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme
import qs.services
import qs.components

// Things people look for in "Settings" that KDE already handles well: one click
// opens the right page of KDE's System Settings.
ColumnLayout {
    spacing: 22

    readonly property var groups: [
        { title: "Screen and sound", items: [
            { name: "Displays", sub: "Resolution, refresh rate, arrangement", icon: "preferences-desktop-display", kcm: "kcm_kscreen" },
            { name: "Night light", sub: "Warmer colours in the evening", icon: "redshift-status-on", kcm: "kcm_nightlight" },
            { name: "Sound devices", sub: "Speakers, headset, microphone", icon: "audio-card", kcm: "kcm_pulseaudio" },
            { name: "Lock screen timing", sub: "When the screen locks by itself", icon: "system-lock-screen", kcm: "kcm_screenlocker" } ] },
        { title: "Connections", items: [
            { name: "Network", sub: "Wired, Wi-Fi, VPN", icon: "preferences-system-network", kcm: "kcm_networkmanagement" },
            { name: "Bluetooth", sub: "Pair headphones and controllers", icon: "preferences-system-bluetooth", kcm: "kcm_bluetooth" } ] },
        { title: "Input", items: [
            { name: "Mouse", sub: "Pointer speed, buttons, scrolling", icon: "preferences-desktop-mouse", kcm: "kcm_mouse" },
            { name: "Keyboard", sub: "Layouts, repeat rate", icon: "preferences-desktop-keyboard", kcm: "kcm_keyboard" },
            { name: "Game controllers", sub: "Test and set up gamepads", icon: "input-gaming", kcm: "kcm_gamecontroller" } ] },
        { title: "System", items: [
            { name: "Date and time", sub: "Time zone, set the clock", icon: "preferences-system-time", kcm: "kcm_clock" },
            { name: "Language and region", sub: "Language, number and date formats", icon: "preferences-desktop-locale", kcm: "kcm_regionandlang" },
            { name: "Apps at start-up", sub: "What opens when you log in", icon: "preferences-system-session-services", kcm: "kcm_autostart" },
            { name: "Users", sub: "Your account, picture, password", icon: "system-users", kcm: "kcm_users" },
            { name: "Default apps", sub: "Browser, email, file manager", icon: "preferences-desktop-default-applications", kcm: "kcm_componentchooser" } ] }
    ]

    Repeater {
        model: groups
        delegate: ColumnLayout {
            id: grp
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            StyledText {
                text: grp.modelData.title
                font.pixelSize: Theme.font.sm
                font.weight: Font.Medium
                color: Theme.color.textDim
                Layout.leftMargin: 4
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 10
                rowSpacing: 10
                Repeater {
                    model: grp.modelData.items
                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        radius: Theme.radius.md
                        color: tm.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                        border.width: 1
                        border.color: tm.containsMouse ? Theme.color.textFaint : Theme.color.border
                        scale: tm.pressed ? 0.985 : 1
                        Behavior on color { HoverColor { entering: tm.containsMouse } }
                        Behavior on border.color { HoverColor { entering: tm.containsMouse } }
                        Behavior on scale { Anim { duration: Theme.anim.fast } }
                        Image {
                            id: ic
                            x: 16
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            sourceSize: Qt.size(60, 60)
                            source: Quickshell.iconPath(tile.modelData.icon, "preferences-system")
                        }
                        ColumnLayout {
                            anchors.left: ic.right
                            anchors.leftMargin: 14
                            anchors.right: arrow.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            StyledText { text: tile.modelData.name; font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideRight }
                            StyledText { text: tile.modelData.sub; font.pixelSize: Theme.font.xs + 1; color: Theme.color.textDim; Layout.fillWidth: true; elide: Text.ElideRight }
                        }
                        Icon {
                            id: arrow
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            name: "open"
                            size: 14
                            color: tm.containsMouse ? Theme.color.textDim : Theme.color.textFaint
                        }
                        MouseArea {
                            id: tm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { Ui.close(); Quickshell.execDetached(["systemsettings", tile.modelData.kcm]); }
                        }
                    }
                }
            }
        }
    }
}
