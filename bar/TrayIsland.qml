import QtQuick
import Quickshell
import Quickshell.Widgets
import QtQuick.Effects
import Quickshell.Services.SystemTray
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    kind: "tray"
    padding: 4
    spacing: 1
    shown: SystemTray.items.values.some(i => i.status !== Status.Passive && !BarLayout.trayHidden(i))

    Repeater {
        id: repeater
        model: SystemTray.items

        Item {
            id: slot
            required property SystemTrayItem modelData
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            visible: modelData.status !== Status.Passive && !BarLayout.trayHidden(modelData)

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.sm
                color: Theme.color.hover
                opacity: mouse.containsMouse ? 1 : 0
                Behavior on opacity { HoverAnim { entering: mouse.containsMouse } }
            }

            // Muted to the bar's greys at rest, full colour on hover or when it wants attention.
            IconImage {
                id: trayIcon
                anchors.centerIn: parent
                implicitSize: 16
                source: slot.modelData.icon
                scale: mouse.pressed ? 0.86 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }
                readonly property bool vivid: mouse.containsMouse || slot.modelData.status === Status.NeedsAttention
                property real sat: vivid ? 0 : -0.88
                property real dim: vivid ? 1 : 0.82
                Behavior on sat { HoverAnim { entering: trayIcon.vivid } }
                Behavior on dim { HoverAnim { entering: trayIcon.vivid } }
                opacity: dim
                layer.enabled: true
                layer.effect: MultiEffect { saturation: trayIcon.sat }
            }

            Tooltip {
                text: slot.modelData.tooltipTitle || slot.modelData.title || slot.modelData.id
                show: mouse.containsMouse
                pressed: mouse.pressed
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
                cursorShape: Qt.PointingHandCursor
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
