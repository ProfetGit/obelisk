import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.theme
import qs.services
import qs.components

// One notification. In a pop-up it times out (paused while hovered) and can be
// swiped right to dismiss; in the history list it is compact and stays.
Item {
    id: root
    property var n: null                 // Notification, or null for the gaming summary
    property bool compact: false         // history list
    property bool timed: !compact
    property string summaryText: ""      // used when n is null
    signal expired()

    readonly property bool critical: n?.urgency === NotificationUrgency.Critical
    readonly property var buttons: (n?.actions ?? []).filter(a => a.identifier !== "default" && a.text)
    readonly property int timeout: critical ? 0 : (n && n.expireTimeout > 0 ? Math.max(3000, n.expireTimeout) : 6500)
    readonly property bool hovered: hover.hovered || reply.activeFocus
    readonly property bool replying: reply.focus
    readonly property string kind: Notifs.kindOf(n)
    readonly property string app: n?.appName || "this app"
    readonly property bool silenced: n !== null && Notifs.isSilencedApp(n.appName)
    signal menuRequested(point at)

    // Short confirmation in the header after the sound button is clicked.
    property string flashText: ""
    Timer { id: flashTimer; interval: 2200; onTriggered: root.flashText = "" }
    function flash(t) { flashText = t; flashTimer.restart(); }

    implicitHeight: card.height
    height: implicitHeight

    // ---- life: countdown, paused on hover, restarted when the app updates it ----
    property real remaining: 1
    NumberAnimation on remaining {
        id: countdown
        running: root.timed && root.timeout > 0 && !root.hovered && !swipe.active
        from: root.remaining
        to: 0
        duration: root.timeout * root.remaining
        onFinished: if (root.remaining <= 0.001) root.expired()
    }
    Connections {
        target: root.n
        // The app updated this notification (same id): give it a fresh timer.
        function onSummaryChanged() { root.remaining = 1; countdown.restart(); }
        function onBodyChanged() { root.remaining = 1; countdown.restart(); }
    }

    HoverHandler { id: hover }

    // ---- swipe right to dismiss ----
    DragHandler {
        id: swipe
        target: null
        xAxis.enabled: !root.compact
        yAxis.enabled: false
        onActiveChanged: {
            if (active) return;
            if (card.x > 110 || centroid.velocity.x > 900) gone.start();
            else back.start();
        }
        onTranslationChanged: if (active) card.x = Math.max(0, translation.x)
    }
    NumberAnimation { id: back; target: card; property: "x"; to: 0; duration: Theme.anim.med; easing.type: Easing.OutCubic }
    SequentialAnimation {
        id: gone
        ParallelAnimation {
            NumberAnimation { target: card; property: "x"; to: root.width + 30; duration: Theme.anim.med; easing.type: Easing.InCubic }
            NumberAnimation { target: card; property: "opacity"; to: 0; duration: Theme.anim.med }
        }
        ScriptAction { script: { if (root.n) root.n.dismiss(); else root.expired(); } }
    }

    // Pop-up shadow, drawn once on its own and moved along with the card.
    Rectangle {
        visible: !root.compact
        x: card.x
        width: card.width
        height: card.height
        radius: card.radius
        color: Theme.color.surface
        opacity: card.opacity
        layer.enabled: visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.5)
            shadowBlur: 0.6
            shadowVerticalOffset: 4
            autoPaddingEnabled: true
        }
    }

    Rectangle {
        id: card
        width: root.width
        height: content.implicitHeight + (root.compact ? 20 : 28)
        radius: root.compact ? Theme.radius.md : Theme.radius.lg
        color: root.compact ? (root.hovered ? Theme.color.surface3 : Theme.color.surface2) : Theme.color.surface
        border.width: 1
        border.color: root.critical ? Qt.alpha(Theme.color.danger, 0.6) : Theme.color.border
        opacity: 1 - Math.min(0.6, x / (root.width * 1.4))
        Behavior on color { HoverColor { entering: root.hovered } }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: m => {
                if (!root.n) { root.expired(); return; }
                if (m.button === Qt.RightButton) { root.menuRequested(mapToItem(null, m.x, m.y)); return; }
                if (m.button === Qt.MiddleButton) root.n.dismiss();
                else Notifs.activate(root.n);
            }
        }

        Column {
            id: content
            x: root.compact ? 12 : 16
            y: root.compact ? 10 : 14
            width: parent.width - x * 2
            spacing: root.compact ? 4 : 8

            // Header: app icon, app name, time, close.
            Item {
                width: parent.width
                height: 18
                Item {
                    id: appIco
                    width: 16
                    height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    Image {
                        id: appImage
                        anchors.fill: parent
                        sourceSize: Qt.size(32, 32)
                        source: root.n ? Notifs.iconFor(root.n) : Quickshell.iconPath("input-gaming", "dialog-information")
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: appImage.status !== Image.Ready
                        radius: 5
                        color: Theme.color.accentSoft
                        StyledText {
                            anchors.centerIn: parent
                            text: (root.n?.appName || "N").charAt(0).toUpperCase()
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: Theme.color.accent
                        }
                    }
                }
                StyledText {
                    anchors.left: appIco.right
                    anchors.leftMargin: 7
                    anchors.right: when.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.flashText || (root.n ? (root.n.appName || "Notification") : "While you were playing")
                    color: root.flashText ? Theme.color.accent : Theme.color.textDim
                    Behavior on color { CAnim {} }
                    font.pixelSize: Theme.font.xs
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                StyledText {
                    id: when
                    anchors.right: muteBtn.left
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.n ? Notifs.ago(root.n) : ""
                    opacity: root.hovered ? 0 : 1
                    Behavior on opacity { HoverAnim { entering: root.hovered } }
                    font.pixelSize: Theme.font.xs
                    color: Theme.color.textFaint
                }
                // One click: this app's notifications stop (or start) making a sound.
                IconButton {
                    id: muteBtn
                    visible: root.n !== null
                    anchors.right: closeBtn.left
                    anchors.verticalCenter: parent.verticalCenter
                    size: 22
                    icon: root.silenced ? "volMute" : "volHigh"
                    iconSize: 12
                    color: root.silenced ? Theme.color.accent : Theme.color.textDim
                    tooltip: root.silenced ? "Turn sound back on for " + root.app : "No sound from " + root.app
                    opacity: root.hovered || root.silenced ? 1 : 0
                    Behavior on opacity { HoverAnim { entering: root.hovered } }
                    onClicked: {
                        const off = !root.silenced;
                        Notifs.setSilencedApp(root.n.appName, off);
                        root.flash(off ? "Sound off for " + root.app : "Sound back on for " + root.app);
                    }
                }
                IconButton {
                    id: closeBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.rightMargin: -6
                    size: 22
                    icon: "close"
                    iconSize: 12
                    color: Theme.color.textDim
                    tooltip: "Dismiss"
                    opacity: root.hovered ? 1 : 0
                    Behavior on opacity { HoverAnim { entering: root.hovered } }
                    onClicked: { if (root.n) root.n.dismiss(); else root.expired(); }
                }
            }

            // Body: optional picture, title, text.
            Row {
                width: parent.width
                spacing: 12
                ClippingRectangle {
                    id: pic
                    visible: (root.n?.image ?? "") !== ""
                    width: root.compact ? 36 : 48
                    height: width
                    radius: Theme.radius.sm
                    color: Theme.color.surface3
                    Image {
                        anchors.fill: parent
                        source: root.n?.image ?? ""
                        sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                Column {
                    width: parent.width - (pic.visible ? pic.width + 12 : 0)
                    spacing: 2
                    StyledText {
                        width: parent.width
                        text: root.n ? root.n.summary : root.summaryText
                        font.weight: Font.Medium
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    StyledText {
                        width: parent.width
                        visible: text !== ""
                        text: root.n?.body ?? ""
                        textFormat: Text.StyledText
                        color: Theme.color.textDim
                        font.pixelSize: Theme.font.sm
                        wrapMode: Text.Wrap
                        maximumLineCount: root.compact ? 1 : 4
                        elide: Text.ElideRight
                        linkColor: Theme.color.accent
                        onLinkActivated: link => Qt.openUrlExternally(link)
                    }
                }
            }

            // Progress (apps that send a 0-100 "value").
            Rectangle {
                readonly property var v: root.n?.hints?.value
                visible: v !== undefined && v !== null
                width: parent.width
                height: 6
                radius: 3
                color: Theme.color.surface3
                Rectangle {
                    height: parent.height
                    radius: 3
                    width: parent.width * Math.max(0, Math.min(100, parent.v ?? 0)) / 100
                    color: Theme.color.accent
                    Behavior on width { Anim {} }
                }
            }

            // Quick reply (chat apps that support it).
            Rectangle {
                visible: (root.n?.hasInlineReply ?? false) && !root.compact
                width: parent.width
                height: 34
                radius: Theme.radius.sm
                color: Theme.color.surface2
                border.width: 1
                border.color: reply.activeFocus ? Qt.alpha(Theme.color.accent, 0.6) : Theme.color.border
                Behavior on border.color { CAnim {} }
                TextInput {
                    id: reply
                    x: 10
                    width: parent.width - 48
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.color.text
                    font.family: Theme.font.family
                    font.pixelSize: Theme.font.sm
                    clip: true
                    onAccepted: send()
                    function send() {
                        if (!text.trim() || !root.n) return;
                        root.n.sendInlineReply(text);
                        text = "";
                        focus = false;
                    }
                    Keys.onEscapePressed: { text = ""; focus = false; }
                    StyledText {
                        visible: !reply.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.n?.inlineReplyPlaceholder || "Reply…"
                        color: Theme.color.textFaint
                        font.pixelSize: Theme.font.sm
                    }
                }
                IconButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    size: 26
                    icon: "send"
                    iconSize: 14
                    tooltip: "Send"
                    color: reply.text ? Theme.color.accent : Theme.color.textFaint
                    onClicked: reply.send()
                }
            }

            // Action buttons.
            Flow {
                width: parent.width
                spacing: 6
                visible: root.buttons.length > 0 && !root.compact
                Repeater {
                    model: root.buttons
                    Rectangle {
                        required property var modelData
                        height: 30
                        width: Math.min(content.width, btnText.implicitWidth + 24)
                        radius: Theme.radius.sm
                        color: btnMouse.containsMouse ? Theme.color.hover : Theme.color.surface2
                        border.width: 1
                        border.color: Theme.color.border
                        Behavior on color { HoverColor { entering: btnMouse.containsMouse } }
                        StyledText {
                            id: btnText
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 16)
                            text: modelData.text
                            font.pixelSize: Theme.font.sm
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: btnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData.invoke()
                        }
                    }
                }
            }
        }

        // Time left: a hairline that shrinks along the bottom edge.
        Rectangle {
            visible: root.timed && root.timeout > 0
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.leftMargin: Theme.radius.lg
            anchors.bottomMargin: 1
            height: 2
            radius: 1
            width: (parent.width - Theme.radius.lg * 2) * root.remaining
            color: Qt.alpha(Theme.color.accent, 0.6)
            opacity: root.hovered ? 0.35 : 1
            Behavior on opacity { HoverAnim { entering: root.hovered } }
        }
    }
}
