import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

Popout {
    id: root
    name: "stats"
    cardWidth: 400

    component Header: Item {
        property string icon
        property string title
        property string value
        property string sub
        property bool hot: false
        width: parent.width
        implicitHeight: 26

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Icon { anchors.verticalCenter: parent.verticalCenter; name: icon; size: 16; strokeWidth: 1.8; color: hot ? Theme.color.danger : Theme.color.textDim }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: title; font.weight: Font.Medium }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            StyledText {
                anchors.baseline: big.baseline
                text: sub
                color: hot ? Theme.color.danger : Theme.color.textDim
                font.features: { "tnum": 1 }
            }
            StyledText {
                id: big
                text: value
                font.pixelSize: Theme.font.xl
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
    }

    component Detail: StyledText {
        width: parent.width
        color: Theme.color.textDim
        font.pixelSize: Theme.font.sm
        font.features: { "tnum": 1 }
    }

    component Section: Column {
        width: parent.width
        spacing: 10
    }

    Section {
        Header {
            icon: "cpu"; title: "Processor"
            value: Math.round(Stats.cpu) + "%"
            sub: Math.round(Stats.cpuTemp) + "°" + (Stats.cpuGhz > 0 ? "   " + Stats.cpuGhz.toFixed(2) + " GHz" : "")
            hot: Stats.cpuTemp >= 90
        }
        Sparkline { width: parent.width; values: Stats.cpuHistory; capacity: Stats.historySize }
        Row {
            id: coreRow
            width: parent.width
            height: 22
            spacing: 3
            readonly property real barWidth: (width - spacing * Math.max(0, Stats.cores.length - 1)) / Math.max(1, Stats.cores.length)
            Repeater {
                model: Stats.cores.length
                Rectangle {
                    required property int index
                    readonly property real load: Stats.cores[index] ?? 0
                    width: coreRow.barWidth
                    height: coreRow.height
                    radius: 2
                    color: Theme.color.surface2
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        radius: 2
                        height: Math.max(2, parent.height * parent.load / 100)
                        color: Theme.color.accent
                        opacity: 0.45 + 0.55 * parent.load / 100
                        Behavior on height { Anim { duration: Theme.anim.slow } }
                        Behavior on opacity { Anim { duration: Theme.anim.slow } }
                    }
                }
            }
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.color.border }

    Section {
        Header {
            icon: "gpu"; title: "Graphics"
            value: Math.round(Stats.gpu) + "%"
            sub: Math.round(Stats.gpuTemp) + "°   " + Math.round(Stats.gpuWatts) + " W"
            hot: Stats.gpuTemp >= 83
        }
        Sparkline { width: parent.width; values: Stats.gpuHistory; capacity: Stats.historySize }
        Detail {
            text: "Video memory " + Stats.vramUsedGb.toFixed(1) + " / " + Stats.vramTotalGb.toFixed(0) + " GB    ·    " + Math.round(Stats.gpuMhz) + " MHz"
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.color.border }

    Section {
        Header {
            icon: "ram"; title: "Memory"
            value: Math.round(Stats.ram) + "%"
            sub: Stats.ramUsedGb.toFixed(1) + " / " + Stats.ramTotalGb.toFixed(0) + " GB"
            hot: Stats.ram >= 90
        }
        Rectangle {
            width: parent.width
            height: 6
            radius: 3
            color: Theme.color.surface2
            Rectangle {
                height: parent.height
                radius: 3
                width: parent.width * Stats.ram / 100
                color: Theme.color.accent
                Behavior on width { Anim { duration: Theme.anim.slow } }
            }
        }
        Detail {
            visible: Stats.swapUsedGb > 0.05
            text: "Swap in use " + Stats.swapUsedGb.toFixed(1) + " GB"
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.color.border }

    // Busiest apps right now (whole-PC share), and a way into the full monitor.
    Column {
        width: parent.width
        spacing: 6
        StyledText {
            text: "BUSIEST APPS"
            font.pixelSize: Theme.font.xs
            font.weight: Font.DemiBold
            font.letterSpacing: 0.6
            color: Theme.color.textFaint
        }
        Repeater {
            model: Stats.topApps
            Item {
                required property var modelData
                width: parent.width
                height: 22
                StyledText {
                    width: parent.width - 150
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    elide: Text.ElideRight
                    font.pixelSize: Theme.font.sm
                }
                StyledText {
                    anchors.right: memText.left
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: (modelData.cpu < 1 ? modelData.cpu.toFixed(1) : Math.round(modelData.cpu)) + "% CPU"
                    color: Theme.color.textDim
                    font.pixelSize: Theme.font.sm
                    font.features: { "tnum": 1 }
                }
                StyledText {
                    id: memText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 64
                    horizontalAlignment: Text.AlignRight
                    text: modelData.memMb >= 1024 ? (modelData.memMb / 1024).toFixed(1) + " GB" : Math.round(modelData.memMb) + " MB"
                    color: Theme.color.textDim
                    font.pixelSize: Theme.font.sm
                    font.features: { "tnum": 1 }
                }
            }
        }
        StyledText {
            visible: Stats.topApps.length === 0
            text: "Measuring…"
            color: Theme.color.textFaint
            font.pixelSize: Theme.font.sm
        }
    }

    MenuRow {
        width: parent.width
        icon: "monitor"
        text: "Open Vantage (all processes)"
        onTriggered: { Ui.close(); Quickshell.execDetached(["vantage"]); }
    }
}
