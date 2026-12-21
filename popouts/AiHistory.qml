import QtQuick
import qs.theme
import qs.services
import qs.components

// Earlier chats: search, reopen, rename, delete.
Item {
    id: root
    property string renaming: ""
    property string confirming: ""
    Timer { id: forget; interval: 3000; onTriggered: root.confirming = "" }
    onVisibleChanged: { renaming = ""; confirming = ""; if (visible) { find.text = ""; Ai.found = null; find.forceActiveFocus(); } }

    function day(t) {
        const d = new Date(t * 1000), now = new Date();
        const days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000);
        return days <= 0 ? "Today" : days === 1 ? "Yesterday" : days < 7 ? "This week" : "Earlier";
    }
    readonly property var shown: Ai.chats.filter(c => !find.text.trim() || (Ai.found !== null && Ai.found.indexOf(c.id) >= 0))
        .map(c => ({ cid: c.id, title: c.title, updated: c.updated, group: day(c.updated) }))

    Rectangle {
        id: searchBox
        width: parent.width
        height: 36
        radius: Theme.radius.md
        color: Theme.color.surface2
        border.width: 1
        border.color: find.activeFocus ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
        Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 15; color: Theme.color.textFaint }
        TextInput {
            id: find
            x: 35
            width: parent.width - 46
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.color.text
            font.family: Theme.font.family
            font.pixelSize: Theme.font.md
            clip: true
            onTextChanged: wait.restart()
            Keys.onEscapePressed: { if (text) text = ""; else Ai.view = "chat"; }
            StyledText { visible: !find.text; anchors.verticalCenter: parent.verticalCenter; text: "Search your chats"; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm }
        }
        Timer { id: wait; interval: 200; onTriggered: Ai.search(find.text) }
    }

    StyledText {
        visible: root.shown.length === 0
        anchors.centerIn: parent
        text: find.text ? "No chat mentions that" : "Your chats will show up here"
        color: Theme.color.textFaint
    }

    ListView {
        id: lv
        SmoothWheel { view: lv }
        anchors.top: searchBox.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: root.shown
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            readonly property bool current: modelData.cid === Ai.chatId
            width: ListView.view.width
            StyledText {
                visible: entry.index === 0 || root.shown[entry.index - 1]?.group !== entry.modelData.group
                height: 28
                leftPadding: 8
                verticalAlignment: Text.AlignBottom
                bottomPadding: 4
                text: entry.modelData.group
                font.pixelSize: Theme.font.xs
                font.weight: Font.DemiBold
                color: Theme.color.textFaint
            }
            Rectangle {
                width: parent.width
                height: 42
                radius: Theme.radius.md
                color: entry.current ? Theme.color.accentSoft : rowHover.hovered ? Theme.color.surface3 : "transparent"
                HoverHandler { id: rowHover }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ai.openChat(entry.modelData.cid) }
                StyledText {
                    visible: root.renaming !== entry.modelData.cid
                    x: 12
                    width: parent.width - 24 - (tools.visible ? tools.width : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.title
                    elide: Text.ElideRight
                }
                Loader {
                    active: root.renaming === entry.modelData.cid
                    x: 12
                    width: parent.width - 24
                    anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: TextInput {
                        text: entry.modelData.title
                        color: Theme.color.text
                        font.family: Theme.font.family
                        font.pixelSize: Theme.font.md
                        selectByMouse: true
                        clip: true
                        Component.onCompleted: { forceActiveFocus(); selectAll(); }
                        onAccepted: { Ai.rename(entry.modelData.cid, text); root.renaming = ""; }
                        Keys.onEscapePressed: root.renaming = ""
                    }
                }
                Row {
                    id: tools
                    visible: (rowHover.hovered || root.confirming === entry.modelData.cid) && root.renaming !== entry.modelData.cid
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    IconButton { size: 28; icon: "edit"; iconSize: 13; color: Theme.color.textDim; tooltip: "Rename"; onClicked: root.renaming = entry.modelData.cid }
                    IconButton {
                        size: 28; iconSize: 13
                        readonly property bool sure: root.confirming === entry.modelData.cid
                        icon: sure ? "check" : "trash"
                        color: sure ? Theme.color.danger : Theme.color.textDim
                        tooltip: sure ? "Click again to delete" : "Delete"
                        onClicked: {
                            if (!sure) { root.confirming = entry.modelData.cid; forget.restart(); return; }
                            root.confirming = "";
                            Ai.remove(entry.modelData.cid);
                        }
                    }
                }
            }
        }
    }
}
