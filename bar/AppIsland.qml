import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    kind: "apps"
    padding: 4
    spacing: 4
    shown: Config.settings.barAppsButton || Config.settings.barAiButton || Config.settings.barAppsName

    readonly property string appName: {
        if (!Tasks.activeAppId) return "Desktop";
        if (Tasks.activeAppName) return Tasks.activeAppName;
        const id = Tasks.activeAppId;
        return id.charAt(0).toUpperCase() + id.slice(1);
    }

    IconButton {
        visible: Config.settings.barAppsButton
        anchors.verticalCenter: parent.verticalCenter
        icon: "apps"
        iconSize: 15
        active: Ui.open === "launcher"
        tooltip: "Apps"
        onClicked: Ui.toggle("launcher")
    }

    IconButton {
        visible: Config.settings.barAiButton
        anchors.verticalCenter: parent.verticalCenter
        icon: "obelisk"
        iconSize: 18
        active: Ui.open === "ai"
        tooltip: Ai.questions.count ? "The assistant needs your OK" : Ai.busy ? "The assistant is working (Meta+Z)" : Ai.unseen ? "Your answer is ready (Meta+Z)" : "Assistant (Meta+Z)"
        onClicked: Ai.toggle()
        // Working, answered or waiting for you: a dot on the button.
        Rectangle {
            id: dot
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 2
            width: 7
            height: 7
            radius: 3.5
            color: Ai.questions.count ? Theme.color.danger : Theme.color.accent
            visible: Ui.open !== "ai" && (Ai.busy || Ai.unseen || Ai.questions.count > 0)
            SequentialAnimation on opacity {
                running: dot.visible && Ai.busy && !GameMode.sleeping
                loops: Animation.Infinite
                onRunningChanged: if (!running) dot.opacity = 1
                NumberAnimation { to: 0.25; duration: 700 }
                NumberAnimation { to: 1; duration: 700 }
            }
        }
    }

    Rectangle {
        visible: (Config.settings.barAppsButton || Config.settings.barAiButton) && Config.settings.barAppsName
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 14
        color: Theme.color.divider
    }

    // App icon and name: click for a menu of window actions.
    Item {
        visible: Config.settings.barAppsName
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
