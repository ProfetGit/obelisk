import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs.theme
import qs.services
import qs.components

Popout {
    id: root
    name: "music"
    cardWidth: 372

    onWantChanged: if (want) Media.refreshAlbums()

    function formatTime(sec) {
        const s = Math.max(0, Math.floor(sec || 0));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    // ---- Now playing: the cover, blurred, lights the whole card ---------------
    ClippingRectangle {
        width: parent.width
        height: hero.implicitHeight + 28
        radius: Theme.radius.lg
        color: Theme.color.surface2

        Image {
            id: backdrop
            anchors.fill: parent
            source: Media.art
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            visible: backdrop.status === Image.Ready
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.2
            autoPaddingEnabled: false
            opacity: 0.55
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0.06, 0.06, 0.07, 0.15) }
                GradientStop { position: 0.75; color: Qt.rgba(0.07, 0.07, 0.08, 0.75) }
                GradientStop { position: 1; color: Qt.rgba(0.08, 0.08, 0.09, 0.88) }
            }
        }
        Rectangle { anchors.fill: parent; radius: Theme.radius.lg; color: "transparent"; border.width: 1; border.color: Theme.color.islandEdge }

        Column {
            id: hero
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            Item {
                width: parent.width
                height: 196
                Item {
                    id: stage
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: 184
                    height: 184
                    // The cover steps back a little while paused.
                    scale: coverMouse.pressed ? 0.96 : Media.playing ? 1 : 0.9
                    Behavior on scale { Anim { duration: Theme.anim.slow } }
                    RectangularShadow {
                        anchors.fill: parent
                        offset.y: 8
                        blur: 28
                        spread: -4
                        radius: Theme.radius.lg
                        color: Qt.rgba(0, 0, 0, 0.55)
                    }
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Theme.radius.lg
                        color: Theme.color.surface3
                        Icon { anchors.centerIn: parent; name: "music"; size: 48; color: Theme.color.textFaint; visible: art.status !== Image.Ready }
                        Image {
                            id: art
                            anchors.fill: parent
                            source: Media.art
                            sourceSize: Qt.size(368, 368)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { Anim {} }
                        }
                    }
                    MouseArea {
                        id: coverMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Media.toggle()
                    }
                }
                Column {
                    anchors.right: parent.right
                    spacing: 4
                    IconButton {
                        size: 30
                        icon: "open"
                        iconSize: 15
                        color: Qt.alpha(Theme.color.text, 0.7)
                        tooltip: "Open player"
                        onClicked: { Media.raise(); Ui.close(); }
                    }
                    IconButton {
                        visible: Media.isCadenceActive
                        size: 30
                        icon: Media.liked ? "heartFilled" : "heart"
                        iconSize: 16
                        active: Media.liked
                        color: Media.liked ? Theme.color.accent : Qt.alpha(Theme.color.text, 0.7)
                        tooltip: Media.liked ? "Unlike" : "Like"
                        onClicked: Media.toggleLike()
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 2
                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Media.title || "Nothing playing"
                    font.pixelSize: 17
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: [Media.artist, Media.album].filter(t => t).join("  ·  ")
                    visible: text !== ""
                    color: Qt.alpha(Theme.color.text, 0.65)
                    font.pixelSize: Theme.font.sm
                    elide: Text.ElideRight
                }
            }

            Column {
                width: parent.width
                spacing: 0
                visible: Media.length > 0
                Slider {
                    width: parent.width
                    value: Media.progress
                    dim: !Media.playing
                    enabled: Media.canSeek
                    onMoved: v => Media.seek(v * Media.length)
                }
                Item {
                    width: parent.width
                    height: timeLeft.implicitHeight
                    StyledText {
                        id: timeLeft
                        text: root.formatTime(Media.position)
                        font.pixelSize: 10
                        font.features: { "tnum": 1 }
                        color: Qt.alpha(Theme.color.text, 0.55)
                    }
                    StyledText {
                        anchors.right: parent.right
                        text: root.formatTime(Media.length)
                        font.pixelSize: 10
                        font.features: { "tnum": 1 }
                        color: Qt.alpha(Theme.color.text, 0.55)
                    }
                }
            }

            Item {
                width: parent.width
                height: 48
                Row {
                    anchors.centerIn: parent
                    spacing: 16
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 32
                        icon: "shuffle"
                        iconSize: 16
                        active: Media.shuffle
                        color: Media.shuffle ? Theme.color.accent : Qt.alpha(Theme.color.text, 0.55)
                        tooltip: "Shuffle"
                        onClicked: Media.toggleShuffle()
                    }
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 36
                        icon: "previous"
                        iconSize: 19
                        onClicked: Media.previous()
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48
                        height: 48
                        radius: 24
                        color: Theme.color.text
                        scale: playMouse.pressed ? 0.9 : playMouse.containsMouse ? 1.06 : 1
                        Behavior on scale { Anim { duration: Theme.anim.fast } }
                        Icon {
                            anchors.centerIn: parent
                            name: Media.playing ? "pause" : "play"
                            size: 20
                            color: Theme.color.base
                        }
                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Media.toggle()
                        }
                    }
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 36
                        icon: "next"
                        iconSize: 19
                        onClicked: Media.next()
                    }
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 32
                        icon: Media.loopState === MprisLoopState.Track ? "repeatOne" : "repeat"
                        iconSize: 16
                        active: Media.loopState !== MprisLoopState.None
                        color: Media.loopState !== MprisLoopState.None ? Theme.color.accent : Qt.alpha(Theme.color.text, 0.55)
                        tooltip: Media.loopState === MprisLoopState.Track ? "Repeat one"
                               : Media.loopState === MprisLoopState.Playlist ? "Repeat all" : "Repeat off"
                        onClicked: Media.cycleRepeat()
                    }
                }
            }
        }
    }

    // ---- Volume -------------------------------------------------------------
    Row {
        width: parent.width
        spacing: 10
        FatSlider {
            width: parent.width - 52
            icon: Media.volume <= 0.001 ? "volMute" : Media.volume < 0.4 ? "volLow" : "volHigh"
            value: Media.volume
            dim: Media.volume <= 0.001
            onMoved: v => Media.setVolume(v)
            onIconClicked: Media.toggleMute()
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: 42
            horizontalAlignment: Text.AlignRight
            text: Media.volume <= 0.001 ? "Muted" : Math.round(Media.volume * 100) + "%"
            color: Theme.color.textDim
            font.pixelSize: Theme.font.sm
            font.features: { "tnum": 1 }
        }
    }

    // ---- Quick album / playlist switch --------------------------------------
    Column {
        width: parent.width
        spacing: 8
        visible: Media.isCadenceActive && Media.albums.length > 0

        StyledText {
            leftPadding: 4
            text: "Quick switch"
            font.weight: Font.DemiBold
        }

        Item {
        width: parent.width
        height: 122
        ListView {
            id: shelf
            width: parent.width
            height: 122
            orientation: ListView.Horizontal
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Media.albums

            delegate: Item {
                id: card
                required property var modelData
                readonly property bool current: Media.album !== "" && modelData.title === Media.album
                width: 84
                height: 118

                Column {
                    anchors.fill: parent
                    spacing: 5

                    Rectangle {
                        width: 84
                        height: 84
                        radius: Theme.radius.md
                        color: Theme.color.surface2
                        border.width: card.current ? 1.5 : 1
                        border.color: card.current ? Theme.color.accent : (cardMouse.containsMouse ? Theme.color.islandEdgeLit : Theme.color.border)
                        Behavior on border.color { HoverColor { entering: card.current || cardMouse.containsMouse } }

                        ClippingRectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: Theme.radius.md - 1
                            color: Theme.color.surface3

                            Icon {
                                anchors.centerIn: parent
                                name: "music"
                                size: 22
                                color: Theme.color.textFaint
                                visible: cardArt.status !== Image.Ready
                            }
                            Image {
                                id: cardArt
                                anchors.fill: parent
                                source: card.modelData.art || ""
                                sourceSize: Qt.size(168, 168)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                opacity: status === Image.Ready ? 1 : 0
                                Behavior on opacity { Anim {} }
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0, 0, 0, 0.38)
                                opacity: cardMouse.containsMouse || card.current ? 1 : 0
                                Behavior on opacity { Anim { duration: Theme.anim.fast } }
                                Icon {
                                    anchors.centerIn: parent
                                    name: card.current && !cardMouse.containsMouse ? "music" : "play"
                                    size: 22
                                    color: "white"
                                }
                            }
                        }
                    }

                    StyledText {
                        width: parent.width
                        text: card.modelData.title
                        font.pixelSize: Theme.font.xs
                        font.weight: card.current ? Font.DemiBold : Font.Medium
                        color: card.current ? Theme.color.accent : Theme.color.text
                        elide: Text.ElideRight
                    }
                    StyledText {
                        width: parent.width
                        text: card.modelData.subtitle || ""
                        visible: text !== ""
                        font.pixelSize: 10
                        color: Theme.color.textFaint
                        elide: Text.ElideRight
                    }
                }

                scale: cardMouse.pressed ? 0.96 : 1
                Behavior on scale { Anim { duration: Theme.anim.fast } }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Media.playAlbum(card.modelData.href)
                }
            }
        }
        // Wheel glides the shelf sideways; the edges fade while there is more.
        Item {
            anchors.fill: parent
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                target: null
                onWheel: w => {
                    const d = w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
                    const max = Math.max(0, shelf.contentWidth - shelf.width);
                    const from = glide.running ? glide.to : shelf.contentX;
                    glide.stop();
                    glide.to = Math.max(0, Math.min(max, from - d * 1.2));
                    glide.start();
                }
            }
        }
        NumberAnimation { id: glide; target: shelf; property: "contentX"; duration: Theme.anim.med; easing.type: Easing.OutCubic }
        Rectangle {
            width: 32
            height: 86
            opacity: shelf.contentX > 2 ? 1 : 0
            Behavior on opacity { Anim {} }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.color.surface }
                GradientStop { position: 1; color: Qt.alpha(Theme.color.surface, 0) }
            }
        }
        Rectangle {
            anchors.right: parent.right
            width: 32
            height: 86
            opacity: shelf.contentWidth - shelf.width - shelf.contentX > 2 ? 1 : 0
            Behavior on opacity { Anim {} }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Theme.color.surface, 0) }
                GradientStop { position: 1; color: Theme.color.surface }
            }
        }
        }
    }
}
