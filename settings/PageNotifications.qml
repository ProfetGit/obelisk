import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    spacing: 22

    readonly property var quiet: Config.settings.mutedApps.map(a => ({ key: "mutedApps", value: a, what: "No pop-ups or sound", label: a }))
        .concat(Config.settings.silencedApps.map(a => ({ key: "silencedApps", value: a, what: "Pop-ups, no sound", label: a })))
        .concat(Config.settings.silencedKinds.map(k => ({ key: "silencedKinds", value: k, what: "Pop-ups, no sound", label: Notifs.kindLabel(k) })))

    // "Until tomorrow" always ends at 8:00 sharp.
    readonly property bool untilMorning: Sys.dndUntil > 0 && Qt.formatTime(new Date(Sys.dndUntil), "HH:mm:ss.zzz") === "08:00:00.000"

    Group {
        title: "Notifications"
        SettingRow {
            title: "Do not disturb"
            sub: Sys.dnd ? (Sys.dndUntil ? "On until " + Sys.clockTime(new Date(Sys.dndUntil)) : "On. Pop-ups and sounds are held back; urgent ones still show")
                         : "Off"
            below: true
            Row {
                spacing: 6
                Chip { label: "Off"; on: !Sys.dnd; onClicked: { Sys.setDnd(false, 0); SettingsUi.saved(); } }
                Chip { label: "1 hour"; on: Sys.dnd && Sys.dndUntil > 0 && Sys.dndUntil - Date.now() <= 3600000 && Sys.dndUntil - Date.now() > 0; onClicked: { Sys.setDnd(true, 60); SettingsUi.saved(); } }
                Chip { label: "3 hours"; on: Sys.dnd && Sys.dndUntil > Date.now() + 3600000 && !untilMorning; onClicked: { Sys.setDnd(true, 180); SettingsUi.saved(); } }
                Chip { label: "Until tomorrow"; on: Sys.dnd && Sys.dndUntil > Date.now() + 3600000 && untilMorning; onClicked: { Sys.setDnd(true, -1); SettingsUi.saved(); } }
                Chip { label: "Until I turn it off"; on: Sys.dnd && !Sys.dndUntil; onClicked: { Sys.setDnd(true, 0); SettingsUi.saved(); } }
            }
        }
        SettingRow {
            title: "Play a sound"
            sub: "A soft chime when a notification arrives"
            Switch {
                checked: Config.settings.notifSound
                onToggled: c => SettingsUi.set("notifSound", c)
            }
        }
    }

    Group {
        title: "Try it"
        SettingRow {
            title: "Send a test notification"
            sub: Sys.dnd ? "Do not disturb is on, so it goes quietly into the list in the control center" : "Shows how a notification looks and sounds"
            Chip {
                label: "Send"
                icon: "bell"
                onClicked: Quickshell.execDetached(["notify-send", "-a", "Obelisk", "-i", "preferences-desktop-notification", "Test notification", "This is how notifications look. Click it or wait and it goes away."])
            }
        }
    }

    Group {
        title: "Quieted apps"
        note: "Quiet an app by right-clicking one of its pop-ups, or with the bell and speaker on its card in the control center."
        SettingRow {
            visible: quiet.length === 0
            title: "No quieted apps"
            sub: "Every app can pop up and make a sound"
        }
        Repeater {
            model: quiet
            delegate: SettingRow {
                required property var modelData
                title: modelData.label
                sub: modelData.what
                Chip {
                    label: "Back to normal"
                    onClicked: { Notifs.toggleList(modelData.key, modelData.value, false); SettingsUi.saved(); }
                }
            }
        }
    }

    ResetRow { pageKey: "notifications" }
}
