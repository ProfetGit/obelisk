import QtQuick
import qs.theme
import qs.components

// A labelled text box for forms in the panel. multi = several lines.
Column {
    id: root
    property string label
    property string hint
    property string placeholder
    property bool multi: false
    property alias text: edit.text
    property bool mono: false
    spacing: 5
    signal accepted()

    StyledText { text: root.label; font.pixelSize: Theme.font.xs; font.weight: Font.DemiBold; color: Theme.color.textFaint }
    Rectangle {
        width: parent.width
        height: root.multi ? 78 : 36
        radius: Theme.radius.md
        color: Theme.color.base
        border.width: 1
        border.color: edit.activeFocus ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
        Behavior on border.color { CAnim {} }
        Flickable {
            anchors.fill: parent
            anchors.margins: 10
            anchors.topMargin: root.multi ? 8 : 0
            anchors.bottomMargin: root.multi ? 8 : 0
            clip: true
            contentHeight: Math.max(height, edit.implicitHeight)
            contentWidth: width
            TextEdit {
                id: edit
                width: parent.width
                y: root.multi ? 0 : Math.max(0, (parent.height - implicitHeight) / 2)
                wrapMode: root.multi ? TextEdit.WrapAnywhere : TextEdit.NoWrap
                textFormat: TextEdit.PlainText
                color: Theme.color.text
                selectionColor: Qt.alpha(Theme.color.accent, 0.45)
                font.family: root.mono ? Theme.font.mono : Theme.font.family
                font.pixelSize: root.mono ? Theme.font.sm : Theme.font.md
                Keys.onPressed: e => { if (!root.multi && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { root.accepted(); e.accepted = true; } }
                StyledText { visible: !edit.text && !edit.preeditText; text: root.placeholder; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm }
            }
        }
    }
    StyledText { visible: root.hint !== ""; width: parent.width; text: root.hint; wrapMode: Text.WordWrap; font.pixelSize: Theme.font.xs; color: Theme.color.textFaint }
}
