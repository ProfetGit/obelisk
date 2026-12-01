pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool sleeping: Config.settings.sleepWhenGaming && Tasks.activeFullscreen
}
