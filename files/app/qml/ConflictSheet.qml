import QtQuick

Sheet {
    id: root
    required property var ops
    property string name
    property bool isDir: false
    property string folder
    property bool all: false
    dismissible: false
    cardWidth: 440

    Connections {
        target: root.ops
        function onConflictAsked(name, isDir, folder) {
            root.name = name; root.isDir = isDir; root.folder = folder; root.all = false; root.open = true;
        }
    }
    function answer(c) { open = false; ops.resolveConflict(c, all); }

    Row {
        spacing: 12
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "warning2"; size: 24; color: Theme.color.accent }
        Column {
            width: root.cardWidth - 40 - 36
            spacing: 4
            StyledText { width: parent.width; text: "“" + root.name + "” already exists"; font.pixelSize: Theme.font.lg; font.weight: Font.Medium; elide: Text.ElideMiddle }
            StyledText {
                width: parent.width
                text: root.isDir ? "A folder with this name is already in this location. Replacing merges the two." : "A file with this name is already in this location."
                color: Theme.color.textDim
                wrapMode: Text.Wrap
            }
        }
    }
    Item {
        width: parent.width
        height: 24
        Row {
        spacing: 8
        height: 24
        Rectangle {
            width: 18; height: 18; radius: 5
            anchors.verticalCenter: parent.verticalCenter
            color: root.all ? Theme.color.accent : "transparent"
            border.width: 1
            border.color: root.all ? Theme.color.accent : Theme.color.textFaint
            Behavior on color { CAnim { duration: Theme.anim.fast } }
            Icon { anchors.centerIn: parent; name: "check"; size: 12; strokeWidth: 2.4; color: Theme.color.accentText; opacity: root.all ? 1 : 0; Behavior on opacity { Anim { duration: Theme.anim.fast } } }
        }
        StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Apply to all remaining items"; color: Theme.color.textDim }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.all = !root.all }
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Button { text: "Cancel"; onClicked: { root.open = false; root.ops.cancel(); } }
        Button { text: "Skip"; onClicked: root.answer("skip") }
        Button { text: "Keep both"; onClicked: root.answer("keep") }
        Button { text: "Replace"; primary: true; onClicked: root.answer("replace") }
    }
}
