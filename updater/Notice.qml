import QtQuick
import qs.theme
import qs.components

// A short message box: icon, title, text, optional buttons (default content).
// tone: "info" (quiet), "accent" (do this), "danger" (blocked / failed).
Rectangle {
    id: root
    property string icon: "warning"
    property string title
    property string text: ""
    property string tone: "info"
    default property alias buttons: buttonRow.data

    readonly property color ink: tone === "danger" ? Theme.color.danger : tone === "accent" ? Theme.color.accent : Theme.color.textDim

    width: parent ? parent.width : 300
    implicitHeight: col.implicitHeight + 24
    radius: Theme.radius.md
    color: tone === "info" ? Theme.color.surface2 : Qt.alpha(ink, 0.08)
    border.width: 1
    border.color: tone === "info" ? Theme.color.border : Qt.alpha(ink, 0.32)

    Icon {
        id: glyph
        x: 12
        y: 13
        name: root.icon
        size: 17
        strokeWidth: 1.8
        color: root.ink
    }
    Column {
        id: col
        anchors.left: glyph.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 12
        spacing: 4
        StyledText { width: parent.width; text: root.title; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
        StyledText {
            width: parent.width
            visible: text !== ""
            text: root.text
            wrapMode: Text.Wrap
            color: Theme.color.textDim
            font.pixelSize: Theme.font.sm
            lineHeight: 1.15
        }
        Flow {
            id: buttonRow
            width: parent.width
            spacing: 8
            topPadding: children.length ? 6 : 0
        }
    }
}
