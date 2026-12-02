pragma Singleton
import QtQuick
import Quickshell

// "A game is on": the focused window is full screen (or a borderless window exactly
// the size of its screen). Everything that ticks, draws or pops up checks `sleeping`.
Singleton {
    id: root
    // Tests: "on" / "off" pretend, "" = detect (`qs ipc -c obelisk call shell gamemode on|off|auto`).
    property string force: ""
    readonly property bool detected: Config.settings.sleepWhenGaming && Tasks.activeFullscreen
    readonly property bool sleeping: force === "on" ? true : force === "off" ? false : detected
}
