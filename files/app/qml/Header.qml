import QtQuick
import ObeliskFiles

Item {
    id: root
    required property var ctl
    property alias breadcrumb: crumb
    property alias search: searchField
    signal menuRequested(real x, real y)
    signal focusRestore()
    height: 48

    MoveArea { anchors.fill: parent }

    Row {
        id: nav
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        IconButton { icon: "chevronLeft"; enabledLook: root.ctl.canBack; tooltip: "Back"; onClicked: root.ctl.back() }
        IconButton { icon: "chevronRight"; enabledLook: root.ctl.canForward; tooltip: "Forward"; onClicked: root.ctl.forward() }
        IconButton { icon: "arrowUp"; enabledLook: root.ctl.canUp; tooltip: "Up"; onClicked: root.ctl.up() }
    }

    Row {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        SearchField {
            id: searchField
            anchors.verticalCenter: parent.verticalCenter
            ctl: root.ctl
            onFocusRestore: root.focusRestore()
        }
        Rectangle {
            id: seg
            anchors.verticalCenter: parent.verticalCenter
            width: 66
            height: 32
            radius: Theme.radius.md
            color: Theme.color.surface2
            border.width: 1
            border.color: Theme.color.border
            Rectangle {
                y: 3
                height: 24
                width: 30
                radius: Theme.radius.sm
                color: Theme.color.accentSoft
                x: Config.viewMode === "grid" ? 3 : 33
                Behavior on x { SnapAnim {} }
            }
            IconButton {
                x: 3; y: 3
                size: 30; width: 30; height: 24
                icon: "grid"
                iconSize: 15
                color: Config.viewMode === "grid" ? Theme.color.accent : Theme.color.textDim
                tooltip: "Grid view  Ctrl+1"
                onClicked: Config.viewMode = "grid"
            }
            IconButton {
                x: 33; y: 3
                size: 30; width: 30; height: 24
                icon: "list"
                iconSize: 15
                color: Config.viewMode === "list" ? Theme.color.accent : Theme.color.textDim
                tooltip: "List view  Ctrl+2"
                onClicked: Config.viewMode = "list"
            }
        }
        IconButton {
            id: menuBtn
            anchors.verticalCenter: parent.verticalCenter
            size: 32
            icon: "sliders"
            tooltip: "View options"
            onClicked: { const p = mapToItem(root.Window.contentItem, width, height + 6); root.menuRequested(p.x - 230, p.y); }
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 20
            color: Theme.color.divider
        }
        WindowButtons {
            anchors.verticalCenter: parent.verticalCenter
            closeOnly: root.ctl.pickerMode !== ""
        }
    }

    Breadcrumb {
        id: crumb
        ctl: root.ctl
        anchors.left: nav.right
        anchors.leftMargin: 10
        anchors.right: right.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        onFocusRestore: root.focusRestore()
    }
}
