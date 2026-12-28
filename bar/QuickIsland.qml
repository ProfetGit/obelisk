import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// "My buttons": apps and quick actions the user put on the bar.
Island {
    id: root
    kind: "shortcuts"
    padding: 4
    spacing: 1
    shown: Config.settings.barShortcuts.length > 0

    Repeater {
        model: Config.settings.barShortcuts

        Item {
            id: slot
            required property string modelData
            readonly property bool isApp: modelData.startsWith("app:")
            readonly property var entry: isApp ? DesktopEntries.byId(modelData.slice(4)) : null
            readonly property var act: isApp ? null : BarLayout.action(modelData.slice(7))
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            visible: entry !== null || act !== null

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.sm
                readonly property bool on: slot.act !== null && BarLayout.actionOn(slot.act.id)
                color: on ? Theme.color.accentSoft : Theme.color.hover
                opacity: on || mouse.containsMouse ? 1 : 0
                Behavior on opacity { HoverAnim { entering: mouse.containsMouse } }
            }
            IconImage {
                anchors.centerIn: parent
                visible: slot.isApp
                implicitSize: 18
                source: slot.entry ? Quickshell.iconPath(slot.entry.icon, "application-x-executable") : ""
                scale: mouse.pressed ? 0.86 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }
            }
            Icon {
                anchors.centerIn: parent
                visible: !slot.isApp
                name: slot.act ? (slot.act.id === "dnd" && Sys.dnd ? "bellOff" : slot.act.icon) : ""
                size: 15
                color: slot.act && BarLayout.actionOn(slot.act.id) ? Theme.color.accent : mouse.containsMouse ? Theme.color.text : Theme.color.textDim
                scale: mouse.pressed ? 0.86 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }
            }
            Tooltip { text: slot.entry?.name ?? slot.act?.name ?? ""; show: mouse.containsMouse; pressed: mouse.pressed }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    if (m.button === Qt.RightButton) BarLayout.customize("shortcuts");
                    else if (slot.entry) Search.launchApp(slot.entry);
                    else if (slot.act) BarLayout.run(slot.act.id);
                }
            }
        }
    }
}
