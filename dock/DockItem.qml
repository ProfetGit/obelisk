import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TM
import qs.theme
import qs.components
import qs.services

Item {
    id: root
    required property var model
    required property int index
    property bool showLabel: false
    signal activated()
    signal newInstance()
    signal menuRequested()
    signal wheelStep(int dir)
    signal dragMoved(real listX)
    signal dragEnded()

    readonly property bool active: model.IsActive === true
    readonly property bool launcherOnly: model.IsLauncher === true
    readonly property int windows: model.IsGroupParent ? model.ChildCount : (model.IsWindow ? 1 : 0)
    readonly property bool hovered: mouse.containsMouse
    property bool dragging: false
    property bool flash: false
    readonly property var badge: Badges.forApp(model.AppId, model.LauncherUrlWithoutIcon)
    readonly property int count: badge && badge["count-visible"] ? (badge.count || 0) : 0
    readonly property real progress: badge && badge["progress-visible"] ? Math.max(0, Math.min(1, badge.progress || 0)) : -1
    readonly property bool attention: model.IsDemandingAttention === true || (badge?.urgent ?? false)

    width: 54
    height: 64

    Item {
        id: lift
        width: parent.width
        height: parent.height
        readonly property bool up: root.dragging || root.hovered || root.flash
        y: root.dragging ? -9 : (root.hovered || root.flash ? -5 : 0)
        Behavior on y { HoverAnim { entering: lift.up; duration: lift.up ? 140 : Theme.anim.hoverOut } }

        Kirigami.Icon {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: 9
            width: 42
            height: 42
            source: root.model.decoration
            scale: root.dragging ? 1.12 : (mouse.pressed ? 0.9 : (root.hovered || root.flash ? 1.06 : 1))
            Behavior on scale { HoverAnim { entering: lift.up; duration: lift.up ? 140 : Theme.anim.hoverOut } }

            SequentialAnimation on opacity {
                running: root.model.IsStartup === true
                loops: Animation.Infinite
                alwaysRunToEnd: true
                Anim { to: 0.45; duration: Theme.anim.xslow }
                Anim { to: 1; duration: Theme.anim.xslow }
            }
        }

        // Unread count bubble.
        Rectangle {
            x: icon.x + icon.width - width + 7
            y: icon.y - 5
            height: 18
            width: Math.max(18, countText.implicitWidth + 10)
            radius: 9
            color: Theme.color.danger
            border.width: 2
            border.color: Theme.color.surface
            visible: scale > 0.01
            scale: root.count > 0 ? 1 : 0
            Behavior on scale { Anim {} }
            StyledText {
                id: countText
                anchors.centerIn: parent
                text: root.count > 99 ? "99+" : String(root.count)
                color: "white"
                font.pixelSize: 10
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
        }

        // Task progress (downloads, copies) across the bottom of the icon.
        Rectangle {
            x: icon.x + 3
            y: icon.y + icon.height - 3
            width: icon.width - 6
            height: 4
            radius: 2
            color: Qt.rgba(0, 0, 0, 0.55)
            opacity: root.progress >= 0 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { Anim {} }
            Rectangle {
                height: parent.height
                radius: 2
                width: parent.width * Math.max(0, root.progress)
                color: Theme.color.accent
                Behavior on width { Anim { duration: Theme.anim.slow } }
            }
        }
    }

    // Running indicator: one dot per window (max 3), a pill for the focused app.
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        spacing: 3
        Repeater {
            model: Math.min(3, root.windows)
            Rectangle {
                required property int index
                height: 4
                radius: 2
                width: root.active && index === 0 ? 14 : 4
                color: root.attention ? Theme.color.danger
                     : root.active ? Theme.color.accent : Theme.color.textDim
                opacity: root.active ? 1 : 0.8
                SequentialAnimation on opacity {
                    running: root.attention
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    Anim { to: 0.25; duration: Theme.anim.xslow }
                    Anim { to: 1; duration: Theme.anim.xslow }
                }
                Behavior on width { Anim {} }
                Behavior on color { CAnim {} }
            }
        }
    }

    // Name label above the icon.
    Rectangle {
        id: label
        anchors.horizontalCenter: parent.horizontalCenter
        y: -height - 10 + (shown ? 0 : 4)
        readonly property bool shown: root.showLabel && root.hovered && !root.dragging
        layer.enabled: opacity < 1
        layer.smooth: true
        width: labelText.implicitWidth + 20
        height: 26
        radius: Theme.radius.sm
        color: Theme.color.surface3
        border.width: 1
        border.color: Theme.color.border
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { AnimInOut { entering: label.shown } }
        Behavior on y { AnimInOut { entering: label.shown } }

        StyledText {
            id: labelText
            anchors.centerIn: parent
            text: root.model.AppName || root.model.display || ""
            font.pixelSize: Theme.font.sm
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        preventStealing: true
        property real pressX: 0
        onPressed: m => pressX = m.x
        onPositionChanged: m => {
            if (!(m.buttons & Qt.LeftButton)) return;
            if (!root.dragging && Math.abs(m.x - pressX) > 8) root.dragging = true;
            if (root.dragging) root.dragMoved(mapToItem(root.parent, m.x, 0).x);
        }
        onReleased: m => {
            if (root.dragging) { root.dragging = false; root.dragEnded(); return; }
            if (!containsMouse) return;
            if (m.button === Qt.RightButton) root.menuRequested();
            else if (m.button === Qt.MiddleButton) root.newInstance();
            else root.activated();
        }
        onWheel: w => { if (w.angleDelta.y !== 0) root.wheelStep(w.angleDelta.y < 0 ? 1 : -1); }
    }
}
