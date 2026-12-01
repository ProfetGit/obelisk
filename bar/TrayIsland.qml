import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.theme
import qs.components

Island {
    id: root
    required property var bar
    padding: 5
    spacing: 2
    shown: repeater.count > 0

    Repeater {
        id: repeater
        model: SystemTray.items

        Item {
            id: slot
            required property SystemTrayItem modelData
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            visible: modelData.status !== Status.Passive

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.sm
                color: Theme.color.hover
                opacity: mouse.containsMouse ? 1 : 0
                Behavior on opacity { HoverAnim { entering: mouse.containsMouse } }
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: slot.modelData.icon
                scale: mouse.pressed ? 0.86 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }
            }

            Tooltip {
                text: slot.modelData.tooltipTitle || slot.modelData.title || slot.modelData.id
                show: mouse.containsMouse && !mouse.pressed
            }

            QsMenuAnchor {
                id: menu
                menu: slot.modelData.menu
                anchor.item: slot
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
                anchor.margins.top: 8
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: m => {
                    if (m.button === Qt.RightButton || (m.button === Qt.LeftButton && slot.modelData.onlyMenu)) {
                        if (slot.modelData.hasMenu) menu.open();
                    } else if (m.button === Qt.MiddleButton) {
                        slot.modelData.secondaryActivate();
                    } else {
                        slot.modelData.activate();
                    }
                }
                onWheel: w => slot.modelData.scroll(w.angleDelta.y / 120, false)
            }
        }
    }
}
