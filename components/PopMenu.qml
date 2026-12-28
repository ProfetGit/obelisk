import QtQuick
import QtQuick.Effects
import qs.theme

// Small context menu card. entries: [{ text, action, danger?, active?, separator? }]
// upward: grows from its bottom edge (dock); otherwise from the top (launcher).
Rectangle {
    id: root
    property var entries: []
    property bool shown: false
    property bool upward: true
    signal picked(var entry)
    // Index of an entry with `confirm` that was clicked once and now asks again.
    property int arming: -1
    onShownChanged: arming = -1
    onEntriesChanged: arming = -1
    Timer { running: root.arming >= 0; interval: 2500; onTriggered: root.arming = -1 }

    // Wide enough for the longest entry (icon + text + padding), within limits.
    FontMetrics { id: fm; font.family: Theme.font.family; font.pixelSize: Theme.font.md }
    readonly property real longest: entries.reduce((m, e) => Math.max(m, e.separator ? 0 : fm.advanceWidth(e.confirm && e.confirm.length > (e.text || "").length ? e.confirm : (e.text || ""))), 0)
    width: Math.min(380, Math.max(190, longest + 66))
    height: list.implicitHeight + 12
    radius: Theme.radius.md
    color: Theme.color.surface
    border.width: 1
    border.color: Theme.color.border
    transformOrigin: upward ? Item.Bottom : Item.Top

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.96
    visible: opacity > 0.01
    transform: Translate { y: root.shown ? 0 : (root.upward ? 6 : -6); Behavior on y { AnimInOut { entering: root.shown } } }
    Behavior on opacity { AnimInOut { entering: root.shown } }
    Behavior on scale { AnimInOut { entering: root.shown } }

    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Qt.rgba(0, 0, 0, 0.5)
        shadowBlur: 0.6
        shadowVerticalOffset: 4
        autoPaddingEnabled: true
    }

    Column {
        id: list
        x: 6
        y: 6
        width: root.width - 12

        Repeater {
            model: root.entries

            Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool armed: root.arming === index
                width: list.width
                implicitWidth: row.implicitWidth + 24
                height: modelData.separator ? 9 : 30

                Rectangle {
                    visible: entry.modelData.separator === true
                    anchors.centerIn: parent
                    width: parent.width - 12
                    height: 1
                    color: Theme.color.border
                }

                Rectangle {
                    visible: !entry.modelData.separator
                    anchors.fill: parent
                    radius: Theme.radius.sm
                    color: entry.armed ? Qt.alpha(Theme.color.danger, 0.16) : Theme.color.hover
                    opacity: area.containsMouse || entry.armed ? 1 : 0
                    Behavior on opacity { HoverAnim { entering: area.containsMouse || entry.armed } }
                }

                Row {
                    id: row
                    visible: !entry.modelData.separator
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    width: parent.width - 24

                    Item {
                        id: glyph
                        visible: entry.modelData.icon !== undefined || entry.modelData.active !== undefined
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16

                        Icon {
                            visible: entry.modelData.icon !== undefined
                            anchors.centerIn: parent
                            name: entry.modelData.icon ?? ""
                            size: 15
                            strokeWidth: 1.8
                            color: entry.modelData.danger ? Theme.color.danger
                                 : area.containsMouse ? Theme.color.text : Theme.color.textDim
                        }
                        Rectangle {
                            visible: entry.modelData.icon === undefined && entry.modelData.active !== undefined
                            anchors.centerIn: parent
                            width: entry.modelData.active ? 8 : 4
                            height: 4
                            radius: 2
                            color: entry.modelData.active ? Theme.color.accent : Theme.color.textFaint
                        }
                    }
                    StyledText {
                        width: Math.min(implicitWidth, row.width - (glyph.visible ? glyph.width + row.spacing : 0))
                        text: entry.armed ? entry.modelData.confirm : (entry.modelData.text ?? "")
                        elide: Text.ElideRight
                        color: entry.modelData.danger ? Theme.color.danger
                             : entry.modelData.active !== undefined || area.containsMouse ? Theme.color.text : Theme.color.textDim
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    enabled: !entry.modelData.separator
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        if (entry.modelData.confirm && !entry.armed) { root.arming = entry.index; return; }
                        root.picked(entry.modelData);
                    }
                }
            }
        }
    }
}
