import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.theme
import qs.services
import qs.components

// One app's notifications in the control center: a single card with the app on
// top and one row per notification.
Rectangle {
    id: group
    required property var modelData
    property bool expanded: false
    readonly property string app: modelData.app
    readonly property var items: modelData.items
    readonly property bool silenced: Notifs.isSilencedApp(app)
    readonly property bool hidden: Notifs.isMuted(app)

    height: column.implicitHeight + 8
    radius: Theme.radius.md + 2
    color: Theme.color.surface2
    border.width: 1
    border.color: Theme.color.border
    clip: true
    Behavior on height { Anim {} }

    HoverHandler { id: groupHover }

    function iconFor(n) {
        const i = n?.appIcon || n?.desktopEntry || "";
        if (i.startsWith("/")) return "file://" + i;
        if (i.startsWith("file:") || i.startsWith("image:")) return i;
        return i ? Quickshell.iconPath(i, true) : Quickshell.iconPath(group.app.toLowerCase(), true);
    }

    Column {
        id: column
        x: 4
        y: 4
        width: parent.width - 8

        Item {
            width: parent.width
            height: 30
            Item {
                id: badge
                x: 8
                width: 16
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                Image {
                    id: appImage
                    anchors.fill: parent
                    sourceSize: Qt.size(32, 32)
                    source: group.iconFor(group.items[0])
                }
                Rectangle {
                    anchors.fill: parent
                    visible: appImage.status !== Image.Ready
                    radius: 5
                    color: Theme.color.accentSoft
                    StyledText {
                        anchors.centerIn: parent
                        text: group.app.charAt(0).toUpperCase()
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.color.accent
                    }
                }
            }
            StyledText {
                anchors.left: badge.right
                anchors.leftMargin: 8
                anchors.right: tools.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: group.app
                elide: Text.ElideRight
                font.pixelSize: Theme.font.sm
                font.weight: Font.DemiBold
                color: Theme.color.textDim
            }
            Row {
                id: tools
                anchors.right: parent.right
                anchors.rightMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                opacity: groupHover.hovered ? 1 : 0
                Behavior on opacity { HoverAnim { entering: groupHover.hovered } }
                IconButton {
                    size: 24
                    icon: group.silenced ? "volMute" : "volHigh"
                    iconSize: 13
                    active: group.silenced
                    color: Theme.color.textDim
                    tooltip: group.silenced ? "Sounds from " + group.app + " are off (click to turn back on)" : "No sound from " + group.app
                    onClicked: Notifs.setSilencedApp(group.app, !group.silenced)
                }
                IconButton {
                    size: 24
                    icon: group.hidden ? "bellOff" : "bell"
                    iconSize: 13
                    active: group.hidden
                    color: Theme.color.textDim
                    tooltip: group.hidden ? "Pop-ups from " + group.app + " are hidden (click to show again)" : "Hide pop-ups from " + group.app
                    onClicked: Notifs.setMuted(group.app, !group.hidden)
                }
                IconButton {
                    size: 24
                    icon: "close"
                    iconSize: 13
                    color: Theme.color.textDim
                    tooltip: "Clear " + group.app
                    onClicked: Notifs.dismissGroup(group.app)
                }
            }
        }

        Repeater {
            model: group.expanded ? group.items : group.items.slice(0, 2)
            Rectangle {
                id: entry
                required property var modelData
                required property int index
                readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
                readonly property string summary: modelData?.summary ?? ""
                readonly property string body: modelData?.body ?? ""
                // Apps that repeat their own name as the title: lead with the text instead.
                readonly property bool echo: summary.toLowerCase() === group.app.toLowerCase() && body !== ""
                width: column.width
                height: text.implicitHeight + 14
                radius: Theme.radius.md - 1
                color: entryHover.hovered ? Theme.color.surface3 : Qt.alpha(Theme.color.surface3, 0)
                Behavior on color { HoverColor { entering: entryHover.hovered } }
                HoverHandler { id: entryHover }

                Rectangle {
                    visible: entry.index > 0
                    x: 8
                    width: parent.width - 16
                    height: 1
                    color: Theme.color.border
                    opacity: entryHover.hovered ? 0 : 1
                }
                Rectangle {
                    visible: entry.critical
                    x: 1
                    width: 3
                    radius: 1.5
                    height: parent.height - 16
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.color.danger
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: m => { if (m.button === Qt.MiddleButton) entry.modelData.dismiss(); else Notifs.activate(entry.modelData); }
                }
                ClippingRectangle {
                    id: pic
                    visible: (entry.modelData?.image ?? "") !== ""
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: Theme.radius.sm
                    color: Theme.color.surface3
                    Image {
                        anchors.fill: parent
                        source: entry.modelData?.image ?? ""
                        sourceSize: Qt.size(68, 68)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                Column {
                    id: text
                    x: pic.visible ? 52 : 10
                    y: 7
                    width: parent.width - x - 10
                    spacing: 1
                    Item {
                        width: parent.width
                        height: title.implicitHeight
                        StyledText {
                            id: title
                            width: parent.width - 52
                            text: entry.echo ? entry.body.replace(/<[^>]*>/g, "").replace(/\s+/g, " ") : entry.summary
                            textFormat: Text.PlainText
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        StyledText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Notifs.ago(entry.modelData)
                            font.pixelSize: Theme.font.xs
                            color: Theme.color.textFaint
                            opacity: entryHover.hovered ? 0 : 1
                            Behavior on opacity { HoverAnim { entering: entryHover.hovered } }
                        }
                        IconButton {
                            anchors.right: parent.right
                            anchors.rightMargin: -4
                            anchors.verticalCenter: parent.verticalCenter
                            size: 20
                            icon: "close"
                            iconSize: 11
                            color: Theme.color.textDim
                            opacity: entryHover.hovered ? 1 : 0
                            Behavior on opacity { HoverAnim { entering: entryHover.hovered } }
                            onClicked: entry.modelData.dismiss()
                        }
                    }
                    StyledText {
                        width: parent.width
                        visible: !entry.echo && entry.body !== ""
                        text: entry.body.replace(/\n/g, " ")
                        textFormat: Text.StyledText
                        font.pixelSize: Theme.font.sm
                        color: Theme.color.textDim
                        wrapMode: Text.Wrap
                        maximumLineCount: entryHover.hovered ? 4 : 1
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Item {
            visible: group.items.length > 2
            width: parent.width
            height: 28
            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.md - 1
                color: Theme.color.surface3
                opacity: moreMouse.containsMouse ? 1 : 0
                Behavior on opacity { HoverAnim { entering: moreMouse.containsMouse } }
            }
            Row {
                anchors.centerIn: parent
                spacing: 4
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: group.expanded ? "Show less" : (group.items.length - 2) + " more"
                    font.pixelSize: Theme.font.xs
                    color: moreMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                }
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "chevronDown"
                    size: 12
                    color: Theme.color.textDim
                    rotation: group.expanded ? 180 : 0
                    Behavior on rotation { Anim {} }
                }
            }
            MouseArea {
                id: moreMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: group.expanded = !group.expanded
            }
        }
    }
}
