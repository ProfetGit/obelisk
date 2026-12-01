import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// "Reset this page": asks once more before it changes anything, then settles back.
Item {
    id: root
    property string pageKey
    readonly property bool atDefault: SettingsUi.isDefault(pageKey)
    property bool asking: false

    Layout.fillWidth: true
    implicitHeight: 40

    Timer { id: cancel; interval: 4000; onTriggered: root.asking = false }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.atDefault ? "Everything here is as it came" : root.asking ? "Click again to reset — this can't be undone" : ""
            font.pixelSize: Theme.font.xs + 1
            color: root.asking ? Theme.color.text : Theme.color.textFaint
        }
        Chip {
            visible: !root.atDefault
            label: root.asking ? "Yes, reset" : "Reset this page"
            icon: "undo"
            on: root.asking
            onClicked: {
                if (!root.asking) { root.asking = true; cancel.restart(); return; }
                root.asking = false;
                SettingsUi.reset(root.pageKey);
            }
        }
    }
}
