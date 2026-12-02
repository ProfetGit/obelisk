import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    padding: 4
    spacing: 4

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

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 14
        color: Theme.color.divider
    }

    // App icon and name: click for a menu of window actions.
    Item {
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: nameText.x + nameText.width
        implicitHeight: 26
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.sm
            color: Theme.color.hover
            opacity: nameMouse.containsMouse || Ui.open === "window" ? 1 : 0
            Behavior on opacity { HoverAnim { entering: nameMouse.containsMouse || Ui.open === "window" } }
        }
        Kirigami.Icon {
            id: appIcon
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            source: Tasks.activeIcon
            visible: Tasks.activeAppId !== "" && Tasks.activeIcon !== null
            opacity: visible ? 1 : 0
            Behavior on opacity { Anim {} }
        }
        FadeText {
            id: nameText
            x: appIcon.visible ? appIcon.x + appIcon.width + 8 : 6
            Behavior on x { Anim {} }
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
