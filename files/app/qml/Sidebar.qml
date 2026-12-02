import QtQuick

Rectangle {
    id: root
    required property var ctl
    property Item activeItem: null
    function refreshActive() {
        let found = null;
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i);
            if (it && it.kind !== "header" && it.path === ctl.path) { found = it; break; }
        }
        if (!found && trashRow.active) found = trashRow;
        activeItem = found;
    }
    Connections { target: root.ctl; function onPathChanged() { root.refreshActive(); } }
    signal menuRequested(string kind, string path, real x, real y)
    property real corner: 0
    topLeftRadius: corner
    bottomLeftRadius: corner
    color: Theme.color.surface

    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Theme.color.border
    }

    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: drop => {
            if (drop.hasUrls) {
                root.ctl.addBookmarkUrls(drop.urls);
                drop.accept(Qt.CopyAction);
            }
        }
    }

    Item {
        id: titleArea
        width: parent.width - 1
        height: 48
        MoveArea { anchors.fill: parent }
        Row {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "folder"
                size: 17
                color: Theme.color.accent
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Files"
                color: Theme.color.text
                font.pixelSize: Theme.font.lg
                font.weight: Font.DemiBold
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.topMargin: titleArea.height
        anchors.rightMargin: 1
        clip: true
        contentHeight: content.height
        boundsBehavior: Flickable.StopAtBounds

        Item {
            id: content
            width: flick.width
            height: Math.max(flick.height, col.height + 56)

            Rectangle {
                id: pill
                x: 8
                width: parent.width - 16
                height: 32
                radius: Theme.radius.sm
                color: Theme.color.accentSoft
                visible: opacity > 0.01
                opacity: root.activeItem ? 1 : 0
                y: root.activeItem ? root.activeItem.y + root.activeItem.parent.y : 0
                Behavior on y { SnapAnim {} }
                Behavior on opacity { Anim { duration: Theme.anim.fast } }
            }

            Column {
                id: col
                width: parent.width
                topPadding: 0

                Repeater {
                    id: rep
                    onItemAdded: Qt.callLater(root.refreshActive)
                    onItemRemoved: Qt.callLater(root.refreshActive)
                    model: root.ctl.places
                    delegate: Loader {
                        id: ld
                        required property int index
                        required property string kind
                        required property string label
                        required property string path
                        required property string glyph
                        required property real usage
                        required property bool eject
                        required property int count
                        required property string mountId
                        width: col.width
                        sourceComponent: kind === "header" ? headerComp : rowComp
                        Component {
                            id: headerComp
                            Item {
                                width: col.width
                                height: 32
                                StyledText {
                                    x: 20
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 5
                                    text: ld.label.toUpperCase()
                                    color: Theme.color.textFaint
                                    font.pixelSize: Theme.font.xs
                                    font.letterSpacing: 0.8
                                    font.weight: Font.Medium
                                }
                            }
                        }
                        Component {
                            id: rowComp
                            SidebarRow {
                                kind: ld.kind
                                label: ld.label
                                path: ld.path
                                glyph: ld.glyph
                                usage: ld.usage
                                eject: ld.eject
                                active: root.ctl.path === ld.path
                                onClicked: root.ctl.navigate(ld.path)
                                onMiddleClicked: root.ctl.newWindowAt(ld.path)
                                onContextRequested: (x, y) => { const p = mapToItem(root, x, y); root.menuRequested(ld.kind, ld.path, p.x, p.y); }
                                onEjectRequested: root.ctl.places.eject(ld.mountId)
                                dropHover: dz.containsDrag
                                DropArea {
                                    id: dz
                                    anchors.fill: parent
                                    keys: ["text/uri-list"]
                                    onDropped: drop => {
                                        if (drop.hasUrls) {
                                            root.ctl.dropUrls(drop.urls, ld.path, drop.proposedAction);
                                            drop.accept(Qt.CopyAction);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            SidebarRow {
                id: trashRow
                Component.onCompleted: root.refreshActive()
                kind: "trash"
                label: "Trash"
                path: "trash:///"
                glyph: "trash"
                count: root.ctl.places.trashCount
                y: content.height - 44
                width: content.width
                active: root.ctl.path === "trash:///"
                onClicked: root.ctl.navigate("trash:///")
                onContextRequested: (x, y) => { const p = mapToItem(root, x, y); root.menuRequested("trash", "trash:///", p.x, p.y); }
                dropHover: tdz.containsDrag
                DropArea {
                    id: tdz
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onDropped: drop => {
                        if (drop.hasUrls) {
                            root.ctl.dropUrls(drop.urls, "trash:///", drop.proposedAction);
                            drop.accept(Qt.CopyAction);
                        }
                    }
                }
            }
        }
    }
}
