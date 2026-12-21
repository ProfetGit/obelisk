import QtQuick
import qs.theme
import qs.services
import qs.components

// Thinking level: five cells that fill up to the chosen level. Click or drag across them.
Item {
    id: root
    readonly property var ids: Ai.levels
    readonly property var subs: ({
        none: "No extra thinking",
        low: "Quick answers, hardly any thinking",
        medium: "A good balance for most things",
        high: "Thinks things through first",
        xhigh: "Careful and thorough. Slower",
        max: "Deepest thinking. Slowest, uses the most of your limit",
        ultra: "Even deeper than Max. Very slow",
        persistent: "Keeps working on it until it is done"
    })
    readonly property var short: ({ none: "None", low: "Low", medium: "Med", high: "High", xhigh: "Extra", max: "Max", ultra: "Ultra", persistent: "Long" })
    readonly property int index: Math.max(0, ids.indexOf(Ai.effort))
    implicitHeight: 28 + 6 + sub.implicitHeight

    function pick(i) { i = Math.max(0, Math.min(ids.length - 1, i)); if (ids[i] !== Ai.effort) SettingsUi.set("aiEffort", ids[i]); }

    Row {
        id: cells
        x: 12
        width: parent.width - 24
        height: 28
        spacing: 3
        Repeater {
            model: root.ids
            Rectangle {
                id: cell
                required property var modelData
                required property int index
                readonly property bool lit: index <= root.index
                readonly property bool current: index === root.index
                width: (cells.width - 3 * (root.ids.length - 1)) / Math.max(1, root.ids.length)
                height: 28
                radius: 8
                color: lit ? Qt.alpha(Theme.color.accent, 0.28) : (cellHover ? Theme.color.hover : Theme.color.surface3)
                border.width: 1
                border.color: current ? Qt.alpha(Theme.color.accent, 0.55) : "transparent"
                property bool cellHover: false
                Behavior on color {
                    SequentialAnimation {
                        PauseAnimation { duration: cell.lit ? cell.index * 28 : (root.ids.length - 1 - cell.index) * 28 }
                        ColorAnimation { duration: 160 }
                    }
                }
                Behavior on border.color { CAnim {} }
                StyledText {
                    anchors.centerIn: parent
                    text: root.ids.length > 5 ? root.short[cell.modelData] : Ai.levelNames[cell.modelData]
                    font.pixelSize: Theme.font.sm
                    font.weight: cell.current ? Font.DemiBold : Font.Normal
                    color: cell.current ? Theme.color.text : cell.lit ? Theme.color.textDim : Theme.color.textFaint
                    Behavior on color { CAnim {} }
                }
            }
        }
    }
    MouseArea {
        anchors.fill: cells
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function cellAt(x) { return Math.floor(x / (cells.width / Math.max(1, root.ids.length))); }
        onPressed: m => root.pick(cellAt(m.x))
        onPositionChanged: m => { if (pressed) root.pick(cellAt(m.x)); }
    }
    StyledText {
        id: sub
        x: 14
        y: 34
        width: parent.width - 28
        text: root.subs[root.ids[root.index]] ?? ""
        font.pixelSize: Theme.font.xs
        color: Theme.color.textDim
        wrapMode: Text.WordWrap
    }
}
