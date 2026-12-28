import QtQuick
import qs.theme
import qs.services
import qs.components

// Everything the assistant remembers: read it, change it, add to it, throw it away.
Flickable {
    id: root
    contentHeight: page.implicitHeight + 12
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    SmoothWheel { view: root }

    property string editing: ""
    property bool sure: false
    property var unticked: ({})
    Timer { id: unsure; interval: 3500; onTriggered: root.sure = false }
    onVisibleChanged: { editing = ""; sure = false; }
    Connections { target: Ai; function onSuggestionsChanged() { root.unticked = ({}); } }

    readonly property var groups: [
        { kind: "about", name: "About you" },
        { kind: "preference", name: "How you like things" },
        { kind: "fix", name: "Fixes for this computer" }
    ]

    Column {
        id: page
        width: root.width
        spacing: 18

        Column {
            width: parent.width
            spacing: 10
            Item {
                width: parent.width
                height: 26
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Remember things about me"; font.weight: Font.DemiBold }
                Switch { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: Config.settings.aiMemory; onToggled: c => SettingsUi.set("aiMemory", c) }
            }
            Item {
                visible: Config.settings.aiMemory
                width: parent.width
                height: 26
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Learn from the chat that's open" }
                Switch { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: !Ai.chatForget; onToggled: c => Ai.learnChat(c) }
            }
            StyledText {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.font.sm
                color: Theme.color.textDim
                text: Config.settings.aiMemory
                      ? "Notes are kept on this computer and sent along with your chats. Say “remember…” or “forget…” any time. Chats with Local can read them but never add to them."
                      : "Memory is off: nothing is read or saved. Your notes are kept for when you switch it back on."
            }
        }

        // add one yourself
        Rectangle {
            width: parent.width
            height: 38
            radius: Theme.radius.md
            color: Theme.color.surface2
            border.width: 1
            border.color: add.activeFocus ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
            Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; name: "plus"; size: 14; color: Theme.color.textFaint }
            TextInput {
                id: add
                x: 35
                width: parent.width - 46
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.color.text
                font.family: Theme.font.family
                font.pixelSize: Theme.font.md
                maximumLength: 300
                clip: true
                onAccepted: { if (text.trim()) { Ai.noteAdd(text); text = ""; } }
                Keys.onEscapePressed: { if (text) text = ""; else Ai.view = "chat"; }
                StyledText { visible: !add.text; anchors.verticalCenter: parent.verticalCenter; text: "Add a note yourself, then press Enter"; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm }
            }
        }

        StyledText {
            visible: Ai.memory.length === 0
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Nothing remembered yet"
            color: Theme.color.textFaint
        }

        Repeater {
            model: root.groups
            Column {
                id: group
                required property var modelData
                readonly property var notes: Ai.memory.filter(n => n.kind === modelData.kind)
                visible: notes.length > 0
                width: page.width
                spacing: 6
                StyledText { leftPadding: 4; text: group.modelData.name; font.pixelSize: Theme.font.xs; font.weight: Font.DemiBold; color: Theme.color.textFaint }
                Repeater {
                    model: group.notes
                    Rectangle {
                        id: note
                        required property var modelData
                        readonly property bool open: root.editing === modelData.id
                        width: group.width
                        height: (open ? field.contentHeight : words.implicitHeight) + 20
                        radius: Theme.radius.md
                        color: Theme.color.surface2
                        border.width: 1
                        border.color: open ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
                        HoverHandler { id: over }
                        StyledText {
                            id: words
                            visible: !note.open
                            x: 12
                            y: 10
                            width: parent.width - 78
                            text: note.modelData.text
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            lineHeight: 1.2
                        }
                        TextEdit {
                            id: field
                            visible: note.open
                            x: 12
                            y: 10
                            width: parent.width - 78
                            textFormat: TextEdit.PlainText
                            wrapMode: TextEdit.Wrap
                            color: Theme.color.text
                            font.family: Theme.font.family
                            font.pixelSize: Theme.font.md
                            onVisibleChanged: if (visible) { text = note.modelData.text; forceActiveFocus(); cursorPosition = length; }
                            function done() { Ai.noteEdit(note.modelData.id, text); root.editing = ""; }
                            Keys.onReturnPressed: done()
                            Keys.onEscapePressed: root.editing = ""
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            y: 6
                            opacity: over.hovered || note.open ? 1 : 0.35
                            IconButton { size: 28; iconSize: 13; color: Theme.color.textDim; icon: note.open ? "check" : "edit"; tooltip: note.open ? "Save" : "Change"; onClicked: note.open ? field.done() : root.editing = note.modelData.id }
                            IconButton { size: 28; iconSize: 13; color: Theme.color.textDim; icon: "trash"; tooltip: "Forget this"; onClicked: Ai.noteRemove(note.modelData.id) }
                        }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.color.border }

        // look back through old chats
        Column {
            width: parent.width
            spacing: 8
            Chip {
                label: Ai.reviewing ? "Looking through your chats…" : "Suggest notes from past chats"
                icon: "history"
                onClicked: if (!Ai.reviewing) Ai.review()
            }
            StyledText {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.font.xs
                color: Theme.color.textFaint
                text: Ai.reviewNote || "Sends what you typed in earlier chats to Claude once (uses a little of your limit). Private chats are left out. Nothing is saved until you choose."
            }
            Repeater {
                model: Ai.suggestions
                Rectangle {
                    id: idea
                    required property var modelData
                    required property int index
                    readonly property bool on: !root.unticked[index]
                    width: page.width
                    height: ideaText.implicitHeight + 20
                    radius: Theme.radius.md
                    color: on ? Theme.color.accentSoft : Theme.color.surface2
                    border.width: 1
                    border.color: on ? Qt.alpha(Theme.color.accent, 0.45) : Theme.color.border
                    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: idea.on ? "check" : "plus"; size: 15; color: idea.on ? Theme.color.accent : Theme.color.textFaint }
                    StyledText { id: ideaText; x: 38; y: 10; width: parent.width - 50; text: idea.modelData.text; textFormat: Text.PlainText; wrapMode: Text.Wrap }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { const u = Object.assign({}, root.unticked); u[idea.index] = idea.on; root.unticked = u; }
                    }
                }
            }
            Row {
                visible: Ai.suggestions.length > 0
                anchors.right: parent.right
                spacing: 8
                Chip { label: "None of these"; onClicked: Ai.suggestions = [] }
                Chip {
                    label: "Remember the ticked ones"
                    icon: "check"
                    on: true
                    onClicked: Ai.keep(Ai.suggestions.filter((s, i) => !root.unticked[i]))
                }
            }
        }

        Chip {
            visible: Ai.memory.length > 0
            label: root.sure ? "Click again to forget everything" : "Forget everything"
            icon: "trash"
            on: root.sure
            onClicked: {
                if (!root.sure) { root.sure = true; unsure.restart(); return; }
                root.sure = false;
                Ai.noteClear();
            }
        }
    }
}
