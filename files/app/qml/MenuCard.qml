import QtQuick
import QtQuick.Effects

Rectangle {
    id: root
    property var entries: []
    property bool shown: false
    property int level: 0
    signal picked(var entry)
    signal subRequested(var entry, real rowY)
    signal sliderMoved(string id, real value)

    FontMetrics { id: fm; font.family: Theme.font.family; font.pixelSize: Theme.font.md }
    FontMetrics { id: fmh; font.family: Theme.font.family; font.pixelSize: Theme.font.sm }
    readonly property real longest: entries.reduce((m, e) => {
        if (e.separator) return m;
        const t = fm.advanceWidth(e.text || "") + (e.hint ? fmh.advanceWidth(e.hint) + 28 : 0) + (e.type === "slider" ? 90 : 0);
        return Math.max(m, t);
    }, 0)
    width: Math.min(420, Math.max(210, longest + 74))
    height: list.implicitHeight + 12
    radius: Theme.radius.md
    color: Theme.color.surface
    border.width: 1
    border.color: Theme.color.border
    transformOrigin: Item.TopLeft
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.96
    visible: opacity > 0.01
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

    property int hovered: -1

    Column {
        id: list
        x: 6
        y: 6
        width: root.width - 12

        Repeater {
            model: root.entries
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool sep: modelData.separator === true
                readonly property bool head: modelData.header === true
                readonly property bool slider: modelData.type === "slider"
                readonly property bool lit: !sep && !head && !slider && !modelData.disabled && area.containsMouse
                width: list.width
                height: sep ? 9 : head ? 26 : slider ? 38 : 30

                Rectangle {
                    visible: row.sep
                    anchors.centerIn: parent
                    width: parent.width - 12
                    height: 1
                    color: Theme.color.border
                }
                StyledText {
                    visible: row.head
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.text ?? ""
                    color: Theme.color.textFaint
                    font.pixelSize: Theme.font.xs
                    font.letterSpacing: 0.6
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius.sm
                    color: Theme.color.hover
                    opacity: row.lit || (root.level === 0 && root.hovered === row.index && !!row.modelData.sub) ? 1 : 0
                    Behavior on opacity { HoverAnim { entering: row.lit } }
                }
                Item {
                    visible: !row.sep && !row.head && !row.slider
                    anchors.fill: parent
                    opacity: row.modelData.disabled ? 0.4 : 1
                    Item {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        Icon {
                            visible: !!row.modelData.icon
                            anchors.centerIn: parent
                            name: row.modelData.icon ?? ""
                            size: 15
                            strokeWidth: 1.8
                            color: row.modelData.danger ? Theme.color.danger : row.lit ? Theme.color.text : Theme.color.textDim
                        }
                        Image {
                            visible: !!row.modelData.appIcon
                            anchors.fill: parent
                            source: row.modelData.appIcon ? "image://icon/" + row.modelData.appIcon : ""
                            sourceSize: Qt.size(32, 32)
                        }
                    }
                    StyledText {
                        x: 34
                        width: parent.width - 44 - (hint.visible ? hint.implicitWidth + 10 : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.text ?? ""
                        elide: Text.ElideRight
                        color: row.modelData.danger ? Theme.color.danger : row.lit ? Theme.color.text : Theme.color.text
                    }
                    StyledText {
                        id: hint
                        visible: !!row.modelData.hint
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.hint ?? ""
                        color: Theme.color.textFaint
                        font.pixelSize: Theme.font.sm
                    }
                    Icon {
                        visible: row.modelData.checked === true
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: "check"
                        size: 14
                        color: Theme.color.accent
                    }
                    Icon {
                        visible: !!row.modelData.sub
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevronRight"
                        size: 14
                        color: Theme.color.textDim
                    }
                }
                Item {
                    visible: row.slider
                    anchors.fill: parent
                    StyledText {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.text ?? ""
                        color: Theme.color.textDim
                    }
                    Slider {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 96
                        value: row.modelData.value ?? 0
                        onMoved: v => root.sliderMoved(row.modelData.id, v)
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    enabled: !row.sep && !row.head && !row.slider
                    hoverEnabled: true
                    onContainsMouseChanged: {
                        if (containsMouse) {
                            root.hovered = row.index;
                            subTimer.restart();
                        } else subTimer.stop();
                    }
                    onClicked: {
                        if (row.modelData.disabled) return;
                        if (row.modelData.sub) { root.subRequested(row.modelData, row.mapToItem(root, 0, 0).y); return; }
                        root.picked(row.modelData);
                    }
                    Timer {
                        id: subTimer
                        interval: row.modelData.sub ? 140 : 1
                        onTriggered: root.subRequested(row.modelData, row.mapToItem(root, 0, 0).y)
                    }
                }
            }
        }
    }
}
