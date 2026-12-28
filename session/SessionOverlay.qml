import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.components

// The shut down / restart / log out screen (logic in services/Session.qml).
// Main screen: a ring turns while your apps close and their icons shrink away
// one by one; apps that need you get a card with clear buttons; then a short
// goodbye and the screen settles to dark. Other screens just fade to dark.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool main: modelData.name === Config.mainScreen
    readonly property bool on: Session.active
    readonly property bool full: on && !Session.aside
    readonly property string phase: Session.phase

    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: on || veil.opacity > 0.01
    WlrLayershell.namespace: "obelisk-session"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: full && main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Stepped aside: only the small pill takes clicks, so you can answer the app.
    mask: Region { item: Session.aside ? (win.main ? pill : nothing) : veil }
    Item { id: nothing }

    // Apps as a ListModel keyed by app, so closing ones animate out instead of blinking.
    ListModel { id: appModel }
    function sync() {
        const want = Session.apps;
        for (let i = appModel.count - 1; i >= 0; i--)
            if (!want.some(a => a.key === appModel.get(i).key)) appModel.remove(i);
        for (const a of want) {
            let i = -1;
            for (let j = 0; j < appModel.count; j++) if (appModel.get(j).key === a.key) { i = j; break; }
            const row = { key: a.key, name: a.name, icon: a.icon, status: a.state, title: (a.titles || []).slice(-1)[0] || "" };
            if (i < 0) appModel.append(row); else appModel.set(i, row);
        }
    }
    Connections { target: Session; function onAppsChanged() { win.sync(); } }
    onOnChanged: if (on) { appModel.clear(); sync(); }

    readonly property int asking: Session.apps.filter(a => a.state === "asking").length
    readonly property string statusLine: {
        if (phase === "ending") return "";
        if (phase === "stuck") return "Something stopped it. Your apps may still be open.";
        const n = Session.apps.length;
        if (n === 0 && Session.blockers.length) return "Waiting for one more thing";
        if (n === 0) return "Done";
        if (phase === "closing") return "Closing your apps" + (Session.total > 1 ? " · " + (Session.total - n) + " of " + Session.total + " closed" : "");
        if (asking > 0) return (asking === 1 ? "1 app is" : asking + " apps are") + " waiting for you";
        return n === 1 ? "1 app is still open" : n + " apps are still open";
    }

    Item {
        id: keyCatcher
        focus: true
        Keys.onEscapePressed: Session.cancel()
    }
    onFullChanged: if (full && main) keyCatcher.forceActiveFocus()

    // ---- dark veil ---------------------------------------------------------
    Rectangle {
        id: veil
        anchors.fill: parent
        color: "#0b0b0e"
        opacity: !win.full ? 0 : win.phase === "ending" ? 1 : 0.95
        Behavior on opacity { NumberAnimation { duration: win.full ? 700 : 320; easing.type: Easing.BezierSpline; easing.bezierCurve: win.full ? Theme.anim.enter : Theme.anim.exit } }
        MouseArea { anchors.fill: parent; enabled: win.full }

        // Soft accent halo behind the ring, breathing slowly.
        Shape {
            visible: win.main
            anchors.centerIn: emblem
            width: 640
            height: 640
            preferredRendererType: Shape.CurveRenderer
            opacity: win.phase === "ending" ? 0 : 0.16
            Behavior on opacity { NumberAnimation { duration: 900 } }
            scale: breathe.value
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
        QtObject {
            id: breathe
            property real value: 1
            SequentialAnimation on value {
                running: win.full && win.phase !== "ending"
                loops: Animation.Infinite
                NumberAnimation { to: 1.08; duration: 2200; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 2200; easing.type: Easing.InOutSine }
            }
        }

        // ---- emblem: ring + glyph ----
        Item {
            id: emblem
            visible: win.main
            width: 128
            height: 128
            anchors.horizontalCenter: parent.horizontalCenter
            y: (win.phase === "waiting" || win.phase === "stuck") ? parent.height * 0.16 : parent.height * 0.5 - 150
            Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter } }
            scale: !win.full ? 0.9 : win.phase === "ending" ? 0.92 : 1
            opacity: !win.full ? 0 : 1
            Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter } }
            Behavior on opacity { NumberAnimation { duration: 500 } }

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
                id: arc
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                // Turning while apps close; slows and fades while waiting; closes the
                // circle on the way out.
                property real sweep: win.phase === "ending" ? 360 : win.phase === "closing" ? 90 : 40
                Behavior on sweep { NumberAnimation { duration: win.phase === "ending" ? 1100 : 600; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter } }
                opacity: win.phase === "waiting" || win.phase === "stuck" ? 0.45 : 1
                Behavior on opacity { NumberAnimation { duration: 500 } }
                rotation: spin.value
                ShapePath {
                    strokeColor: Theme.color.accent
                    strokeWidth: 3
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    PathAngleArc { centerX: 64; centerY: 64; radiusX: 60; radiusY: 60; startAngle: -90; sweepAngle: arc.sweep }
                }
            }
            QtObject {
                id: spin
                property real value: 0
                NumberAnimation on value {
                    running: win.full && win.phase !== "ending"
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: win.phase === "closing" ? 1400 : 4200
                }
            }
            Icon {
                anchors.centerIn: parent
                name: Session.action === "logout" ? "logout" : Session.action === "shutdown" ? "power" : "refresh"
                size: 38
                strokeWidth: 1.8
                color: win.phase === "ending" ? Theme.color.accent : Theme.color.text
            }
        }

        // ---- title + status ----
        Column {
            id: words
            visible: win.main
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: emblem.bottom
            anchors.topMargin: 30
            spacing: 10
            opacity: win.full ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
            StyledText {
                id: title
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.phase === "ending" ? Session.w.done : win.phase === "stuck" ? Session.w.title + " didn't finish" : Session.w.title
                font.family: "Inter Display"
                font.pixelSize: 38
                font.weight: Font.Light
                Behavior on text {
                    SequentialAnimation {
                        NumberAnimation { target: title; property: "opacity"; to: 0; duration: 180 }
                        PropertyAction {}
                        NumberAnimation { target: title; property: "opacity"; to: 1; duration: 360; easing.type: Easing.OutCubic }
                    }
                }
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.statusLine
                color: Theme.color.textDim
                font.pixelSize: Theme.font.lg
                opacity: text ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }
        }

        // ---- closing: icons of open apps, each shrinking away as it closes ----
        ListView {
            id: iconRow
            visible: win.main
            orientation: ListView.Horizontal
            interactive: false
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: words.bottom
            anchors.topMargin: 34
            width: Math.min(parent.width - 200, contentWidth)
            height: 56
            spacing: 14
            model: appModel
            opacity: win.phase === "closing" && win.full ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            delegate: Image {
                required property string icon
                width: 48
                height: 48
                sourceSize: Qt.size(96, 96)
                source: icon
            }
            add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; to: 0; duration: 380; easing.type: Easing.InCubic }
                    NumberAnimation { property: "scale"; to: 0.5; duration: 380; easing.type: Easing.InCubic }
                    NumberAnimation { property: "y"; to: 10; duration: 380; easing.type: Easing.InCubic }
                }
            }
            displaced: Transition {
                ParallelAnimation {
                    NumberAnimation { properties: "x"; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter }
                    NumberAnimation { properties: "opacity,scale"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                }
            }
        }

        // ---- waiting / stuck: what's holding it up, with clear choices ----
        ColumnLayout {
            id: cards
            visible: win.main
            width: 720
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: words.bottom
            anchors.topMargin: 34
            spacing: 10
            readonly property bool shown: win.full && (win.phase === "waiting" || win.phase === "stuck")
            opacity: shown ? 1 : 0
            enabled: shown
            transform: Translate { y: cards.shown ? 0 : 16; Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.anim.enter } } }
            Behavior on opacity { NumberAnimation { duration: 420 } }

            Repeater {
                model: appModel
                delegate: Rectangle {
                    id: card
                    required property string key
                    required property string name
                    required property string icon
                    required property string status
                    required property string title
                    Layout.fillWidth: true
                    implicitHeight: 76
                    radius: Theme.radius.lg
                    color: Theme.color.surface
                    border.width: 1
                    border.color: card.status === "asking" ? Qt.alpha(Theme.color.accent, 0.55) : Theme.color.border
                    Image {
                        id: cardIcon
                        x: 18
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        sourceSize: Qt.size(80, 80)
                        source: card.icon
                    }
                    Column {
                        anchors.left: cardIcon.right
                        anchors.leftMargin: 16
                        anchors.right: buttons.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        StyledText { text: card.name; font.pixelSize: Theme.font.lg; font.weight: Font.Medium; width: parent.width; elide: Text.ElideRight }
                        StyledText {
                            width: parent.width
                            elide: Text.ElideRight
                            font.pixelSize: Theme.font.sm
                            color: card.status === "asking" ? Theme.color.text : Theme.color.textDim
                            text: card.status === "asking" ? "Needs your answer, maybe to save your work"
                                : card.status === "slow" ? "Isn't closing. It may be busy or stuck."
                                : "Closing…"
                        }
                    }
                    Row {
                        id: buttons
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Chip {
                            label: "Show"
                            on: card.status === "asking"
                            onClicked: Session.showApp(card.key)
                        }
                        Chip {
                            visible: card.status === "asking"
                            label: "Ask again"
                            onClicked: Session.closeAgain(card.key)
                        }
                        Chip {
                            label: "Close anyway"
                            onClicked: Session.forceClose(card.key)
                        }
                    }
                }
            }

            Repeater {
                model: Session.blockers
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 76
                    radius: Theme.radius.lg
                    color: Theme.color.surface
                    border.width: 1
                    border.color: Qt.alpha(Theme.color.danger, 0.5)
                    Icon {
                        id: warnIcon
                        x: 24
                        anchors.verticalCenter: parent.verticalCenter
                        name: "warning"
                        size: 26
                        color: Theme.color.danger
                    }
                    Column {
                        anchors.left: warnIcon.right
                        anchors.leftMargin: 18
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        StyledText { text: modelData.who; font.pixelSize: Theme.font.lg; font.weight: Font.Medium }
                        StyledText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: Theme.font.sm
                            color: Theme.color.textDim
                            text: (modelData.why || "Is asking the computer to stay on") + (modelData.ours ? " It continues by itself when the update is done." : "")
                        }
                    }
                }
            }

            StyledText {
                visible: win.phase === "stuck"
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: Theme.color.textDim
                font.pixelSize: Theme.font.md
                text: "Try again closes your apps once more. “" + Session.w.button + " anyway” skips the apps and turns the computer off directly; anything unsaved is lost."
            }

            // Choices
            Row {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 14
                spacing: 10
                Chip { label: "Cancel"; onClicked: Session.cancel() }
                Chip {
                    visible: win.phase === "waiting" && Session.apps.length > 0
                    label: "Close all and " + Session.w.button.toLowerCase()
                    onClicked: Session.forceCloseAll()
                }
                Chip {
                    visible: win.phase === "waiting" && Session.apps.length === 0 && Session.blockers.some(b => !b.hard)
                    label: Session.w.button + " anyway"
                    onClicked: Session.ignoreBlockers()
                }
                Chip { visible: win.phase === "stuck"; label: "Try again"; on: true; onClicked: Session.tryAgain() }
                Chip { visible: win.phase === "stuck"; label: Session.w.button + " anyway"; onClicked: Session.forceNow() }
            }
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: "Esc cancels"
                font.pixelSize: Theme.font.xs
                color: Theme.color.textFaint
            }
        }

        // Test runs say what would have happened.
        StyledText {
            visible: win.main && Session.testResult !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 60
            text: "Test: " + Session.testResult
            color: Theme.color.textFaint
        }
    }

    // ---- stepped aside: a small pill at the top while you answer an app ----
    Rectangle {
        id: pill
        visible: win.main
        anchors.horizontalCenter: parent.horizontalCenter
        y: Session.aside ? 14 : -height - 10
        Behavior on y { NumberAnimation { duration: 480; easing.type: Easing.BezierSpline; easing.bezierCurve: Session.aside ? Theme.anim.enter : Theme.anim.exit } }
        width: pillRow.implicitWidth + 24
        height: 46
        radius: 23
        color: Theme.color.surface
        border.width: 1
        border.color: Qt.alpha(Theme.color.accent, 0.5)
        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: 12
            Icon { anchors.verticalCenter: parent.verticalCenter; name: Session.action === "logout" ? "logout" : Session.action === "shutdown" ? "power" : "refresh"; size: 16; color: Theme.color.accent }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Session.w.title + " is waiting for " + Session.asideFor + ". Answer it, then:"
            }
            Chip { anchors.verticalCenter: parent.verticalCenter; label: "Continue"; on: true; onClicked: Session.backFromAside() }
            Chip { anchors.verticalCenter: parent.verticalCenter; label: "Cancel"; onClicked: Session.cancel() }
        }
    }
}
