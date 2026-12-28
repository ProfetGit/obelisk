import QtQuick
import qs.theme
import qs.services
import qs.components

// How the assistant answers and how the panel looks.
Flickable {
    id: root
    property bool sure: false
    onVisibleChanged: sure = false
    contentHeight: page.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    SmoothWheel { view: root }

    Column {
        id: page
        width: root.width
        spacing: 18

        Column {
            width: parent.width
            spacing: 8
            StyledText { text: "How long should answers be?"; font.weight: Font.DemiBold }
            Row {
                spacing: 6
                Repeater {
                    model: [["short", "Short"], ["normal", "Normal"], ["long", "Detailed"]]
                    Chip { required property var modelData; label: modelData[1]; on: Config.settings.aiLength === modelData[0]; onClicked: SettingsUi.set("aiLength", modelData[0]) }
                }
            }
        }
        Column {
            width: parent.width
            spacing: 8
            StyledText { text: "Voice for reading aloud"; font.weight: Font.DemiBold }
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [["af_heart", "Heart"], ["af_bella", "Bella"], ["af_nicole", "Nicole"], ["af_sarah", "Sarah"], ["af_sky", "Sky"], ["bf_emma", "Emma (British)"], ["am_adam", "Adam"], ["am_michael", "Michael"]]
                    Chip { required property var modelData; label: modelData[1]; on: Config.settings.aiVoice === modelData[0]; onClicked: { SettingsUi.set("aiVoice", modelData[0]); Ai.speak("Hello, this is how I sound."); } }
                }
            }
            StyledText { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.font.sm; color: Theme.color.textDim; text: "Heart is the voice the Stream Deck assistant uses. Pick one to hear it." }
        }
        Column {
            width: parent.width
            spacing: 8
            StyledText { text: "Text size"; font.weight: Font.DemiBold }
            Row {
                spacing: 6
                Repeater {
                    model: [[14, "Normal"], [16, "Large"], [18, "Larger"]]
                    Chip { required property var modelData; label: modelData[1]; on: Config.settings.aiTextSize === modelData[0]; onClicked: SettingsUi.set("aiTextSize", modelData[0]) }
                }
            }
        }
        Column {
            width: parent.width
            spacing: 8
            StyledText { text: "About you"; font.weight: Font.DemiBold }
            StyledText { width: parent.width; wrapMode: Text.WordWrap; text: "Anything the assistant should always keep in mind: your name, how you like answers, what you use this computer for."; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
            Rectangle {
                width: parent.width
                height: Math.max(90, about.implicitHeight + 20)
                radius: Theme.radius.md
                color: Theme.color.surface2
                border.width: 1
                border.color: about.activeFocus ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
                MouseArea { anchors.fill: parent; onClicked: about.forceActiveFocus() }
                TextEdit {
                    id: about
                    x: 10
                    y: 10
                    width: parent.width - 20
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    color: Theme.color.text
                    font.family: Theme.font.family
                    font.pixelSize: Theme.font.md
                    Component.onCompleted: text = Config.settings.aiAbout
                    onTextChanged: if (activeFocus) store.restart()
                    Keys.onEscapePressed: Ai.view = "chat"
                    StyledText { visible: !about.text; text: "For example: I'm not a programmer, explain things simply."; font.pixelSize: Theme.font.sm; color: Theme.color.textFaint; width: about.width; wrapMode: Text.WordWrap }
                }
                Timer { id: store; interval: 600; onTriggered: SettingsUi.set("aiAbout", about.text.slice(0, 2000)) }
            }
        }
        Item {
            width: parent.width
            height: 26
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Tell me when an answer is ready" }
            Switch { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: Config.settings.aiNotify; onToggled: c => SettingsUi.set("aiNotify", c) }
        }
        Item {
            width: parent.width
            height: 26
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Wide panel" }
            Switch { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: Config.settings.aiWide; onToggled: c => SettingsUi.set("aiWide", c) }
        }
        Rectangle {
            width: parent.width
            height: access.implicitHeight + 24
            radius: Theme.radius.lg
            color: Config.settings.aiFullAccess ? Qt.alpha(Theme.color.danger, 0.12) : Theme.color.surface2
            border.width: 1
            border.color: Config.settings.aiFullAccess || root.sure ? Qt.alpha(Theme.color.danger, 0.6) : Theme.color.border
            Column {
                id: access
                x: 12
                y: 12
                width: parent.width - 24
                spacing: 8
                Item {
                    width: parent.width
                    height: 26
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Full access, never ask me"; font.weight: Font.DemiBold }
                    Switch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.settings.aiFullAccess
                        onToggled: c => {
                            if (!c) { root.sure = false; SettingsUi.set("aiFullAccess", false); }
                            else root.sure = true;
                        }
                    }
                }
                StyledText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.font.sm
                    color: Theme.color.textDim
                    text: "The assistant runs commands and changes files without any Allow button. A mistake can delete your files or break the system, and text hidden in a web page, file or screenshot could trick it into doing harm. Admin (password) commands still don't run."
                }
                Row {
                    visible: root.sure && !Config.settings.aiFullAccess
                    anchors.right: parent.right
                    spacing: 8
                    Chip { label: "Cancel"; onClicked: root.sure = false }
                    Chip { label: "I understand, turn it on"; icon: "warning"; onClicked: { root.sure = false; SettingsUi.set("aiFullAccess", true); } }
                }
            }
        }
        Chip { label: "Save this chat as a document"; icon: "copy"; onClicked: Ai.exportChat() }
        Rectangle { width: parent.width; height: 1; color: Theme.color.border }
        StyledText {
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.font.sm
            color: Theme.color.textDim
            text: "Meta+Z opens the panel · Meta+Shift+Z asks about part of the screen · Meta+X asks about highlighted text.\n\nClaude, Codex and Antigravity get your messages over the internet. Local stays on this computer. Voice typing is turned into text on this computer (English) and only listens between your two clicks on the microphone."
        }
    }
}
