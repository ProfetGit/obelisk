import QtQuick
import qs.theme
import qs.services
import qs.components

// Everything the assistant ran, opened, clicked or changed, newest first.
Item {
    id: root
    property bool changesOnly: false
    property string opened: ""
    property bool sure: false
    Timer { id: unsure; interval: 3500; onTriggered: root.sure = false }
    onVisibleChanged: { opened = ""; sure = false; }

    readonly property var shown: Ai.activity.filter(a => !changesOnly || a.files.length > 0 || a.canUndo || a.undone)
    function day(t) {
        const d = new Date(t * 1000), now = new Date();
        const days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000);
        return days <= 0 ? "Today" : days === 1 ? "Yesterday" : Qt.formatDate(d, "d MMMM");
    }
    readonly property var how: ({ auto: "Ran on its own", full: "Full access", allowed: "You allowed it", chat: "Allowed for this chat",
                                  asked: "Waiting for you", denied: "You said no", refused: "Refused: needs admin" })
    function icon(tool) {
        if (tool.startsWith("mcp__claude-in-chrome")) return "open";
        return tool === "Bash" ? "chevronRight" : tool === "Edit" || tool === "Write" ? "edit" : tool.startsWith("Web") ? "search" : "search";
    }

    Row {
        id: filters
        spacing: 6
        Chip { label: "Everything"; on: !root.changesOnly; onClicked: root.changesOnly = false }
        Chip { label: "File changes"; on: root.changesOnly; onClicked: root.changesOnly = true }
    }
    Chip {
        visible: Ai.activity.length > 0
        anchors.right: parent.right
        label: root.sure ? "Click again" : "Clear"
        icon: "trash"
        on: root.sure
        onClicked: {
            if (!root.sure) { root.sure = true; unsure.restart(); return; }
            root.sure = false;
            Ai.clearLog();
        }
    }
    StyledText {
        id: hint
        anchors.top: filters.bottom
        anchors.topMargin: 8
        width: parent.width
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
        text: root.sure ? "Clearing also throws away the kept copies, so nothing here can be undone after."
                        : "File changes keep a copy for 30 days. Undo puts the old file back and moves the current one to the Trash. Browser actions and most programs can't be undone."
    }

    StyledText {
        visible: root.shown.length === 0
        anchors.centerIn: parent
        text: root.changesOnly ? "No file changes yet" : "Nothing done yet"
        color: Theme.color.textFaint
    }

    ListView {
        id: lv
        SmoothWheel { view: lv }
        anchors.top: hint.bottom
        anchors.topMargin: 6
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: root.shown
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            readonly property bool open: root.opened === modelData.id
            readonly property bool bad: modelData.status === "failed" || modelData.status === "refused" || modelData.status === "denied"
            width: ListView.view.width
            spacing: 6
            StyledText {
                visible: entry.index === 0 || root.day(root.shown[entry.index - 1]?.t ?? 0) !== root.day(entry.modelData.t)
                topPadding: 6
                leftPadding: 4
                text: root.day(entry.modelData.t)
                font.pixelSize: Theme.font.xs
                font.weight: Font.DemiBold
                color: Theme.color.textFaint
            }
            Rectangle {
                width: parent.width
                height: info.implicitHeight + 20
                radius: Theme.radius.md
                color: rowHover.hovered ? Theme.color.surface3 : Theme.color.surface2
                border.width: 1
                border.color: Theme.color.border
                HoverHandler { id: rowHover }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.opened = entry.open ? "" : entry.modelData.id }
                Icon { x: 11; y: 12; name: root.icon(entry.modelData.tool); size: 14; color: entry.bad ? Theme.color.danger : Theme.color.accent }
                Column {
                    id: info
                    x: 35
                    y: 10
                    width: parent.width - 45 - (back.visible ? back.width + 8 : 0)
                    spacing: 3
                    StyledText {
                        width: parent.width
                        text: entry.modelData.label
                        textFormat: Text.PlainText
                        wrapMode: entry.open ? Text.Wrap : Text.NoWrap
                        elide: Text.ElideRight
                        font.pixelSize: Theme.font.sm
                        font.weight: Font.Medium
                    }
                    StyledText {
                        width: parent.width
                        elide: Text.ElideRight
                        font.pixelSize: Theme.font.xs
                        color: Theme.color.textDim
                        text: Qt.formatTime(new Date(entry.modelData.t * 1000), "HH:mm") + "  ·  " + (root.how[entry.modelData.how] ?? entry.modelData.how)
                              + (entry.modelData.status === "failed" ? "  ·  failed" : entry.modelData.status === "stopped" ? "  ·  stopped" : "")
                              + (entry.modelData.undone ? "  ·  undone" : "")
                    }
                    TextEdit {
                        visible: entry.open && text !== ""
                        width: parent.width
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.WrapAnywhere
                        text: entry.modelData.detail + (entry.modelData.files.length ? "\n\nFiles:\n" + entry.modelData.files.join("\n") : "")
                        color: Theme.color.textDim
                        font.family: Theme.font.mono
                        font.pixelSize: Theme.font.xs
                    }
                    StyledText {
                        visible: entry.open && entry.modelData.why !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: entry.modelData.why
                        font.pixelSize: Theme.font.xs
                        color: Theme.color.textDim
                    }
                }
                Chip { id: back; visible: entry.modelData.canUndo; anchors.right: parent.right; anchors.rightMargin: 8; y: 11; label: "Undo"; icon: "undo"; onClicked: Ai.undo([entry.modelData.id]) }
            }
        }
    }
}
