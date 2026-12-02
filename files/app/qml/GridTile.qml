import QtQuick
import ObeliskFiles

Item {
    id: tile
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
    required property bool isLink

    readonly property bool hovered: host.hoverRow === index
    readonly property bool dropTarget: host.dropRow === index
    readonly property bool current: host.cur === index && host.showCur
    readonly property bool renaming: host.renameRow >= 0 && host.renameRow === index
    readonly property real iconPx: Config.iconSize

    width: host.cellW
    height: host.cellH

    Rectangle {
        x: 3
        y: 3
        width: parent.width - 6
        height: parent.height - 6
        radius: Theme.radius.md
        color: tile.selected ? Theme.color.accentSoft : Theme.color.hover
        opacity: tile.selected ? 1 : (tile.hovered || tile.dropTarget ? 0.55 : 0)
        border.width: tile.selected || tile.dropTarget || tile.current ? 1 : 0
        border.color: tile.selected || tile.dropTarget ? Theme.color.accent : Theme.color.textFaint
        Behavior on opacity { SnapAnim { entering: tile.selected || tile.hovered } }
        Behavior on color { CAnim { duration: Theme.anim.fast } }
    }

    FileIcon {
        x: (parent.width - size) / 2
        y: 10
        size: tile.iconPx
        iconName: tile.iconName
        thumb: tile.thumb
        dim: tile.cut || tile.hidden
    }
    Icon {
        visible: tile.isLink
        x: (parent.width + tile.iconPx) / 2 - 18
        y: 10 + tile.iconPx - 18
        name: "link"
        size: 12
        color: Theme.color.text
    }

    StyledText {
        visible: !tile.renaming
        x: 8
        y: 10 + tile.iconPx + 6
        width: parent.width - 16
        height: 34
        text: tile.name
        wrapMode: Text.WrapAnywhere
        maximumLineCount: 2
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignTop
        lineHeight: 1.0
        font.pixelSize: Theme.font.md
        color: tile.selected ? Theme.color.text : (tile.hidden ? Theme.color.textFaint : Theme.color.text)
        opacity: tile.cut ? 0.5 : 1
    }

    Loader {
        active: tile.renaming
        x: 4
        y: 10 + tile.iconPx + 3
        width: parent.width - 8
        height: 38
        sourceComponent: Rectangle {
            radius: Theme.radius.sm
            color: Theme.color.surface3
            border.width: 1
            border.color: Theme.color.accent
            TextEdit {
                id: ed
                anchors.fill: parent
                anchors.margins: 4
                text: tile.name
                color: Theme.color.text
                font.family: Theme.font.family
                font.pixelSize: Theme.font.md
                horizontalAlignment: TextEdit.AlignHCenter
                wrapMode: TextEdit.WrapAnywhere
                selectionColor: Theme.color.accent
                selectedTextColor: Theme.color.accentText
                selectByMouse: true
                property bool done: false
                Component.onCompleted: {
                    forceActiveFocus();
                    select(0, tile.host.ctl.stemLength(text));
                }
                Keys.onReturnPressed: { done = true; tile.host.commitRename(tile.index, text); }
                Keys.onEnterPressed: { done = true; tile.host.commitRename(tile.index, text); }
                Keys.onEscapePressed: { done = true; tile.host.cancelRename(); }
                onActiveFocusChanged: if (!activeFocus && !done) { done = true; tile.host.commitRename(tile.index, text); }
            }
        }
    }

    Component.onCompleted: if (thumbable && thumb === "") host.ctl.model.requestThumb(index)
    Component.onDestruction: if (thumbable && thumb === "") host.ctl.model.cancelThumb(index)
}
