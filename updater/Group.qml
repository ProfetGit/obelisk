import QtQuick
import Quickshell
import qs.theme
import qs.components

// Collapsible list of packages: "Apps · 41". Rows show the app icon (when it
// has one), its name and old -> new version.
Column {
    id: root
    property string title
    property string sub: ""
    property var items: []
    property bool open: false
    property bool dim: false            // excluded from this update
    default property alias extra: rightSlot.data
    signal toggled()

    width: parent ? parent.width : 300
    visible: items.length > 0

    function ver(v) { return String(v ?? "").replace(/^\d+:/, "").replace(/-[\d.]+$/, ""); }

    Item {
        width: parent.width
        height: 36

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.sm
            color: Theme.color.hover
            opacity: head.containsMouse ? 1 : 0
            Behavior on opacity { HoverAnim { entering: head.containsMouse } }
        }
        MouseArea {
            id: head
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggled()
        }
        Icon {
            id: chev
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            name: "chevronDown"
            size: 15
            color: Theme.color.textDim
            rotation: root.open ? 0 : -90
            Behavior on rotation { Anim {} }
        }
        Row {
            anchors.left: chev.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            StyledText { text: root.title; font.weight: Font.Medium; color: root.dim ? Theme.color.textFaint : Theme.color.text }
            StyledText { text: root.items.length; color: Theme.color.textFaint; font.features: { "tnum": 1 } }
            StyledText { text: root.sub; visible: text !== ""; color: Theme.color.textFaint; font.pixelSize: Theme.font.xs; anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
            id: rightSlot
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
        }
    }

    Item {
        width: parent.width
        height: root.open ? list.height + 4 : 0
        clip: true
        Behavior on height { Anim { duration: Theme.anim.slow } }
        opacity: root.open ? 1 : 0
        Behavior on opacity { AnimInOut { entering: root.open } }

        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, 232)
            y: 2
            model: root.open || parent.height > 0 ? root.items : []
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            delegate: Item {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 29
                Item {
                    id: lead
                    x: 8
                    width: 18
                    height: parent.height
                    Image {
                        visible: !!row.modelData.icon
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        sourceSize: Qt.size(36, 36)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                    }
                    Rectangle {
                        visible: !row.modelData.icon
                        anchors.centerIn: parent
                        width: 5
                        height: 5
                        radius: 2.5
                        color: row.modelData.held ? Theme.color.danger : Theme.color.textFaint
                    }
                }
                StyledText {
                    anchors.left: lead.right
                    anchors.leftMargin: 10
                    anchors.right: version.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label || row.modelData.name
                    elide: Text.ElideRight
                    font.pixelSize: Theme.font.sm
                }
                StyledText {
                    id: version
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, row.width * 0.5)
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: {
                        const o = root.ver(row.modelData.old), n = root.ver(row.modelData.new);
                        if (!row.modelData.old) return n;
                        if (o === n) return "rebuilt  ·  " + n;
                        return o + "  →  " + n;
                    }
                    color: Theme.color.textFaint
                    font.pixelSize: Theme.font.xs
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
}
