import QtQuick
import QtMultimedia
import QtQuick.Effects
import qs.services

// One wallpaper, whatever its kind. `ready` once it has something to show.
Item {
    id: root
    property string source
    property bool animate: true
    readonly property string kind: source ? Wallpaper.kindOf(source) : ""
    readonly property var preset: kind === "flow" ? Wallpaper.preset(source) : null
    readonly property bool ready: loader.item?.ready ?? false

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: root.kind === "flow" ? flowComp
            : root.kind === "gif" ? gifComp
            : root.kind === "video" ? videoComp
            : root.kind === "image" ? imageComp : null
    }

    // How a picture meets the screen (Windows' "Choose a fit").
    readonly property string fit: Config.settings.wallpaperFit
    readonly property int fillMode: fit === "fit" ? Image.PreserveAspectFit
        : fit === "stretch" ? Image.Stretch
        : fit === "center" ? Image.Pad
        : fit === "tile" ? Image.Tile
        : Image.PreserveAspectCrop
    // Fit / Center leave bars: fill them with a soft, dark, blurred copy instead of flat black.
    readonly property bool bars: fit === "fit" || fit === "center"

    Component {
        id: imageComp
        Item {
            readonly property bool ready: img.status === Image.Ready
            Backdrop { src: root.source; on: root.bars }
            Image {
                id: img
                anchors.fill: parent
                source: "file://" + root.source
                fillMode: root.fillMode
                // Center and Tile show the picture at its own size.
                sourceSize: root.fit === "center" || root.fit === "tile" ? undefined : Qt.size(root.width, root.height)
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                asynchronous: true
                cache: false
                smooth: true
            }
        }
    }

    Component {
        id: gifComp
        Item {
            readonly property bool ready: gif.status === AnimatedImage.Ready
            Backdrop { src: root.source; on: root.bars }
            AnimatedImage {
                id: gif
                anchors.fill: parent
                source: "file://" + root.source
                fillMode: root.fillMode
                asynchronous: true
                cache: false
                playing: root.animate
            }
        }
    }

    Component {
        id: videoComp
        Item {
            readonly property bool ready: player.mediaStatus === MediaPlayer.BufferedMedia || player.playbackState === MediaPlayer.PlayingState
            MediaPlayer {
                id: player
                source: "file://" + root.source
                loops: MediaPlayer.Infinite
                videoOutput: out
                audioOutput: null
                Component.onCompleted: if (root.animate) play()
            }
            Connections {
                target: root
                function onAnimateChanged() { if (root.animate) player.play(); else player.pause(); }
            }
            VideoOutput {
                id: out
                anchors.fill: parent
                fillMode: root.fit === "stretch" ? VideoOutput.Stretch : root.fit === "fill" ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
            }
        }
    }

    // Drawn at a third of the size and scaled up: the scene is soft anyway, and it costs a ninth.
    Component {
        id: flowComp
        Item {
            id: flowItem
            readonly property bool ready: true
            readonly property bool moving: root.animate && Config.settings.wallpaperMotion
            readonly property int fps: Config.settings.wallpaperFps
            ShaderEffect {
                id: shader
                width: Math.ceil(parent.width / 3)
                height: Math.ceil(parent.height / 3)
                scale: 3
                transformOrigin: Item.TopLeft
                property real time: 0
                property real mode: root.preset?.mode ?? 0
                property real seed: 3.7
                property size res: Qt.size(width, height)
                property color colA: root.preset?.a ?? "#7d8494"
                property color colB: root.preset?.b ?? "#2a2d36"
                property color base: root.preset?.base ?? "#0b0b0e"
                fragmentShader: Qt.resolvedUrl("shaders/flow.frag.qsb")
                Component.onCompleted: time = (Date.now() / 1000) % 600
            }
            // Every screen frame (fps 0), or about `fps` updates a second. On a 165 Hz
            // screen 120 can't be even, so frames alternate 1 and 2 refreshes long;
            // the motion is slow enough that this doesn't show.
            property real acc: 0
            property real pending: 0
            FrameAnimation {
                running: flowItem.moving
                onTriggered: {
                    const dt = Math.min(frameTime, 0.1);
                    if (flowItem.fps <= 0) { shader.time += dt; return; }
                    const period = 1 / flowItem.fps;
                    flowItem.pending += dt;
                    flowItem.acc += dt;
                    if (flowItem.acc + 0.0005 < period) return;
                    flowItem.acc = Math.min(flowItem.acc - period, period);
                    shader.time += flowItem.pending;
                    flowItem.pending = 0;
                }
            }
        }
    }
}
