import QtQuick
import QtQuick.Effects

// The Obelisk wallpaper behind the lock screen: the generated scene (same shader as
// the desktop, calmer frame rate), a still picture, or the plain base colour.
Item {
    id: root
    property var st: null              // lock-state.qml object, or null
    property bool awake: false
    property bool moving: true

    readonly property string kind: st ? st.kind : "none"
    readonly property bool canShade: GraphicsInfo.api !== GraphicsInfo.Software

    Rectangle {
        anchors.fill: parent
        color: root.st ? root.st.base : "#0b0b0e"
    }

    // Drawn at a third of the size into a texture and scaled up: soft anyway, a ninth of the cost.
    Item {
        id: flow
        visible: root.kind === "flow" && root.canShade
        width: Math.ceil(root.width / 3)
        height: Math.ceil(root.height / 3)
        scale: 3
        transformOrigin: Item.TopLeft
        layer.enabled: visible
        layer.smooth: true

        ShaderEffect {
            id: shader
            anchors.fill: parent
            property real time: 0
            property real mode: root.st ? root.st.mode : 0
            property real seed: 3.7
            property size res: Qt.size(width, height)
            property color colA: root.st ? root.st.colA : "#7d8494"
            property color colB: root.st ? root.st.colB : "#2a2d36"
            property color base: root.st ? root.st.base : "#0b0b0e"
            fragmentShader: flow.visible ? Qt.resolvedUrl("flow.frag.qsb") : ""
            Component.onCompleted: time = (Date.now() / 1000) % 600
        }

        // About 30 updates a second: the scene drifts slowly, and a lock screen can sit for hours.
        property real acc: 0
        FrameAnimation {
            running: flow.visible && root.moving && (root.st ? root.st.motion : true)
            onTriggered: {
                flow.acc += Math.min(frameTime, 0.1);
                if (flow.acc < 1 / 30) return;
                shader.time += flow.acc;
                flow.acc = 0;
            }
        }
    }

    Image {
        id: picture
        anchors.fill: parent
        visible: false
        source: root.kind === "image" && root.st ? root.st.image : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: Math.min(root.width, 2560)
    }
    MultiEffect {
        anchors.fill: parent
        source: picture
        visible: picture.status === Image.Ready
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: root.awake ? 0.75 : 0.25
        saturation: -0.1
        Behavior on blur { NumberAnimation { duration: 560; easing.type: Easing.OutCubic } }
    }

    // Matte scrim: light while idle, deeper behind the password card.
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.awake ? 0.52 : (root.kind === "image" ? 0.34 : 0.18)
        Behavior on opacity { NumberAnimation { duration: 560; easing.type: Easing.OutCubic } }
    }
    // Soft vignette so the clock and the card always read.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.25) }
            GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.45) }
        }
    }
}
