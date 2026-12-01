import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme
import qs.services
import qs.components

ColumnLayout {
    spacing: 22

    readonly property var engines: [
        { name: "Google", url: "https://www.google.com/search?q=%s" },
        { name: "DuckDuckGo", url: "https://duckduckgo.com/?q=%s" },
        { name: "Brave", url: "https://search.brave.com/search?q=%s" },
        { name: "Startpage", url: "https://www.startpage.com/do/search?q=%s" },
        { name: "Bing", url: "https://www.bing.com/search?q=%s" }
    ]
    readonly property var hidden: Config.settings.hiddenApps.map(id => {
        const e = Search.allApps.find(a => a.id === id);
        return { id: id, name: e?.name ?? id, icon: e?.icon ?? "" };
    })

    Group {
        title: "Launcher"
        SettingRow {
            title: "Search the web with"
            sub: "Used when you press Enter on “Search the web”"
            below: true
            Row {
                spacing: 6
                Repeater {
                    model: engines
                    delegate: Chip {
                        required property var modelData
                        label: modelData.name
                        on: Config.settings.webSearch === modelData.url
                        onClicked: SettingsUi.set("webSearch", modelData.url)
                    }
                }
            }
        }
    }

    Group {
        title: "Hidden apps"
        note: "Hide an app from its right-click menu in the launcher."
        SettingRow {
            visible: hidden.length === 0
            title: "No hidden apps"
        }
        Repeater {
            model: hidden
            delegate: SettingRow {
                required property var modelData
                title: modelData.name
                Chip {
                    label: "Show again"
                    onClicked: { Search.setHidden(modelData.id, false); SettingsUi.saved(); }
                }
            }
        }
    }

    Group {
        title: "Clipboard"
        SettingRow {
            title: "Paste right away"
            sub: "Picking something in the clipboard (Meta+V) pastes it into the app you were in. Off = it is only copied."
            Switch {
                checked: Config.settings.clipAutoPaste
                onToggled: c => SettingsUi.set("clipAutoPaste", c)
            }
        }
    }

    ResetRow { pageKey: "launcher" }
}
