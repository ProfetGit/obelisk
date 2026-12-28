import QtQuick
import qs.theme
import qs.services
import qs.components

Island {
    id: root
    kind: "stats"
    shown: Config.settings.barStatCpu || Config.settings.barStatGpu || Config.settings.barStatRam
    padding: 12
    spacing: 16
    lit: mouse.containsMouse || open

    readonly property bool open: Ui.open === "stats"

    TextMetrics { id: pctMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.md; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; text: "00%" }
    TextMetrics { id: degMetrics; font.family: Theme.font.family; font.pixelSize: Theme.font.sm; font.features: { "tnum": 1 }; text: "00°" }

    component Value: StyledText {
        property real fixedWidth
        width: Math.max(fixedWidth, implicitWidth)
        font.features: { "tnum": 1 }
    }

    // Icon, load, and temperature as a quieter second figure.
    component Stat: Row {
        property string icon
        property real load
        property real temp: -1
        property bool hot: false
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: parent.icon
            size: 14
            strokeWidth: 1.9
            color: parent.hot ? Theme.color.danger : Theme.color.textFaint
        }
        Value {
            id: loadText
            anchors.verticalCenter: parent.verticalCenter
            fixedWidth: Math.ceil(pctMetrics.advanceWidth)
            // 100 drops its sign so a busy computer doesn't push the whole bar sideways.
            text: Math.round(parent.load) >= 100 ? "100" : Math.round(parent.load) + "%"
            horizontalAlignment: Text.AlignRight
            font.weight: Font.DemiBold
            color: parent.hot ? Theme.color.danger : Theme.color.text
        }
        Value {
            visible: parent.temp >= 0
            anchors.baseline: loadText.baseline
            fixedWidth: Math.ceil(degMetrics.advanceWidth)
            text: Math.round(parent.temp) + "°"
            font.pixelSize: Theme.font.sm
            color: parent.hot ? Theme.color.danger : Theme.color.textFaint
        }
    }

    Stat { visible: Config.settings.barStatCpu; icon: "cpu"; load: Stats.cpu; temp: Config.settings.barStatTemps ? Stats.cpuTemp : -1; hot: Stats.cpuTemp >= 90 }
    Stat { visible: Config.settings.barStatGpu; icon: "gpu"; load: Stats.gpu; temp: Config.settings.barStatTemps ? Stats.gpuTemp : -1; hot: Stats.gpuTemp >= 83 }
    Stat { visible: Config.settings.barStatRam; icon: "ram"; load: Stats.ram; hot: Stats.ram >= 90 }

    overlay: MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.toggleAt("stats", root)
    }
}
