import QtQuick
import QtQuick.Effects

Item {
    id: root
    property string text
    property bool undo: false
    property bool shown: false
    signal undoClicked()
    width: pill.width
    height: pill.height
    visible: pill.opacity > 0.01

    function show(t, u) {
        text = t;
        undo = u;
        shown = true;
        hide.restart();
    }
    Timer { id: hide; interval: 5000; onTriggered: root.shown = false }

    Rectangle {
        id: pill
        width: row.width + 28
        height: 40
        radius: Theme.radius.md
        color: Theme.color.surface3
        border.width: 1
        border.color: Theme.color.border
        opacity: root.shown ? 1 : 0
        y: root.shown ? 0 : 8
        Behavior on opacity { AnimInOut { entering: root.shown } }
        Behavior on y { AnimInOut { entering: root.shown } }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.5)
            shadowBlur: 0.7
            shadowVerticalOffset: 4
            autoPaddingEnabled: true
        }
        Row {
            id: row
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                width: Math.min(implicitWidth, 520)
                elide: Text.ElideMiddle
            }
            Rectangle {
                visible: root.undo
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 16; color: Theme.color.border
            }
            Item {
                visible: root.undo
                anchors.verticalCenter: parent.verticalCenter
                width: undoLbl.implicitWidth + 12
                height: 26
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius.sm
                    color: Theme.color.accentSoft
                    opacity: um.containsMouse ? 1 : 0
                    Behavior on opacity { HoverAnim { entering: um.containsMouse } }
                }
                StyledText { id: undoLbl; anchors.centerIn: parent; text: "Undo"; color: Theme.color.accent; font.weight: Font.Medium }
                MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.shown = false; root.undoClicked(); } }
            }
        }
    }
}
