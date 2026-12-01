import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    spacing: 22

    SystemClock { id: now; precision: SystemClock.Seconds }
    readonly property string clockPreview: Qt.formatDateTime(now.date,
        (Config.settings.clock24h ? "HH:mm" : "h:mm") + (Config.settings.clockSeconds ? ":ss" : "") + (Config.settings.clock24h ? "" : " AP"))
        + (Config.settings.clockDate ? "   " + Qt.formatDateTime(now.date, "ddd d MMM") : "")

    Group {
        title: "Top bar"
        SettingRow {
            title: "Music in the middle"
            sub: "Song, cover and controls while something plays"
            Switch {
                checked: Config.settings.islandMusic
                onToggled: c => SettingsUi.set("islandMusic", c)
            }
        }
        SettingRow {
            title: "Computer stats"
            sub: "Processor, graphics card and memory use, with temperatures"
            Switch {
                checked: Config.settings.islandStats
                onToggled: c => SettingsUi.set("islandStats", c)
            }
        }
    }

    Group {
        title: "Clock"
        note: "Shown in the bar as: " + clockPreview + ". The lock screen follows the 24-hour choice."
        SettingRow {
            title: "24-hour clock"
            sub: Config.settings.clock24h ? "18:30" : "Off — 6:30 PM"
            Switch {
                checked: Config.settings.clock24h
                onToggled: c => SettingsUi.set("clock24h", c)
            }
        }
        SettingRow {
            title: "Show seconds"
            Switch {
                checked: Config.settings.clockSeconds
                onToggled: c => SettingsUi.set("clockSeconds", c)
            }
        }
        SettingRow {
            title: "Show the date next to the time"
            sub: "Click the clock any time for a calendar"
            Switch {
                checked: Config.settings.clockDate
                onToggled: c => SettingsUi.set("clockDate", c)
            }
        }
    }

    Group {
        title: "Dock"
        note: "The dock shows when the desktop is empty or the mouse touches the bottom edge of the main screen."
        SettingRow {
            id: hideRow
            title: "Hide after the mouse leaves"
            sub: Config.settings.dockHideDelay === 0 ? "Right away" : "After " + (Config.settings.dockHideDelay / 1000).toFixed(1).replace(".0", "") + " s"
            readonly property int maxMs: 2000
            Slider {
                width: 220
                value: Config.settings.dockHideDelay / hideRow.maxMs
                // Steps of 0.1 s.
                onMoved: v => SettingsUi.set("dockHideDelay", Math.round(v * hideRow.maxMs / 100) * 100)
            }
        }
    }

    Group {
        title: "Games"
        note: "A game counts when its window is full screen on the main screen."
        SettingRow {
            title: "Go quiet while a game is full screen"
            sub: "Hides the bar and dock, pauses the wallpaper and stats, and holds back notification pop-ups until you leave the game"
            Switch {
                checked: Config.settings.sleepWhenGaming
                onToggled: c => SettingsUi.set("sleepWhenGaming", c)
            }
        }
    }

    ResetRow { pageKey: "panels" }
}
