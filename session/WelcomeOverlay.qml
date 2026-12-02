import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// After logging in: a dark cover with the obelisk mark inside a ring that draws itself,
// and a greeting. When the apps that start with the session have settled (or any key /
// click), a circle opens from the middle to reveal the desktop; the ring rides the
// edge of the circle outwards and fades. Logic: services/Welcome.qml.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool main: modelData.name === Config.mainScreen
    readonly property bool revealing: Welcome.phase === "reveal"

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Welcome.showing
    WlrLayershell.namespace: "obelisk-welcome"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Welcome.phase === "hold" && main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property real cx: width / 2
    readonly property real cy: height * 0.42
    readonly property real far: Math.hypot(Math.max(cx, width - cx), Math.max(cy, height - cy)) + 40

    // Size of the opening; the cover is everything outside it.
    property real hole: 0
    onVisibleChanged: if (visible) { hole = 0; drawn.restart(); if (main) keys.forceActiveFocus(); }
    onRevealingChanged: if (revealing) opening.restart()
    NumberAnimation {
        id: opening
        target: win
        property: "hole"
        from: 58
        to: win.far
        duration: 1150
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.65, 0.0, 0.2, 1.0, 1.0, 1.0]
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: e => { Welcome.reveal(); e.accepted = true; }
    }

    // ---- the cover, with a growing round hole ----
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillRule: ShapePath.OddEvenFill
            fillColor: "#0b0b0e"
            strokeColor: "transparent"
            startX: 0; startY: 0
            PathLine { x: win.width; y: 0 }
            PathLine { x: win.width; y: win.height }
            PathLine { x: 0; y: win.height }
            PathLine { x: 0; y: 0 }
            PathMove { x: win.cx + Math.max(0.01, win.hole); y: win.cy }
            PathArc { x: win.cx - Math.max(0.01, win.hole); y: win.cy; radiusX: Math.max(0.01, win.hole); radiusY: radiusX }
            PathArc { x: win.cx + Math.max(0.01, win.hole); y: win.cy; radiusX: Math.max(0.01, win.hole); radiusY: radiusX }
        }
    }
    MouseArea { anchors.fill: parent; enabled: Welcome.phase === "hold"; onClicked: Welcome.reveal() }

    // ---- soft accent halo, like the shut-down screen ----
    Shape {
        visible: win.main
        x: win.cx - 320
        y: win.cy - 320
        width: 640
        height: 640
        preferredRendererType: Shape.CurveRenderer
        opacity: win.revealing ? 0 : 0.14
        Behavior on opacity { NumberAnimation { duration: 500 } }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: 320; centerY: 320; centerRadius: 320
                focalX: 320; focalY: 320
                GradientStop { position: 0.0; color: Theme.color.accent }
                GradientStop { position: 0.35; color: Qt.alpha(Theme.color.accent, 0.45) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            PathAngleArc { centerX: 320; centerY: 320; radiusX: 320; radiusY: 320; startAngle: 0; sweepAngle: 360 }
        }
    }

    // ---- ring + obelisk mark ----
    Item {
        id: emblem
        visible: win.main
        x: win.cx - 64
        y: win.cy - 64
        width: 128
        height: 128
        // The ring rides the opening's edge outwards and fades.
        scale: win.revealing ? Math.max(1, win.hole / 60) : 1
        opacity: win.revealing ? Math.max(0, 1 - (win.hole - 60) / 500) : 1

        property real sweep: 0
        NumberAnimation {
            id: drawn
            target: emblem
            property: "sweep"
            from: 0
            to: 360
            duration: Welcome.minMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.35, 0.0, 0.25, 1.0, 1.0, 1.0]
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.color.surface3
                strokeWidth: 3
                fillColor: "transparent"
                PathAngleArc { centerX: 64; centerY: 64; radiusX: 60; radiusY: 60; startAngle: 0; sweepAngle: 360 }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.color.accent
                strokeWidth: 3
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                PathAngleArc { centerX: 64; centerY: 64; radiusX: 60; radiusY: 60; startAngle: -90; sweepAngle: Math.max(0.5, emblem.sweep) }
            }
        }
        // The obelisk: a slim pillar with a pointed top, rising into place.
        Shape {
            id: mark
            width: 24
            height: 56
            anchors.horizontalCenter: parent.horizontalCenter
            y: 36
            preferredRendererType: Shape.CurveRenderer
            opacity: 0
            transform: Translate { id: rise; y: 10 }
            ShapePath {
                fillColor: Theme.color.text
                strokeColor: "transparent"
                startX: 12; startY: 0
                PathLine { x: 22; y: 12 }
                PathLine { x: 24; y: 56 }
                PathLine { x: 0; y: 56 }
                PathLine { x: 2; y: 12 }
                PathLine { x: 12; y: 0 }
            }
            ShapePath {
                fillColor: Qt.alpha("#000000", 0.28)
                strokeColor: "transparent"
                startX: 12; startY: 0
                PathLine { x: 22; y: 12 }
                PathLine { x: 24; y: 56 }
                PathLine { x: 12; y: 56 }
                PathLine { x: 12; y: 0 }
            }
            ParallelAnimation {
                running: win.visible
                NumberAnimation { target: mark; property: "opacity"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
                NumberAnimation { target: rise; property: "y"; from: 10; to: 0; duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
            }
        }
    }

    // ---- greeting ----
    Column {
        id: words
        visible: win.main
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.cy + 100
        spacing: 10
        opacity: 0
        transform: Translate { id: wordsRise; y: 12 }
        SequentialAnimation {
            running: win.visible
            PauseAnimation { duration: 450 }
            ParallelAnimation {
                NumberAnimation { target: words; property: "opacity"; to: 1; duration: 700; easing.type: Easing.OutCubic }
                NumberAnimation { target: wordsRise; property: "y"; to: 0; duration: 800; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
            }
        }
        states: State {
            when: win.revealing
            PropertyChanges { words.opacity: 0 }
            PropertyChanges { wordsRise.y: -10 }
        }
        transitions: Transition {
            NumberAnimation { properties: "opacity,y"; duration: 380; easing.type: Easing.InCubic }
        }
        SystemClock { id: clock; precision: SystemClock.Minutes }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Welcome.greeting()
            font.family: "Inter Display"
            font.pixelSize: 38
            font.weight: Font.Light
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, (Config.settings.clock24h ? "HH:mm" : "h:mm AP") + "  ·  dddd d MMMM")
            color: Theme.color.textDim
            font.pixelSize: Theme.font.lg
        }
    }
}
