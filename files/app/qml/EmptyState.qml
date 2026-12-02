import QtQuick

Item {
    id: root
    property string glyph: "emptyFolder"
    property string text
    property string hint: ""
    Column {
        anchors.centerIn: parent
        spacing: 12
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: root.glyph; size: 56; strokeWidth: 1.2; color: Theme.color.surface3 }
        StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: root.text; color: Theme.color.textDim; font.pixelSize: Theme.font.lg }
        StyledText { visible: root.hint !== ""; anchors.horizontalCenter: parent.horizontalCenter; text: root.hint; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm }
    }
}
