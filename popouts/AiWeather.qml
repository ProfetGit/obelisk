import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// Live weather for a place: now, and the days ahead. Data comes from Open-Meteo.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v && v.place).slice(0, 4)
    spacing: 10
    function info(code) {
        if (code === 0) return { icon: "sun", text: "Clear" };
        if (code === 1) return { icon: "sun", text: "Mostly clear" };
        if (code === 2) return { icon: "cloudSun", text: "Partly cloudy" };
        if (code === 3) return { icon: "cloud", text: "Overcast" };
        if (code === 45 || code === 48) return { icon: "fog", text: "Fog" };
        if (code >= 51 && code <= 57) return { icon: "rain", text: "Drizzle" };
        if (code >= 61 && code <= 67) return { icon: "rain", text: "Rain" };
        if (code >= 71 && code <= 77) return { icon: "snow", text: "Snow" };
        if (code >= 80 && code <= 82) return { icon: "rain", text: "Showers" };
        if (code === 85 || code === 86) return { icon: "snow", text: "Snow showers" };
        if (code >= 95) return { icon: "storm", text: "Thunderstorm" };
        return { icon: "cloud", text: "" };
    }
    function deg(v) { return v === null || v === undefined ? "–" : Math.round(v) + "°"; }
    function dayName(iso, i) { return i === 0 ? "Today" : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][new Date(iso + "T12:00:00").getDay()]; }

    Repeater {
        model: root.items
        Rectangle {
            id: card
            required property var modelData
            readonly property var found: Ai.rich["weather:" + String(modelData.place).trim().toLowerCase()] ?? null
            readonly property bool ready: found !== null && found.ok === true
            readonly property var now: ready ? found.now : null
            readonly property var cond: now ? root.info(now.code) : null
            width: root.width
            height: body.height + 28
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Theme.color.border
            Column {
                id: body
                x: 16; y: 14
                width: parent.width - 32
                spacing: 14
                Item {
                    width: parent.width
                    height: 62
                    Icon { id: bigIcon; visible: card.ready; x: 0; anchors.verticalCenter: parent.verticalCenter; name: card.cond?.icon ?? "cloud"; size: 46; strokeWidth: 1.6; color: Theme.color.accent }
                    Column {
                        x: card.ready ? 64 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText { text: String(card.modelData.place); textFormat: Text.PlainText; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
                        StyledText {
                            text: card.ready ? root.deg(card.now.temp) + "  " + (card.cond?.text ?? "") : card.found ? "No weather found for this place" : "Getting the weather…"
                            font.pixelSize: card.ready ? Theme.font.xl : Theme.font.md
                            font.weight: Font.DemiBold
                            color: card.ready ? Theme.color.text : Theme.color.textDim
                        }
                    }
                    Column {
                        visible: card.ready
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Row { spacing: 6; anchors.right: parent.right; Icon { anchors.verticalCenter: parent.verticalCenter; name: "temp"; size: 12; color: Theme.color.textFaint } StyledText { text: "Feels " + root.deg(card.now?.feels); font.pixelSize: Theme.font.sm; color: Theme.color.textDim } }
                        Row { spacing: 6; anchors.right: parent.right; Icon { anchors.verticalCenter: parent.verticalCenter; name: "wind"; size: 12; color: Theme.color.textFaint } StyledText { text: Math.round(card.now?.wind ?? 0) + " km/h"; font.pixelSize: Theme.font.sm; color: Theme.color.textDim } }
                        Row { spacing: 6; anchors.right: parent.right; Icon { anchors.verticalCenter: parent.verticalCenter; name: "drop"; size: 12; color: Theme.color.textFaint } StyledText { text: Math.round(card.now?.humidity ?? 0) + " %"; font.pixelSize: Theme.font.sm; color: Theme.color.textDim } }
                    }
                }
                Rectangle { visible: card.ready; width: parent.width; height: 1; color: Theme.color.border }
                Row {
                    visible: card.ready
                    width: parent.width
                    Repeater {
                        model: card.ready ? card.found.days.slice(0, 5) : []
                        Column {
                            required property var modelData
                            required property int index
                            width: body.width / 5
                            spacing: 5
                            StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: root.dayName(modelData.date, index); font.pixelSize: Theme.font.xs; color: Theme.color.textDim }
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: root.info(modelData.code).icon; size: 22; strokeWidth: 1.7; color: index === 0 ? Theme.color.accent : Theme.color.textDim }
                            StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: root.deg(modelData.max) + "  " + root.deg(modelData.min); font.pixelSize: Theme.font.xs; color: Theme.color.text }
                            StyledText { anchors.horizontalCenter: parent.horizontalCenter; visible: modelData.rain !== null && modelData.rain > 0; text: modelData.rain + " %"; font.pixelSize: 10; color: "#7aa8d8" }
                        }
                    }
                }
            }
        }
    }
}
