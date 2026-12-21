import QtQuick
import ObeliskFiles

Item {
    id: row
    required property var host
    required property int index
    required property string name
    required property string path
    required property string iconName
    required property string thumb
    required property bool thumbable
    required property bool isDir
    required property bool selected
    required property bool cut
    required property bool hidden
    required property string sizeText
    required property string modifiedText
    required property string typeText
    required property string subtitle

    readonly property bool hovered: host.hoverRow === index
    readonly property bool dropTarget: host.dropRow === index
    readonly property bool current: host.cur === index && host.showCur
    readonly property bool renaming: host.renameRow >= 0 && host.renameRow === index

    width: ListView.view ? ListView.view.width : 400
    height: host.rowH

    Rectangle {
        x: 6
        y: 1
        width: parent.width - 12
        height: parent.height - 2
        radius: Theme.radius.sm
        color: row.selected ? Theme.color.accentSoft : Theme.color.hover
        opacity: row.selected ? 1 : (row.hovered || row.dropTarget ? 0.55 : 0)
        border.width: row.selected || row.dropTarget || row.current ? 1 : 0
        border.color: row.selected || row.dropTarget ? Theme.color.accent : Theme.color.textFaint
        Behavior on opacity { SnapAnim { entering: row.selected || row.hovered } }
        Behavior on color { CAnim { duration: Theme.anim.fast } }
    }

    FileIcon {
        x: 18
        anchors.verticalCenter: parent.verticalCenter
        size: host.listIconSz
        iconName: row.iconName
        dim: row.cut || row.hidden
    }
    StyledText {
        visible: !row.renaming
        x: 50
        width: Config.nameColW - 50 - 8
        height: parent.height
        elide: Text.ElideRight
        text: row.name
        opacity: row.cut ? 0.5 : 1
        color: row.hidden ? Theme.color.textFaint : Theme.color.text
        Text {
            readonly property real room: Config.nameColW - 50 - 16 - parent.contentWidth - 14
            visible: row.subtitle !== "" && !parent.truncated && room > 50
            width: Math.max(0, room)
            elide: Text.ElideLeft
            anchors.left: parent.left
            anchors.leftMargin: parent.contentWidth + 12
            anchors.verticalCenter: parent.verticalCenter
            text: row.subtitle
            color: Theme.color.textFaint
            font.family: Theme.font.family
            font.pixelSize: Theme.font.sm
        }
    }
    Loader {
        active: row.renaming
        x: 46
        y: 3
        width: Config.nameColW - 54
        height: parent.height - 6
        sourceComponent: Rectangle {
            radius: Theme.radius.sm
            color: Theme.color.surface3
            border.width: 1
            border.color: Theme.color.accent
            TextInput {
                id: ed
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                text: row.name
                color: Theme.color.text
                font.family: Theme.font.family
                font.pixelSize: Theme.font.md
                selectionColor: Theme.color.accent
                selectedTextColor: Theme.color.accentText
                selectByMouse: true
                clip: true
                property bool done: false
                Component.onCompleted: {
                    forceActiveFocus();
                    select(0, row.host.ctl.stemLength(text));
                }
                Keys.onReturnPressed: { done = true; row.host.commitRename(row.index, text); }
                Keys.onEnterPressed: { done = true; row.host.commitRename(row.index, text); }
                Keys.onEscapePressed: { done = true; row.host.cancelRename(); }
                onActiveFocusChanged: if (!activeFocus && !done) { done = true; row.host.commitRename(row.index, text); }
            }
        }
    }
    StyledText {
        x: Config.nameColW
        width: Config.sizeColW - 12
        height: parent.height
        horizontalAlignment: Text.AlignRight
        text: row.sizeText
        color: Theme.color.textDim
        font.pixelSize: Theme.font.sm
    }
    StyledText {
        x: Config.nameColW + Config.sizeColW + 12
        width: Config.modifiedColW - 12
        height: parent.height
        elide: Text.ElideRight
        text: row.modifiedText
        color: Theme.color.textDim
        font.pixelSize: Theme.font.sm
    }
    StyledText {
        x: Config.nameColW + Config.sizeColW + Config.modifiedColW + 12
        width: Math.max(60, parent.width - x - 20)
        height: parent.height
        elide: Text.ElideRight
        text: row.typeText
        color: Theme.color.textDim
        font.pixelSize: Theme.font.sm
    }
}
