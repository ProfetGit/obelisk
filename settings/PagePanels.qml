import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    spacing: 22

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
