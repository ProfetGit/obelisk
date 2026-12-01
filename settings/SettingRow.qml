import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// One line in a Group: title + optional explanation on the left, the control on the right.
// `below: true` puts the control under the text (for chip rows, swatches, lists).
Item {
    id: root
    property string title
    property string sub: ""
    property bool below: false
    property bool first: false
    default property alias control: slot.data

    Layout.fillWidth: true

    // Search result: scroll here and glow softly a couple of times.
    readonly property bool flashed: SettingsUi.flash !== "" && SettingsUi.flash === title
    onFlashedChanged: if (flashed) revealTimer.restart()
    Component.onCompleted: if (flashed) revealTimer.restart()
    Timer {
        id: revealTimer
        interval: 60
        onTriggered: { SettingsUi.reveal(root); glow.restart(); }
    }
    Rectangle {
        id: glowPlate
        anchors.fill: parent
        anchors.margins: 3
        radius: Theme.radius.md - 2
        color: Theme.color.accentSoft
        border.width: 1
        border.color: Qt.alpha(Theme.color.accent, 0.5)
        opacity: 0
    }
    SequentialAnimation {
        id: glow
        PauseAnimation { duration: 260 }
        NumberAnimation { target: glowPlate; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: glowPlate; property: "opacity"; to: 0.35; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { target: glowPlate; property: "opacity"; to: 1; duration: 420; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 700 }
        NumberAnimation { target: glowPlate; property: "opacity"; to: 0; duration: 900; easing.type: Easing.InOutSine }
        ScriptAction { script: if (SettingsUi.flash === root.title) SettingsUi.flash = "" }
    }

    implicitHeight: Math.max(52, (below ? text.implicitHeight + 10 + slot.childrenRect.height : Math.max(text.implicitHeight, slot.childrenRect.height)) + 26)

    Rectangle {
        visible: root.y > 0 && !root.first
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 1
        color: Theme.color.border
        opacity: 0.6
    }

    ColumnLayout {
        id: text
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.right: root.below ? parent.right : slot.left
        anchors.rightMargin: 16
        anchors.top: root.below ? parent.top : undefined
        anchors.topMargin: root.below ? 13 : 0
        anchors.verticalCenter: root.below ? undefined : parent.verticalCenter
        spacing: 2
        StyledText {
            text: root.title
            font.pixelSize: Theme.font.md
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        StyledText {
            visible: root.sub !== ""
            text: root.sub
            font.pixelSize: Theme.font.xs + 1
            color: Theme.color.textDim
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    Item {
        id: slot
        width: root.below ? parent.width - 32 : childrenRect.width
        height: childrenRect.height
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.top: root.below ? text.bottom : undefined
        anchors.topMargin: root.below ? 10 : 0
        anchors.verticalCenter: root.below ? undefined : parent.verticalCenter
    }
}
