import QtQuick

Sheet {
    id: root
    required property var ctl
    readonly property var p: ctl.props
    signal changeDefault(real x, real y)
    cardWidth: 460
    onDismissed: close()
    function close() { open = false; ctl.closeProperties(); }

    Row {
        spacing: 16
        width: parent.width
        Item {
            width: 96; height: 96
            FileIcon { anchors.fill: parent; size: 96; iconName: root.p.iconName ?? "text-x-generic"; thumb: root.p.preview ?? "" }
        }
        Column {
            width: parent.width - 96 - 16 - 30
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            StyledText { width: parent.width; text: root.p.name ?? ""; font.pixelSize: Theme.font.xl - 2; font.weight: Font.Medium; wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideMiddle }
            StyledText { text: (root.p.type ?? "") + (root.p.link ? " · link" : ""); color: Theme.color.textDim }
            StyledText { visible: !root.p.isDir && !!root.p.mime; text: "(" + (root.p.mime ?? "") + ")"; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm }
        }
        IconButton { icon: "close"; size: 28; color: Theme.color.textDim; onClicked: root.close() }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.color.border }
    Grid {
        columns: 2
        columnSpacing: 16
        rowSpacing: 9
        width: parent.width
        component Lbl: StyledText { color: Theme.color.textFaint; font.pixelSize: Theme.font.sm; width: 84; height: 18 }
        component Val: StyledText { width: root.cardWidth - 40 - 100; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; font.pixelSize: Theme.font.md; height: Math.max(18, implicitHeight) }
        Lbl { text: "Size" } Val { text: root.p.size ?? "" }
        Lbl { text: "Location" } Val { text: root.p.location ?? ""; font.family: Theme.font.mono; font.pixelSize: Theme.font.sm }
        Lbl { text: "Modified" } Val { text: root.p.modified ?? "" }
        Lbl { visible: !!root.p.created; text: "Created" } Val { visible: !!root.p.created; text: root.p.created ?? "" }
        Lbl { text: "Permissions" } Val { text: root.p.perm ?? ""; font.family: Theme.font.mono; font.pixelSize: Theme.font.sm }
        Lbl { text: "Owner" } Val { text: root.p.owner ?? "" }
    }
    Rectangle { visible: !root.p.isDir; width: parent.width; height: visible ? 1 : 0; color: Theme.color.border }
    Item {
        visible: !root.p.isDir
        width: parent.width
        height: visible ? 34 : 0
        StyledText { text: "Opens with"; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm; anchors.verticalCenter: parent.verticalCenter }
        Row {
            anchors.right: parent.right
            spacing: 10
            Image {
                visible: !!root.p.defaultIcon
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22
                source: root.p.defaultIcon ? "image://icon/" + root.p.defaultIcon : ""
                sourceSize: Qt.size(44, 44)
            }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.p.defaultApp ?? ""; elide: Text.ElideRight; width: Math.min(implicitWidth, 160) }
            Button {
                id: chBtn
                text: "Change"
                visible: (root.p.apps ?? []).length > 0
                implicitHeight: 30
                onClicked: { const q = mapToItem(root.Window.contentItem, 0, height + 4); root.changeDefault(q.x, q.y); }
            }
        }
    }
}
