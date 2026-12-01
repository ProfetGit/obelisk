import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtCore

import org.kde.plasma.workspace.components as PW
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions
import org.kde.kscreenlocker as ScreenLocker

// Idle: wallpaper, big clock, date, now playing. Any key, click or mouse move wakes it:
// the clock glides up and the password card rises in. Motion follows the Obelisk
// shell: decelerating glides in, quicker gentle exits, no bounce.
Item {
    id: ui
    required property Item lockRoot

    // ---- Obelisk palette (theme/Theme.qml) ----
    readonly property color cSurface: "#161619"
    readonly property color cSurface3: "#24242a"
    readonly property color cBorder: "#2b2b31"
    readonly property color cText: "#e7e7ea"
    readonly property color cDim: "#a0a0a8"
    readonly property color cFaint: "#62626a"
    readonly property color cDanger: "#d0605e"
    readonly property color accent: st ? st.accent : "#9aa0ad"
    readonly property color accentText: st ? st.accentText : "#0e0e10"
    readonly property list<real> easeEnter: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
    readonly property list<real> easeExit: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]

    // Written by the Obelisk shell whenever the wallpaper or accent changes.
    readonly property var st: stateLoader.status === Loader.Ready ? stateLoader.item : null
    Loader {
        id: stateLoader
        source: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/obelisk/lock-state.qml"
    }

    property bool awake: false
    property bool noPassword: false
    property string message: ""
    property bool messageIsError: false

    function wake() {
        if (!awake) awake = true;
        idleTimer.restart();
    }
    function sleep() {
        awake = false;
        lockRoot.clearPassword();
    }
    function say(text, isError) {
        if (!text) return;
        message = text;
        messageIsError = isError;
        messageTimer.restart();
    }

    onAwakeChanged: {
        if (awake) {
            Window.window?.requestActivate();
            idleTimer.restart();
            password.forceActiveFocus();
        }
        authenticator.startAuthenticating();
    }

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind !== 0) return;
            ui.say("That password didn't work", true);
            graceTimer.restart();
            shake.restart();
        }
        function onSucceeded() {
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                ui.noPassword = true;
                ui.wake();
            }
        }
        function onInfoMessageChanged() { ui.say(authenticator.infoMessage, false); }
        function onErrorMessageChanged() { ui.say(authenticator.errorMessage, true); }
        function onPromptChanged() { ui.say(authenticator.prompt, false); }
        function onPromptForSecretChanged() { password.forceActiveFocus(); }
    }

    Connections {
        target: ui.lockRoot
        function onClearPassword() {
            password.text = "";
            password.text = Qt.binding(() => PasswordSync.password);
            password.forceActiveFocus();
        }
        function onNotificationRepeated() { shake.restart(); }
    }

    SessionManagement { id: sessions }
    Connections {
        target: sessions
        function onAboutToSuspend() { ui.lockRoot.clearPassword(); }
    }

    KeyboardIndicator.KeyState {
        id: capsLock
        key: Qt.Key_CapsLock
    }

    Timer {
        id: idleTimer
        interval: 12000
        onTriggered: if (password.text.length === 0 && !card.hovered) ui.awake = false
    }
    Timer {
        id: messageTimer
        interval: 4000
        onTriggered: ui.message = ""
    }
    Timer {
        id: graceTimer
        interval: 1600
        onTriggered: {
            ui.lockRoot.clearPassword();
            authenticator.startAuthenticating();
        }
    }
    // Clock tick, aligned to the minute.
    property date now: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: ui.now = new Date()
    }

    // ---- input catcher: wakes on movement, click, key ----
    MouseArea {
        id: catcher
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: ui.awake ? Qt.ArrowCursor : Qt.BlankCursor
        property point last: Qt.point(-1, -1)
        onPressed: ui.wake()
        onPositionChanged: mouse => {
            // The first event after the view appears is just where the pointer already was.
            if (last.x >= 0 && (Math.abs(mouse.x - last.x) + Math.abs(mouse.y - last.y)) > 3) ui.wake();
            last = Qt.point(mouse.x, mouse.y);
        }
    }

    LockBackground {
        anchors.fill: parent
        st: ui.st
        awake: ui.awake
        moving: !idleSleep.dozing
    }
    // Stop the scene's motion after a few quiet minutes; the screen is usually off by then.
    Item {
        id: idleSleep
        property bool dozing: false
        Timer {
            id: dozeTimer
            interval: 180000
            running: !ui.awake
            onTriggered: idleSleep.dozing = true
        }
        Connections {
            target: ui
            function onAwakeChanged() { if (ui.awake) idleSleep.dozing = false; }
        }
    }

    opacity: 0
    Component.onCompleted: fadeIn.start()
    NumberAnimation {
        id: fadeIn
        target: ui
        property: "opacity"
        from: 0
        to: 1
        duration: 700
        easing.type: Easing.OutCubic
    }

    // ---- clock + date ----
    Item {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        width: clockCol.implicitWidth
        height: clockCol.implicitHeight
        readonly property real idleY: ui.height * 0.40 - height / 2
        readonly property real awakeY: Math.max(ui.height * 0.06, card.baseY - 28 - height)
        y: ui.awake ? awakeY : idleY
        scale: ui.awake ? 0.62 : 1
        transformOrigin: Item.Bottom
        Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.BezierSpline; easing.bezierCurve: ui.easeEnter } }
        Behavior on scale { NumberAnimation { duration: 620; easing.type: Easing.BezierSpline; easing.bezierCurve: ui.easeEnter } }

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.55)
            shadowBlur: 0.9
            shadowVerticalOffset: 2
        }

        ColumnLayout {
            id: clockCol
            spacing: 2
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatTime(ui.now, (ui.st && ui.st.clock24h === false) ? "h:mm" : "HH:mm")
                color: ui.cText
                font.family: "Inter Display"
                font.weight: Font.Light
                font.pixelSize: Math.round(Math.min(ui.height * 0.15, 200))
                font.features: { "tnum": 1 }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDate(ui.now, "dddd d MMMM")
                color: ui.cDim
                font.family: "Inter"
                font.pixelSize: Math.round(Math.min(ui.height * 0.019, 26))
                font.weight: Font.Normal
            }
        }
    }

    // ---- password card ----
    Item {
        id: card
        readonly property bool hovered: cardHover.hovered
        width: 340
        height: cardCol.implicitHeight
        anchors.horizontalCenter: parent.horizontalCenter
        property real lift: ui.awake ? 0 : 18
        readonly property real baseY: ui.height * 0.42
        y: baseY + lift
        // Stays visible + enabled while faded out: the password box must hold keyboard
        // focus so the first key press both wakes the screen and lands in the box.
        opacity: ui.awake ? 1 : 0
        Behavior on lift {
            NumberAnimation {
                duration: ui.awake ? 520 : 220
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ui.awake ? ui.easeEnter : ui.easeExit
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: ui.awake ? 420 : 200
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ui.awake ? ui.easeEnter : ui.easeExit
            }
        }
        HoverHandler { id: cardHover }

        // Calm "no": a short, quickly fading side-to-side nudge.
        transform: Translate { id: nudge; x: 0 }
        SequentialAnimation {
            id: shake
            NumberAnimation { target: nudge; property: "x"; to: 9; duration: 55; easing.type: Easing.OutQuad }
            NumberAnimation { target: nudge; property: "x"; to: -7; duration: 90; easing.type: Easing.InOutQuad }
            NumberAnimation { target: nudge; property: "x"; to: 4; duration: 90; easing.type: Easing.InOutQuad }
            NumberAnimation { target: nudge; property: "x"; to: 0; duration: 140; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            id: cardCol
            width: parent.width
            spacing: 0

            // Avatar: the account picture, or the first letter on the accent.
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 76
                Layout.preferredHeight: 76
                radius: 38
                color: ui.cSurface3
                border.color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: (kscreenlocker_userName || "?").charAt(0).toUpperCase()
                    color: ui.cText
                    font.family: "Inter Display"
                    font.pixelSize: 32
                    font.weight: Font.Medium
                }
                Image {
                    id: face
                    anchors.fill: parent
                    anchors.margins: 1
                    visible: false
                    source: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
                    sourceSize.width: 152
                    sourceSize.height: 152
                    fillMode: Image.PreserveAspectCrop
                }
                MultiEffect {
                    anchors.fill: face
                    source: face
                    visible: face.status === Image.Ready
                    maskEnabled: true
                    maskSource: faceMask
                }
                Rectangle {
                    id: faceMask
                    anchors.fill: face
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 12
                text: kscreenlocker_userName
                color: ui.cText
                font.family: "Inter"
                font.pixelSize: 17
                font.weight: Font.Medium
            }

            // Password field
            Rectangle {
                id: field
                Layout.fillWidth: true
                Layout.topMargin: 18
                Layout.preferredHeight: 46
                visible: !ui.noPassword
                radius: 14
                color: Qt.rgba(0.086, 0.086, 0.098, 0.9)
                border.width: 1
                border.color: ui.messageIsError && ui.message ? ui.cDanger
                             : password.activeFocus ? Qt.alpha(ui.accent, 0.75) : ui.cBorder
                Behavior on border.color { ColorAnimation { duration: 280 } }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: authenticator.graceLocked ? "One moment…" : "Password"
                    color: ui.cFaint
                    font.family: "Inter"
                    font.pixelSize: 14
                    visible: password.text.length === 0
                }

                TextInput {
                    id: password
                    anchors.left: parent.left
                    anchors.right: go.left
                    anchors.leftMargin: 16
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    passwordMaskDelay: 0
                    color: ui.cText
                    selectionColor: Qt.alpha(ui.accent, 0.4)
                    font.family: "Inter"
                    font.pixelSize: 16
                    font.letterSpacing: 2
                    clip: true
                    focus: true
                    enabled: !authenticator.graceLocked && !graceTimer.running
                    cursorVisible: ui.awake && activeFocus
                    text: PasswordSync.password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase | Qt.ImhHiddenText

                    Keys.onPressed: event => {
                        ui.wake();
                        if (event.key === Qt.Key_Escape) {
                            if (ui.awake) ui.sleep();
                            event.accepted = true;
                        }
                    }
                    onAccepted: ui.submit()
                    onTextChanged: if (text.length > 0) ui.wake()

                    cursorDelegate: Rectangle {
                        width: 2
                        radius: 1
                        color: ui.accent
                        visible: password.cursorVisible
                        SequentialAnimation on opacity {
                            running: password.cursorVisible
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.15; duration: 520; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine }
                        }
                    }
                }
                Binding {
                    target: PasswordSync
                    property: "password"
                    value: password.text
                }

                // Unlock arrow: quiet until there's something to send.
                Rectangle {
                    id: go
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 11
                    readonly property bool ready: password.text.length > 0
                    color: ready ? ui.accent : ui.cSurface3
                    Behavior on color { ColorAnimation { duration: 240 } }
                    Glyph {
                        anchors.centerIn: parent
                        name: "arrow"
                        size: 18
                        color: go.ready ? ui.accentText : ui.cFaint
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ui.submit()
                    }
                }
            }

            // No password needed (e.g. fingerprint already accepted)
            Pill {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 18
                visible: ui.noPassword
                glyph: "lock"
                text: "Unlock"
                onClicked: Qt.quit()
            }

            // Status line: caps lock, wrong password, PAM messages, fingerprint hint.
            Item {
                Layout.fillWidth: true
                Layout.topMargin: 12
                Layout.preferredHeight: 20
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    readonly property string line: ui.message
                        || (capsLock.locked ? "Caps Lock is on" : "")
                        || ((authenticator.authenticatorTypes & ScreenLocker.Authenticator.Fingerprint) ? "or touch the fingerprint reader" : "")
                    readonly property bool warn: (ui.message && ui.messageIsError) || (!ui.message && capsLock.locked)
                    opacity: line ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        name: capsLock.locked && !ui.message ? "caps" : "warning"
                        size: 14
                        color: parent.warn ? ui.cDanger : ui.cDim
                        visible: parent.warn
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.line
                        color: parent.warn ? "#e39a98" : ui.cDim
                        font.family: "Inter"
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    function submit() {
        if (!ui.awake || password.text.length === 0) { ui.wake(); return; }
        go.forceActiveFocus();
        authenticator.respond(password.text);
    }

    // ---- now playing (always, when something plays) ----
    MediaCard {
        id: media
        width: Math.min(440, ui.width - 48)
        anchors.horizontalCenter: parent.horizontalCenter
        y: ui.height - height - (ui.awake ? 96 : 64)
        accent: ui.accent
        opacity: present ? (ui.awake ? 1 : 0.82) : 0
        visible: opacity > 0.01
        onUsed: ui.wake()
        Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: ui.easeEnter } }
        Behavior on opacity { NumberAnimation { duration: 420 } }
    }

    // ---- footer: keyboard layout (left), sleep / switch user (right) ----
    Item {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        height: 36
        opacity: ui.awake ? 1 : 0
        visible: opacity > 0.01
        enabled: ui.awake
        Behavior on opacity { NumberAnimation { duration: ui.awake ? 420 : 200 } }

        Pill {
            id: layoutPill
            anchors.left: parent.left
            glyph: "keyboard"
            text: layoutSwitcher.layoutNames.longName ?? ""
            visible: layoutSwitcher.hasMultipleKeyboardLayouts
            onClicked: { ui.wake(); layoutSwitcher.keyboardLayout.switchToNextLayout(); }
            PW.KeyboardLayoutSwitcher {
                id: layoutSwitcher
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
            }
        }

        Row {
            anchors.right: parent.right
            spacing: 10
            Pill {
                glyph: "users"
                text: "Switch user"
                visible: sessions.canSwitchUser
                onClicked: sessions.switchUser()
            }
            Pill {
                glyph: "moon"
                text: "Sleep"
                visible: sessions.canSuspend
                onClicked: sessions.suspend()
            }
        }
    }

    // Volume / brightness pop-ups while locked.
    Loader {
        z: 2
        active: ui.lockRoot.viewVisible
        source: "LockOsd.qml"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
    }
}
