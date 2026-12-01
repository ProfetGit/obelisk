import QtQuick
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    shown: Config.settings.islandStats
    padding: 10
    spacing: 14
    color: mouse.containsMouse || open ? Theme.color.surface2 : Theme.color.surface
    border.color: open ? Theme.color.hover : Theme.color.border
    Behavior on color { HoverColor { entering: mouse.containsMouse || root.open } }
    Behavior on border.color { HoverColor { entering: root.open } }

    readonly property bool open: Ui.open === "stats"

    TextMetrics { id: pctMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.md; font.weight: Font.Medium; text: "100%" }
    TextMetrics { id: degMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.md; text: "100°" }

    component Value: StyledText {
        property real fixedWidth
        width: fixedWidth
        font.features: { "tnum": 1 }
    }

    component Stat: Row {
        property string icon
        property real load
        property real temp: -1
        property bool hot: false
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: parent.icon
            size: 15
            strokeWidth: 1.8
            color: parent.hot ? Theme.color.danger : Theme.color.textDim
        }
        Value {
            fixedWidth: Math.ceil(pctMetrics.advanceWidth)
            text: Math.round(parent.load) + "%"
            font.weight: Font.Medium
        }
        Value {
            visible: parent.temp >= 0
            fixedWidth: Math.ceil(degMetrics.advanceWidth)
            text: Math.round(parent.temp) + "°"
            color: parent.hot ? Theme.color.danger : Theme.color.textDim
        }
    }

    Stat { icon: "cpu"; load: Stats.cpu; temp: Stats.cpuTemp; hot: Stats.cpuTemp >= 90 }
    Stat { icon: "gpu"; load: Stats.gpu; temp: Stats.gpuTemp; hot: Stats.gpuTemp >= 83 }
    Stat { icon: "ram"; load: Stats.ram; hot: Stats.ram >= 90 }

    overlay: MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.toggleAt("stats", root)
    }
}
