import QtQuick

Rectangle {
    id: root
    required property var ctl
    property alias text: input.text
    signal focusRestore()
    readonly property bool focused: input.activeFocus
    function focusField() { input.forceActiveFocus(); input.selectAll(); }
    function clear() { input.text = ""; ctl.clearSearch(); }

    Connections {
        target: root.ctl
        function onSearchChanged() { if (root.ctl.searchText === "" && input.text !== "") input.text = ""; }
    }
    height: 32
    width: input.activeFocus || input.text.length > 0 ? 300 : 210
    Behavior on width { Anim {} }
    radius: Theme.radius.md
    color: Theme.color.surface2
    border.width: 1
    border.color: input.activeFocus ? Theme.color.accent : (hov.hovered ? Theme.color.textFaint : Theme.color.border)
    Behavior on border.color { HoverColor { entering: input.activeFocus || hov.hovered } }
    HoverHandler { id: hov }

    Icon {
        id: searchIcon
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        name: "search"
        size: 15
        strokeWidth: 1.8
        visible: !root.ctl.model.searching
        color: input.activeFocus ? Theme.color.text : Theme.color.textFaint
    }
    Rectangle {
        id: spinner
        visible: root.ctl.model.searching
        x: searchIcon.x + (searchIcon.size - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 7; height: 7
        radius: width / 2
        color: Theme.color.accent
        SequentialAnimation on opacity {
            running: spinner.visible
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.25; duration: Theme.anim.slow; easing.type: Easing.InOutQuad }
            NumberAnimation { from: 0.25; to: 1; duration: Theme.anim.slow; easing.type: Easing.InOutQuad }
        }
    }
    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 34
        anchors.rightMargin: 34
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.color.text
        font.family: Theme.font.family
        font.pixelSize: Theme.font.md
        selectionColor: Theme.color.accent
        selectedTextColor: Theme.color.accentText
        clip: true
        selectByMouse: true
        onTextChanged: root.ctl.setSearch(text)
        Keys.onEscapePressed: { root.clear(); root.focusRestore(); }
        Keys.onReturnPressed: { if (text.trim().length) root.ctl.runRecursiveSearch(); root.focusRestore(); }
        Keys.onEnterPressed: { if (text.trim().length) root.ctl.runRecursiveSearch(); root.focusRestore(); }
        Keys.onDownPressed: root.focusRestore()
        StyledText {
            visible: input.text.length === 0
            anchors.fill: parent
            text: "Search"
            color: Theme.color.textFaint
        }
    }
    IconButton {
        visible: input.text.length > 0
        icon: "close"
        iconSize: 13
        size: 24
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.color.textDim
        onClicked: { root.ctl.cancelSearchRun(); root.clear(); root.focusRestore(); }
    }

    Rectangle {
        id: sub
        visible: opacity > 0.01 && input.text.trim().length > 0 && !root.ctl.recursiveSearch && !root.ctl.isTrash
        opacity: input.activeFocus ? 1 : 0
        Behavior on opacity { Anim { duration: Theme.anim.fast } }
        y: parent.height + 6
        width: parent.width
        height: 38
        radius: Theme.radius.md
        color: Theme.color.surface
        border.width: 1
        border.color: Theme.color.border
        z: 50
        Rectangle {
            x: 5; y: 5
            width: parent.width - 10
            height: 28
            radius: Theme.radius.sm
            color: Theme.color.hover
            opacity: subMouse.containsMouse ? 1 : 0
        }
        Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "folder"; size: 15; strokeWidth: 1.8; color: Theme.color.textDim }
        StyledText {
            x: 40
            width: parent.width - 52
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: "Search subfolders for “" + input.text.trim() + "”"
        }
        MouseArea {
            id: subMouse
            anchors.fill: parent
            hoverEnabled: true
            onPressed: m => m.accepted = true
            onClicked: { root.ctl.runRecursiveSearch(); root.focusRestore(); }
        }
    }
}
