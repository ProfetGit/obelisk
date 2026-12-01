import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    padding: 4
    spacing: 6

    readonly property string appName: {
        if (!Tasks.activeAppId) return "Desktop";
        if (Tasks.activeAppName) return Tasks.activeAppName;
        const id = Tasks.activeAppId;
        return id.charAt(0).toUpperCase() + id.slice(1);
    }

    IconButton {
        anchors.verticalCenter: parent.verticalCenter
        icon: "apps"
        iconSize: 15
        active: Ui.open === "launcher"
        tooltip: "Apps"
        onClicked: Ui.toggle("launcher")
    }

    // App name: click for a menu of window actions.
    Item {
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: nameText.width + 6
        implicitHeight: 26
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.sm
            color: Theme.color.hover
            opacity: nameMouse.containsMouse || Ui.open === "window" ? 1 : 0
            Behavior on opacity { HoverAnim { entering: nameMouse.containsMouse || Ui.open === "window" } }
        }
        FadeText {
            id: nameText
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            value: root.appName
            font.weight: Font.Medium
            rightPadding: 6
            width: Math.min(implicitWidth, 260)
            elide: Text.ElideRight
        }
        MouseArea {
            id: nameMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: Tasks.activeAppId !== ""
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.toggleAt("window", root)
        }
    }
}
