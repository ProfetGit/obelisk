import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// The AI panel: slides in from the right edge of the main screen. Meta+Z, Esc closes.
PanelWindow {
    id: win
    required property ShellScreen modelData
    readonly property bool pinned: Config.settings.aiPinned
    readonly property bool focused: Ui.open === "ai"
    readonly property bool want: (focused || (pinned && !GameMode.sleeping && !Ai.aside)) && modelData.name === Config.mainScreen

    screen: modelData
    anchors { top: true; bottom: true; right: true }
    implicitWidth: 760
    // Pinned, AiReserve keeps the other windows out of its strip.
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: want || sheet.opacity > 0.01
    WlrLayershell.namespace: "obelisk-ai"
    // Pinned and not in use it sits on the bar's layer, so the bar's cards open over it.
    WlrLayershell.layer: pinned && !focused ? WlrLayer.Top : WlrLayer.Overlay
    // Grabs the keyboard as it opens, then lets other windows have it when clicked.
    property bool grabbing: true
    WlrLayershell.keyboardFocus: want && !letGo ? (grabbing && focused ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None
    Timer { id: release; interval: 300; onTriggered: win.grabbing = false }
    onWantChanged: if (want) { grab(); Qt.callLater(list.toEnd); }
    // Already on screen (pinned): KWin only hands over the keyboard when the request is new.
    property bool letGo: false
    Timer { id: askAgain; interval: 30; onTriggered: { win.letGo = false; win.grab(); } }
    onFocusedChanged: if (focused && want && sheet.opacity === 1) { letGo = true; askAgain.restart(); }
    function grab() {
        grabbing = true;
        release.restart();
        input.forceActiveFocus();
    }

    Item { id: nothing }
    mask: Region { item: win.want ? sheet : nothing }

    // Esc / close: leaves the focus when pinned, closes otherwise.
    function dismiss() { if (Ai.lightbox) { Ai.lightbox = null; return; } if (pinned) { if (Ui.open === "ai") Ui.close(); } else Ui.close(); }
    function lastSent() {
        for (let i = Ai.messages.count - 1; i >= 0; i--) if (Ai.messages.get(i).role === "user") return Ai.messages.get(i).body;
        return "";
    }
    function submit(text) { if (Ai.ask(text ?? input.text)) { input.text = ""; list.follow = true; } }
    property bool modelMenu: false
    property string menuKind: "model"
    function openMenu(kind) {
        if (modelMenu && menuKind === kind) { modelMenu = false; return; }
        menuKind = kind;
        modelMenu = true;
    }
    readonly property var attachItems: [
        { name: "Files or pictures", icon: "paperclip", run: () => Ai.pickFiles() },
        { name: "Part of the screen", icon: "camera", run: () => Ai.askScreen() },
        { name: "Highlighted text", icon: "paste", run: () => Ai.askSelection() }
    ]
    function isImage(p) { return /\.(png|jpe?g|webp|gif)$/i.test(p); }

    Connections {
        target: Ai
        function onChanged() { if (list.follow) Qt.callLater(list.toEnd); }
        function onOpened() { if (win.want) input.forceActiveFocus(); win.modelMenu = false; }
        function onHeard(text) { input.insert(input.cursorPosition, (input.text && !input.text.endsWith(" ") ? " " : "") + text); input.forceActiveFocus(); }
        function onPlainPaste() { input.paste(); }
        function onMenuRequest(kind) { win.modelMenu = false; win.openMenu(kind === "attach" ? "attach" : "model"); }
        function onViewChanged() {
            win.modelMenu = false;
            // The other pages have no text box of their own to catch Esc.
            if (Ai.view === "chat") input.forceActiveFocus(); else if (Ai.view !== "history") sheet.forceActiveFocus();
        }
    }

    Item {
        id: sheet
        width: Config.settings.aiWide ? 720 : 480
        Behavior on width { Anim { duration: Theme.anim.slow } }
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 48
        anchors.bottomMargin: 10
        property real slide: win.want ? 0 : 1
        Behavior on slide { AnimInOut { entering: win.want; duration: Theme.anim.slow } }
        x: win.width - width - 10 + slide * (width + 30)
        opacity: win.want ? 1 : 0
        Behavior on opacity { AnimInOut { entering: win.want } }
        Keys.onEscapePressed: { if (Ai.lightbox) Ai.lightbox = null; else if (win.modelMenu) win.modelMenu = false; else if (Ai.view !== "chat") Ai.view = "chat"; else win.dismiss(); }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg + 4
            color: Theme.color.surface
            border.width: 1
            border.color: Theme.color.border
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.55)
                shadowBlur: 0.9
                autoPaddingEnabled: true
            }
        }
        MouseArea { anchors.fill: parent; onClicked: input.forceActiveFocus() }

        // ---- header ----
        Item {
            id: header
            width: parent.width
            height: 52
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "obelisk"; size: 22; color: Theme.color.accent }
            StyledText {
                x: 50
                width: parent.width - 50 - headerTools.width - 24
                anchors.verticalCenter: parent.verticalCenter
                text: Ai.view === "history" ? "Your chats" : Ai.view === "memory" ? "Memory" : Ai.view === "activity" ? "Activity" : Ai.view === "options" ? "Assistant settings" : Ai.view === "mcp" ? "Connections" : Ai.messages.count && Ai.chatTitle ? Ai.chatTitle : "Assistant"
                elide: Text.ElideRight
                font.pixelSize: Theme.font.lg
                font.weight: Font.DemiBold
            }
            Row {
                id: headerTools
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                IconButton { size: 30; icon: "plus"; iconSize: 15; color: Theme.color.textDim; tooltip: "New chat"; onClicked: Ai.reset() }
                IconButton { size: 30; icon: "history"; iconSize: 15; color: Theme.color.textDim; active: Ai.view === "history"; tooltip: "Your chats"; onClicked: Ai.view = Ai.view === "history" ? "chat" : "history" }
                IconButton { size: 30; icon: "bookmark"; iconSize: 15; color: Theme.color.textDim; active: Ai.view === "memory"; tooltip: "What it remembers about you"; onClicked: Ai.view = Ai.view === "memory" ? "chat" : "memory" }
                IconButton { size: 30; icon: "list"; iconSize: 15; color: Theme.color.textDim; active: Ai.view === "activity"; tooltip: "What it has done, with undo"; onClicked: Ai.view = Ai.view === "activity" ? "chat" : "activity" }
                IconButton { size: 30; icon: "gear"; iconSize: 15; color: Theme.color.textDim; active: Ai.view === "options"; tooltip: "Assistant settings"; onClicked: Ai.view = Ai.view === "options" ? "chat" : "options" }
                IconButton { size: 30; icon: win.pinned ? "unpin" : "pin"; iconSize: 15; color: win.pinned ? Theme.color.accent : Theme.color.textDim; active: win.pinned; tooltip: win.pinned ? "Pinned: stays open whatever you do. Click to unpin" : "Pin: keep this open whatever you do"; onClicked: { if (win.pinned) Ui.show("ai"); SettingsUi.set("aiPinned", !win.pinned); } }
                IconButton { size: 30; icon: "close"; iconSize: 15; color: Theme.color.textDim; tooltip: win.pinned ? "Unpin and close. It keeps working" : "Close (Esc). It keeps working"; onClicked: { if (win.pinned) SettingsUi.set("aiPinned", false); Ui.close(); } }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.color.border }
        }

        // ---- conversation ----
        // Every message is built, so the height is exact. (A ListView guesses the height of
        // messages it hasn't built; following the newest line then chased the guess forever.)
        Flickable {
            id: list
            anchors.top: header.bottom
            anchors.bottom: foot.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            clip: true
            visible: Ai.view === "chat"
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: talk.height

            // Stay at the newest line unless the user scrolled up. Moving never changes
            // the height, so this cannot loop.
            property bool follow: true
            function toEnd() { contentY = Math.max(0, contentHeight - height); }
            onMovementStarted: follow = false
            onMovementEnded: follow = atYEnd
            onContentHeightChanged: if (follow) toEnd()
            onHeightChanged: if (follow) toEnd()
            Connections {
                target: Ai.messages
                function onCountChanged() { list.follow = true; Qt.callLater(list.toEnd); }
            }

            Column {
                id: talk
                width: list.width
                topPadding: 10
                spacing: 6
                Repeater {
                    model: Ai.messages
                    delegate: AiMessage {
                        width: talk.width
                        onEdit: text => { input.text = text; input.cursorPosition = input.length; input.forceActiveFocus(); }
                    }
                }
                Item {
                    width: parent.width
                    height: (Ai.busy && Ai.step ? 34 : 8) + (live.visible ? live.height + 8 : 0)
                    AiPeeks { id: live; visible: Ai.busy && Ai.peeks.length > 0; anchors.bottom: parent.bottom; width: parent.width; files: Ai.peeks }
                    Row {
                        visible: Ai.busy && Ai.step !== ""
                        y: 10
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7; height: 7; radius: 4
                            color: Theme.color.accent
                            SequentialAnimation on opacity {
                                running: Ai.busy && win.want
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 600 }
                                NumberAnimation { to: 1; duration: 600 }
                            }
                        }
                        StyledText { width: Math.min(implicitWidth, list.width - 30); text: Ai.step.split("\n")[0] + "…"; maximumLineCount: 1; elide: Text.ElideRight; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
                    }
                }
            }
        }

        // Wheel scrolling, on a plain layer: a MouseArea here would force the arrow pointer on everything below.
        Item {
            visible: list.visible
            anchors.fill: list
            WheelHandler {
                enabled: !Ai.mapHover
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                target: null
                onWheel: w => {
                    const max = Math.max(0, list.contentHeight - list.height);
                    const base = wheelGlide.running ? wheelGlide.to : list.contentY;
                    const pixels = w.pixelDelta.y !== 0;
                    const to = Math.max(0, Math.min(max, base - (pixels ? w.pixelDelta.y : w.angleDelta.y * 1.6)));
                    if (pixels) { wheelGlide.stop(); list.contentY = to; } else { wheelGlide.to = to; wheelGlide.restart(); }
                    list.follow = to >= max - 4;
                }
            }
            NumberAnimation { id: wheelGlide; target: list; property: "contentY"; duration: 180; easing.type: Easing.OutCubic }
        }

        // ---- empty chat ----
        Column {
            visible: Ai.view === "chat" && Ai.messages.count === 0
            anchors.centerIn: list
            width: list.width - 24
            spacing: 14
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "obelisk"; size: 52; color: Theme.color.accent }
            StyledText { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "What can I do for you?"; font.pixelSize: Theme.font.xl; font.weight: Font.DemiBold }
            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Ask anything, drop files here, or let me open apps,\nchange settings and find things." + (Config.settings.aiFullAccess ? "" : "\nI ask before anything risky.")
                color: Theme.color.textDim
            }
            Grid {
                width: parent.width
                columns: 2
                spacing: 8
                Repeater {
                    model: [
                        { icon: "warning", name: "Fix a problem", sub: "Something not working?", fill: "Help me fix this problem: " },
                        { icon: "edit", name: "Write something", sub: "Messages, emails, text", fill: "Help me write " },
                        { icon: "search", name: "Find a file", sub: "I'll look for it", fill: "Find the file " },
                        { icon: "cpu", name: "Check my computer", sub: "Is everything healthy?", ask: "Check my computer's health (temperatures, disk space, memory) and tell me in plain words if anything needs attention." },
                        { icon: "obelisk", name: "Explain", sub: "In simple words", fill: "Explain in simple words: " },
                        { icon: "music", name: "Do it for me", sub: "Volume, music, apps", fill: "Please " }
                    ]
                    Rectangle {
                        id: idea
                        required property var modelData
                        width: (parent.width - 8) / 2
                        height: 58
                        radius: Theme.radius.lg
                        color: ideaMouse.containsMouse ? Theme.color.surface3 : Theme.color.surface2
                        border.width: 1
                        border.color: Theme.color.border
                        Behavior on color { HoverColor { entering: ideaMouse.containsMouse } }
                        Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: idea.modelData.icon; size: 18; color: Theme.color.accent }
                        Column {
                            x: 44
                            width: parent.width - 52
                            anchors.verticalCenter: parent.verticalCenter
                            StyledText { width: parent.width; text: idea.modelData.name; font.weight: Font.Medium; elide: Text.ElideRight }
                            StyledText { width: parent.width; text: idea.modelData.sub; font.pixelSize: Theme.font.xs; color: Theme.color.textDim; elide: Text.ElideRight }
                        }
                        MouseArea {
                            id: ideaMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (idea.modelData.ask) win.submit(idea.modelData.ask);
                                else { input.text = idea.modelData.fill; input.cursorPosition = input.length; input.forceActiveFocus(); }
                            }
                        }
                    }
                }
            }
        }

        // Back to the newest line after scrolling up.
        Rectangle {
            visible: Ai.view === "chat" && !list.follow && Ai.messages.count > 0
            anchors.horizontalCenter: list.horizontalCenter
            anchors.bottom: list.bottom
            anchors.bottomMargin: 6
            width: 34
            height: 34
            radius: 17
            z: 5
            color: newestMouse.containsMouse ? Theme.color.accentSoft : Theme.color.surface3
            border.width: 1
            border.color: Theme.color.border
            Behavior on color { HoverColor { entering: newestMouse.containsMouse } }
            Icon { anchors.centerIn: parent; name: "chevronDown"; size: 17 }
            MouseArea { id: newestMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { list.follow = true; list.toEnd(); } }
        }

        AiHistory { visible: Ai.view === "history"; anchors.fill: list; anchors.topMargin: 8; anchors.bottomMargin: -foot.height }
        AiMemory { visible: Ai.view === "memory"; anchors.fill: list; anchors.topMargin: 16; anchors.bottomMargin: -foot.height }
        AiActivity { visible: Ai.view === "activity"; anchors.fill: list; anchors.topMargin: 12; anchors.bottomMargin: -foot.height }
        AiMcp { visible: Ai.view === "mcp"; anchors.fill: list; anchors.topMargin: 16; anchors.bottomMargin: -foot.height }
        AiOptions { visible: Ai.view === "options"; anchors.fill: list; anchors.topMargin: 16; anchors.bottomMargin: -foot.height }

        // ---- "/" skills, above the message box ----
        Rectangle {
            id: slash
            readonly property var typed: input.text.match(/^\/([A-Za-z0-9_-]*)$/)
            readonly property var matches: {
                if (!typed) return [];
                const q = typed[1].toLowerCase();
                const starts = Ai.skills.filter(s => s.name.toLowerCase().startsWith(q));
                return starts.concat(Ai.skills.filter(s => !s.name.toLowerCase().startsWith(q) && s.name.toLowerCase().includes(q)));
            }
            property int current: 0
            property bool hidden: false
            onTypedChanged: { current = 0; hidden = false; }
            function choose(name) { input.text = "/" + name + " "; input.cursorPosition = input.length; input.forceActiveFocus(); }
            function key(e) {
                if (!visible) return false;
                if (e.key === Qt.Key_Down) current = (current + 1) % matches.length;
                else if (e.key === Qt.Key_Up) current = (current + matches.length - 1) % matches.length;
                else if (e.key === Qt.Key_Escape) hidden = true;
                else if (e.key === Qt.Key_Tab) choose(matches[current].name);
                // Enter on a name typed in full sends it.
                else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && matches[current].name !== typed[1]) choose(matches[current].name);
                else return false;
                return true;
            }
            z: 20
            visible: matches.length > 0 && !hidden && Ai.view === "chat"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: foot.top
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: Math.min(6, matches.length) * 46 + 12
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Theme.color.border
            ListView {
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: slash.matches
                currentIndex: slash.current
                highlightMoveDuration: 0
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 46
                    radius: Theme.radius.md
                    color: index === slash.current ? Theme.color.surface3 : "transparent"
                    Column {
                        x: 10
                        width: parent.width - 20
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText { width: parent.width; text: "/" + row.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight; font.weight: Font.DemiBold; font.pixelSize: Theme.font.sm }
                        StyledText { width: parent.width; text: row.modelData.about; textFormat: Text.PlainText; maximumLineCount: 1; elide: Text.ElideRight; font.pixelSize: Theme.font.xs; color: Theme.color.textDim }
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: slash.current = row.index; onClicked: slash.choose(row.modelData.name) }
                }
            }
        }

        // ---- questions, attachments, typing ----
        Column {
            id: foot
            visible: Ai.view === "chat"
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            x: 12
            width: parent.width - 24
            spacing: 8

            Repeater {
                model: Ai.questions
                Rectangle {
                    id: q
                    required property string qid
                    required property string title
                    required property string detail
                    required property string body
                    required property bool browser
                    required property int index
                    visible: index === 0
                    width: foot.width
                    height: qc.implicitHeight + 24
                    radius: Theme.radius.lg
                    color: Theme.color.surface2
                    border.width: 1
                    border.color: Theme.color.accent
                    Column {
                        id: qc
                        x: 12
                        y: 12
                        width: parent.width - 24
                        spacing: 8
                        StyledText { text: "Allow this?  " + q.title; font.weight: Font.DemiBold }
                        StyledText { visible: text !== ""; width: parent.width; text: q.detail; textFormat: Text.PlainText; wrapMode: Text.Wrap; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
                        Rectangle {
                            width: parent.width
                            height: Math.min(140, full.implicitHeight + 16)
                            radius: Theme.radius.sm
                            color: Theme.color.base
                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                contentHeight: full.implicitHeight
                                TextEdit {
                                    id: full
                                    width: parent.width
                                    readOnly: true
                                    textFormat: TextEdit.PlainText
                                    wrapMode: TextEdit.WrapAnywhere
                                    text: q.body
                                    color: Theme.color.text
                                    font.family: Theme.font.mono
                                    font.pixelSize: Theme.font.sm
                                }
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            spacing: 8
                            Chip { label: "No"; icon: "close"; onClicked: Ai.answer(q.qid, false) }
                            Chip { visible: q.browser; label: "Allow browsing in this chat"; onClicked: Ai.answer(q.qid, true, true) }
                            Chip { label: "Allow"; icon: "check"; on: true; onClicked: Ai.answer(q.qid, true) }
                        }
                    }
                }
            }

            StyledText {
                visible: Ai.note !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Ai.note
                font.pixelSize: Theme.font.xs
                color: Theme.color.textFaint
            }

            // What will be sent along with the next message.
            Rectangle {
                visible: Ai.files.length > 0 || Ai.selection !== ""
                width: parent.width
                height: att.implicitHeight + 20
                radius: Theme.radius.lg
                color: Theme.color.surface2
                border.width: 1
                border.color: Theme.color.border
                readonly property bool pictures: Ai.files.length > 0 && Ai.files.every(f => win.isImage(f))
                Column {
                    id: att
                    x: 10
                    y: 10
                    width: parent.width - 20
                    spacing: 8
                    Flow {
                        visible: Ai.files.length > 0
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: Ai.files
                            ClippingRectangle {
                                id: file
                                required property string modelData
                                readonly property bool picture: win.isImage(modelData)
                                readonly property string name: modelData.split("/").pop()
                                width: picture ? 96 : Math.min(att.width, fileName.implicitWidth + 62)
                                height: picture ? 68 : 32
                                radius: Theme.radius.md
                                color: Theme.color.surface3
                                Image { visible: file.picture; anchors.fill: parent; source: file.picture ? "file://" + file.modelData.split("/").map(encodeURIComponent).join("/") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 200 }
                                Icon { visible: !file.picture; x: 9; anchors.verticalCenter: parent.verticalCenter; name: "paperclip"; size: 14; color: Theme.color.textDim }
                                StyledText { id: fileName; visible: !file.picture; x: 29; width: Math.min(implicitWidth, file.width - 58); anchors.verticalCenter: parent.verticalCenter; text: file.name; elide: Text.ElideMiddle; font.pixelSize: Theme.font.sm }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.top: file.picture ? parent.top : undefined
                                    anchors.verticalCenter: file.picture ? undefined : parent.verticalCenter
                                    anchors.margins: 4
                                    width: 20; height: 20; radius: 10
                                    color: Qt.rgba(0, 0, 0, 0.6)
                                    Icon { anchors.centerIn: parent; name: "close"; size: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ai.removeFile(file.modelData) }
                                }
                            }
                        }
                    }
                    Item {
                        visible: Ai.selection !== ""
                        width: parent.width
                        height: quote.implicitHeight
                        StyledText {
                            id: quote
                            width: parent.width - 28
                            text: "“" + Ai.selection + "”"
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            font.pixelSize: Theme.font.sm
                            color: Theme.color.textDim
                        }
                        IconButton { anchors.right: parent.right; size: 22; icon: "close"; iconSize: 11; tooltip: "Remove"; onClicked: Ai.selection = "" }
                    }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Ai.selection ? [["Explain", "Explain this in simple words."], ["Summarise", "Summarise this briefly."], ["Translate", "Translate this into English (if it is already English, into Finnish)."], ["Fix writing", "Fix the spelling and grammar. Reply with only the corrected text."], ["Write a reply", "Write a short friendly reply to this."]]
                                 : Ai.files.every(f => win.isImage(f)) ? [["What is this?", "What am I looking at here?"], ["Help with this error", "Something is wrong here. What is it and how do I fix it?"], ["Read the text", "Write out the text in this picture."]]
                                 : [["Summarise", "Summarise this briefly in plain words."], ["Explain", "Explain what this is in simple words."]]
                            Chip {
                                required property var modelData
                                label: modelData[0]
                                onClicked: win.submit(modelData[1])
                            }
                        }
                    }
                }
            }

            // A standing reminder while nothing asks first.
            Rectangle {
                visible: false
                width: parent.width
                height: 30
                radius: Theme.radius.lg
                color: Qt.alpha(Theme.color.danger, fullMouse.containsMouse ? 0.24 : 0.14)
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "warning"; size: 13; color: Theme.color.danger }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Full access is on · click to turn off"; font.pixelSize: Theme.font.sm }
                }
                MouseArea { id: fullMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: SettingsUi.set("aiFullAccess", false) }
            }

            // Listening / writing it down.
            Rectangle {
                visible: Ai.recording || Ai.writing
                width: parent.width
                height: 36
                radius: Theme.radius.lg
                color: Qt.alpha(Ai.recording ? Theme.color.danger : Theme.color.accent, 0.16)
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: Ai.recording ? Theme.color.danger : Theme.color.accent
                        SequentialAnimation on opacity {
                            running: (Ai.recording || Ai.writing) && win.want
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.2; duration: 500 }
                            NumberAnimation { to: 1; duration: 500 }
                        }
                    }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: Ai.recording ? "Listening… click the microphone again when you're done" : "Writing down what you said…"; font.pixelSize: Theme.font.sm }
                }
            }

            Rectangle {
                id: composer
                width: parent.width
                height: typing.height + 26
                radius: 20
                color: Theme.color.surface2
                border.width: 1
                border.color: input.activeFocus ? Qt.alpha(Theme.color.accent, 0.5) : Theme.color.border
                Behavior on border.color { CAnim {} }
                Behavior on height { Anim { duration: Theme.anim.fast } }
                Flickable {
                    id: typing
                    x: 18
                    y: 13
                    width: parent.width - 18 - 54
                    height: Math.min(130, Math.max(22, input.implicitHeight))
                    clip: true
                    contentHeight: Math.max(22, input.implicitHeight)
                    TextEdit {
                        id: input
                        y: Math.max(0, (typing.height - implicitHeight) / 2)
                        width: typing.width
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        color: Theme.color.text
                        selectionColor: Qt.alpha(Theme.color.accent, 0.45)
                        font.family: Theme.font.family
                        font.pixelSize: Config.settings.aiTextSize
                        onCursorRectangleChanged: typing.contentY = Math.max(0, Math.min(Math.max(0, implicitHeight - typing.height), cursorRectangle.y + cursorRectangle.height - typing.height))
                        function takeHint() { text = Ai.suggestion; cursorPosition = length; forceActiveFocus(); }
                        Keys.onPressed: e => {
                            if (slash.key(e)) { e.accepted = true; return; }
                            if (e.key === Qt.Key_Escape) { if (win.modelMenu) win.modelMenu = false; else win.dismiss(); e.accepted = true; }
                            else if (e.matches(StandardKey.Paste)) { Ai.paste(); e.accepted = true; }
                            else if (e.key === Qt.Key_N && (e.modifiers & Qt.ControlModifier)) { Ai.reset(); e.accepted = true; }
                            else if (e.key === Qt.Key_Up && !input.text) { const t = win.lastSent(); if (t) { input.text = t; input.cursorPosition = input.length; } e.accepted = true; }
                            else if (e.key === Qt.Key_Right && !e.modifiers && hint.offer) { takeHint(); e.accepted = true; }
                            else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) { win.submit(); e.accepted = true; }
                        }
                        // The assistant's guess at your next message; the right arrow takes it.
                        Row {
                            id: hint
                            readonly property bool offer: Ai.suggestion !== "" && !input.text && !input.preeditText
                            visible: !input.text && !input.preeditText
                            spacing: 8
                            StyledText {
                                width: Math.min(implicitWidth, typing.width - (arrow.visible ? arrow.width + 8 : 0))
                                text: Ai.suggestion || "Ask or tell me something…"
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                color: Theme.color.textFaint
                            }
                            Rectangle {
                                id: arrow
                                visible: hint.offer
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22; height: 17; radius: 5
                                color: arrowMouse.containsMouse ? Theme.color.accentSoft : Theme.color.surface3
                                StyledText { anchors.centerIn: parent; text: "→"; font.pixelSize: 11; color: Theme.color.textDim }
                                MouseArea { id: arrowMouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: input.takeHint() }
                                Tooltip { text: "Use this (→)"; show: arrowMouse.containsMouse }
                            }
                        }
                    }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 9
                    width: 30
                    height: 30
                    radius: 15
                    readonly property bool ready: Ai.busy || input.text.trim() !== "" || Ai.selection !== "" || Ai.files.length > 0
                    color: !ready ? Theme.color.surface3 : sendMouse.containsMouse ? Qt.lighter(Theme.color.accent, 1.12) : Theme.color.accent
                    scale: sendMouse.pressed ? 0.92 : 1
                    Behavior on scale { Anim { duration: Theme.anim.fast } }
                    Behavior on color { CAnim {} }
                    Icon { anchors.centerIn: parent; name: Ai.busy ? "stopSquare" : "send"; size: 14; strokeWidth: 2.4; color: parent.ready ? Theme.color.accentText : Theme.color.textFaint }
                    MouseArea { id: sendMouse; anchors.fill: parent; hoverEnabled: true; enabled: parent.ready; cursorShape: parent.ready ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: Ai.busy ? Ai.stop() : win.submit() }
                    Tooltip { text: Ai.busy ? "Stop" : "Send (Enter)"; show: sendMouse.containsMouse; pressed: sendMouse.pressed }
                }
            }

            // Everything else sits under the box.
            Item {
                id: tools
                width: parent.width
                height: 34
                Row {
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0
                    IconButton { size: 32; icon: "plus"; iconSize: 17; color: Theme.color.textDim; active: win.modelMenu && win.menuKind === "attach"; tooltip: "Add a file, a picture or some text"; onClicked: win.openMenu("attach") }
                    Item {
                        width: 32; height: 32
                        IconButton { anchors.fill: parent; size: 32; icon: "plug"; iconSize: 16; color: Ai.mcpActive > 0 ? Theme.color.accent : Theme.color.textDim; active: Ai.view === "mcp"; tooltip: Ai.mcpActive > 0 ? Ai.mcpActive + " connection" + (Ai.mcpActive === 1 ? "" : "s") + " on. Manage them" : "Connections (MCP): add abilities"; onClicked: Ai.view = Ai.view === "mcp" ? "chat" : "mcp" }
                        Rectangle {
                            visible: Ai.mcpActive > 0
                            x: 19; y: 3
                            width: 14; height: 14; radius: 7
                            color: Theme.color.accent
                            StyledText { anchors.centerIn: parent; text: Ai.mcpActive; font.pixelSize: 9; font.weight: Font.Bold; color: Theme.color.accentText }
                        }
                    }
                    IconButton { size: 32; icon: "mic"; iconSize: 16; color: Ai.recording ? Theme.color.danger : Theme.color.textDim; active: Ai.recording; tooltip: Ai.recording ? "Stop listening" : "Speak instead of typing (English)"; onClicked: Ai.mic() }
                }
                // Model and how hard it thinks, in one place.
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: modeRow.implicitWidth + 22
                    height: 30
                    radius: 15
                    color: win.modelMenu && win.menuKind === "model" || modeMouse.containsMouse ? Theme.color.surface3 : "transparent"
                    Behavior on color { HoverColor { entering: modeMouse.containsMouse } }
                    Behavior on width { Anim { duration: Theme.anim.fast } }
                    Row {
                        id: modeRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { visible: Ai.provider === "local"; anchors.verticalCenter: parent.verticalCenter; name: "lock"; size: 12; color: Theme.color.textDim }
                        StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 150); elide: Text.ElideRight; text: Ai.modelName; font.pixelSize: Theme.font.sm; font.weight: Font.Medium; color: Theme.color.text }
                        StyledText { visible: Ai.levels.length > 0; anchors.verticalCenter: parent.verticalCenter; text: Ai.effortName; font.pixelSize: Theme.font.sm; color: Theme.color.textDim }
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevronDown"; size: 11; color: Theme.color.textFaint; rotation: win.modelMenu && win.menuKind === "model" ? 180 : 0; Behavior on rotation { Anim {} } }
                    }
                    MouseArea { id: modeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.openMenu("model") }
                }
            }
        }

        MouseArea { anchors.fill: parent; z: 8; visible: win.modelMenu; onClicked: win.modelMenu = false }
        Rectangle {
            id: menu
            z: 9
            visible: opacity > 0.01
            opacity: win.modelMenu && Ai.view === "chat" ? 1 : 0
            Behavior on opacity { Anim { duration: Theme.anim.fast } }
            readonly property bool attach: win.menuKind === "attach"
            readonly property bool local: Ai.provider === "local"
            readonly property bool listy: Ai.provider === "codex" || Ai.provider === "agy"
            readonly property var listed: Ai.provider === "codex" ? Ai.models.codex : Ai.models.agy
            readonly property real modelsH: local ? 0 : listy ? Math.min(Math.max(1, listed.length) * 32, 160) : 34
            x: attach ? 14 : parent.width - width - 14
            y: parent.height - 12 - tools.height - 8 - composer.height - 8 - height + (win.modelMenu ? 0 : 6)
            Behavior on y { Anim { duration: Theme.anim.fast } }
            width: attach ? 250 : 332
            height: attach ? listCol.implicitHeight + 12 : thinking.visible ? thinking.y + thinking.implicitHeight + 10 : picker.y + modelsH + 12
            Behavior on width { Anim { duration: Theme.anim.fast } }
            Behavior on height { Anim { duration: Theme.anim.med; easing.type: Easing.OutCubic } }
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Theme.color.islandEdgeLit
            clip: true
            MouseArea { anchors.fill: parent }

            // ---- brain: a sliding segmented choice ----
            Item {
                visible: !menu.attach
                x: 12; y: 12; width: parent.width - 24; height: 32
                Rectangle { anchors.fill: parent; radius: 16; color: Theme.color.surface3 }
                Rectangle {
                    id: seg
                    readonly property int at: Math.max(0, Ai.providers.findIndex(m => m.id === Ai.provider))
                    x: 3 + at * (parent.width - 6) / Ai.providers.length
                    y: 3
                    width: (parent.width - 6) / Ai.providers.length
                    height: 26
                    radius: 13
                    color: Theme.color.accentSoft
                    border.width: 1
                    border.color: Qt.alpha(Theme.color.accent, 0.5)
                    Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
                    Behavior on width { Anim { duration: Theme.anim.fast } }
                }
                Row {
                    x: 3; y: 3
                    Repeater {
                        model: Ai.providers
                        Item {
                            id: segItem
                            required property var modelData
                            readonly property bool on: Ai.provider === modelData.id
                            width: (parent.parent.width - 6) / Ai.providers.length
                            height: 26
                            StyledText {
                                anchors.centerIn: parent
                                text: segItem.modelData.name
                                font.pixelSize: Theme.font.sm
                                font.weight: segItem.on ? Font.DemiBold : Font.Normal
                                color: segItem.on ? Theme.color.text : segMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                            }
                            MouseArea {
                                id: segMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SettingsUi.set("aiProvider", segItem.modelData.id)
                            }
                        }
                    }
                }
            }
            StyledText {
                id: about
                visible: !menu.attach
                x: 14; y: 52; width: parent.width - 28
                text: Ai.modelAbout
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.font.sm
                color: Theme.color.textDim
            }

            // ---- the models of that brain ----
            Item {
                id: picker
                visible: !menu.attach && !menu.local
                x: 12
                y: about.y + about.implicitHeight + 10
                width: parent.width - 24
                height: menu.modelsH
                Flow {
                    visible: !menu.listy
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: Ai.claudeModels
                        Chip { required property var modelData; label: modelData.name; on: Config.settings.aiMode === modelData.id; onClicked: SettingsUi.set("aiMode", modelData.id) }
                    }
                }
                Flickable {
                    id: modelFlick
                    visible: menu.listy
                    anchors.fill: parent
                    clip: true
                    contentHeight: modelColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    SmoothWheel { view: modelFlick }
                    Column {
                        id: modelColumn
                        width: parent.width
                        StyledText { visible: menu.listed.length === 0; width: parent.width; height: 32; verticalAlignment: Text.AlignVCenter; text: "Loading the model list…"; color: Theme.color.textFaint; font.pixelSize: Theme.font.sm }
                        Repeater {
                            model: menu.listed
                            Rectangle {
                                id: row
                                required property var modelData
                                readonly property bool on: (Ai.provider === "codex" ? Ai.codexModel : Ai.agyModel)?.id === modelData.id
                                width: modelColumn.width
                                height: 32
                                radius: Theme.radius.md
                                color: rowMouse.containsMouse ? Theme.color.hover : row.on ? Theme.color.accentSoft : "transparent"
                                Behavior on color { HoverColor { entering: rowMouse.containsMouse } }
                                StyledText { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; text: row.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight; font.weight: row.on ? Font.DemiBold : Font.Normal }
                                Icon { visible: row.on; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 14; color: Theme.color.accent }
                                MouseArea { id: rowMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: SettingsUi.set(Ai.provider === "codex" ? "aiCodexModel" : "aiAgyModel", row.modelData.id) }
                            }
                        }
                    }
                }
            }
            AiThinking { id: thinking; visible: !menu.attach && !menu.local && Ai.levels.length > 0; y: picker.y + picker.height + 10; width: parent.width }

            // ---- attach ----
            Column {
                id: listCol
                visible: menu.attach
                x: 6
                y: 6
                width: parent.width - 12
                Repeater {
                    model: win.attachItems
                    Rectangle {
                        id: choice
                        required property var modelData
                        width: listCol.width
                        height: 38
                        radius: Theme.radius.md
                        color: choiceMouse.containsMouse ? Theme.color.hover : "transparent"
                        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: choice.modelData.icon; size: 15; color: Theme.color.textDim }
                        StyledText { x: 36; anchors.verticalCenter: parent.verticalCenter; text: choice.modelData.name; font.weight: Font.Medium }
                        MouseArea {
                            id: choiceMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { win.modelMenu = false; choice.modelData.run(); }
                        }
                    }
                }
            }
        }

        // A picture shown large.
        Rectangle {
            id: lightbox
            z: 30
            property var cur: null
            visible: opacity > 0.01
            opacity: Ai.lightbox ? 1 : 0
            anchors.fill: parent
            radius: Theme.radius.lg + 4
            color: Qt.rgba(0.04, 0.04, 0.05, 0.98)
            Behavior on opacity { Anim { duration: Theme.anim.med } }
            Connections { target: Ai; function onLightboxChanged() { if (Ai.lightbox) lightbox.cur = Ai.lightbox; } }
            MouseArea { anchors.fill: parent; onClicked: Ai.lightbox = null }
            Image {
                id: big
                anchors.fill: parent
                anchors.margins: 20
                anchors.topMargin: 64
                anchors.bottomMargin: lightbox.cur?.caption ? 64 : 40
                source: lightbox.cur?.file ? "file://" + lightbox.cur.file.split("/").map(encodeURIComponent).join("/") : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                scale: Ai.lightbox ? 1 : 0.94
                Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }
            StyledText {
                visible: !!lightbox.cur?.caption
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 22
                width: parent.width - 60
                horizontalAlignment: Text.AlignHCenter
                text: lightbox.cur?.caption ?? ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Theme.color.textDim
            }
            Row {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 14
                spacing: 4
                IconButton { size: 34; icon: "open"; iconSize: 16; tooltip: "Open in the image viewer"; onClicked: { Ui.close(); Qt.openUrlExternally("file://" + lightbox.cur.file.split("/").map(encodeURIComponent).join("/")); } }
                IconButton { size: 34; icon: "copy"; iconSize: 16; tooltip: "Copy the picture"; onClicked: { Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", lightbox.cur.file]); Ai.note = "Picture copied."; Ai.lightbox = null; } }
                IconButton { size: 34; icon: "download"; iconSize: 16; tooltip: "Save to Pictures/Assistant"; onClicked: { Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/Pictures/Assistant\" && cp -n \"$1\" \"$HOME/Pictures/Assistant/picture-$(date +%Y%m%d-%H%M%S).png\"", "sh", lightbox.cur.file]); Ai.note = "Saved in Pictures, in the folder “Assistant”."; Ai.lightbox = null; } }
                IconButton { size: 34; icon: "close"; iconSize: 16; tooltip: "Close (Esc)"; onClicked: Ai.lightbox = null }
            }
        }

        // Drag files or pictures onto the panel.
        DropArea {
            id: dropping
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: d => {
                if (!d.hasUrls) return;
                Ai.addFiles(d.urls.map(u => String(u)).filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.slice(7))));
                Ai.view = "chat";
                d.accept(Qt.CopyAction);
            }
        }
        Rectangle {
            z: 10
            visible: dropping.containsDrag
            anchors.fill: parent
            radius: Theme.radius.lg + 4
            color: Qt.rgba(0.05, 0.05, 0.06, 0.85)
            border.width: 2
            border.color: Theme.color.accent
            Column {
                anchors.centerIn: parent
                spacing: 10
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "paperclip"; size: 34; color: Theme.color.accent }
                StyledText { text: "Drop to attach"; font.pixelSize: Theme.font.lg; font.weight: Font.DemiBold }
            }
        }
    }
}
