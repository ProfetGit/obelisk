import QtQuick

Item {
    id: root
    required property var ctl
    property alias nameText: nameInput.text
    signal filterMenuRequested(real x, real y)
    signal acceptRequested()
    signal focusRestore()
    height: 56
    readonly property bool saving: ctl.pickerMode === "save"
    property string selText: ""

    function focusName() { nameInput.forceActiveFocus(); nameInput.select(0, ctl.stemLength(nameInput.text)); }
    function setName(t) { nameInput.text = t; }

    Rectangle { width: parent.width; height: 1; color: Theme.color.border }
    property real corner: 0
    Rectangle { anchors.fill: parent; anchors.topMargin: 1; color: Theme.color.surface; bottomRightRadius: root.corner }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 1

        Rectangle {
            visible: root.saving
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: right.left
            anchors.rightMargin: 16
            height: 34
            radius: Theme.radius.md
            color: Theme.color.surface2
            border.width: 1
            border.color: nameInput.activeFocus ? Theme.color.accent : Theme.color.border
            Behavior on border.color { HoverColor { entering: nameInput.activeFocus } }
            TextInput {
                id: nameInput
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.color.text
                font.family: Theme.font.family
                font.pixelSize: Theme.font.md
                selectionColor: Theme.color.accent
                selectedTextColor: Theme.color.accentText
                selectByMouse: true
                clip: true
                text: root.ctl.currentName
                Keys.onReturnPressed: root.acceptRequested()
                Keys.onEnterPressed: root.acceptRequested()
                Keys.onEscapePressed: root.focusRestore()
            }
        }
        StyledText {
            visible: !root.saving
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: right.left
            anchors.rightMargin: 16
            elide: Text.ElideMiddle
            color: Theme.color.textDim
            text: root.ctl.pickerMode === "save-files" ? "Save " + root.ctl.saveFiles.length + (root.ctl.saveFiles.length === 1 ? " file" : " files") + " in this folder"
                : (root.selText || (root.ctl.pickerDirectory ? "Select a folder" : (root.ctl.pickerMultiple ? "Select one or more files" : "Select a file")))
            Connections {
                target: root.ctl.model
                function onSelectionChanged() {
                    root.selText = root.ctl.pickerSummary();
                    const n = root.ctl.selectedFileName();
                    if (root.saving && n !== "" && n !== nameInput.text) nameInput.text = n;
                }
            }
        }

        Row {
            id: right
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Item {
                id: filterBtn
                visible: root.ctl.filterNames.length > 0
                width: Math.min(220, fl.implicitWidth + 44)
                height: 34
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius.md
                    color: fm.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                    border.width: 1
                    border.color: Theme.color.border
                    Behavior on color { HoverColor { entering: fm.containsMouse } }
                }
                StyledText {
                    id: fl
                    x: 14
                    width: parent.width - 40
                    height: parent.height
                    elide: Text.ElideRight
                    text: root.ctl.filterNames[Math.max(0, root.ctl.filterIndex)] ?? ""
                }
                Icon { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; name: "chevronDown"; size: 14; color: Theme.color.textDim }
                MouseArea {
                    id: fm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { const p = filterBtn.mapToItem(root.Window.contentItem, 0, 0); root.filterMenuRequested(p.x, p.y - 6); }
                }
            }
            Button { text: "Cancel"; onClicked: root.ctl.cancelPicker() }
            Button { text: root.ctl.acceptLabel; primary: true; onClicked: root.acceptRequested() }
        }
    }
}
