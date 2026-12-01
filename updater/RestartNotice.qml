import QtQuick
import qs.theme
import qs.services

// "Restart to finish" with Restart now (two clicks).
Notice {
    id: root
    icon: "refresh"
    tone: "accent"
    property var reasons: Updates.rebootReasons
    title: "Restart to finish"
    text: "New versions of " + Updates.reasonText(reasons) + " are installed but only take over after a restart."
          + (reasons.indexOf("driver") >= 0 ? " Until then, games may refuse to start." : "")

    UButton {
        primary: true
        implicitHeight: 32
        text: "Restart now"
        confirm: "Click again to restart"
        onClicked: Updates.restartNow()
    }
}
