import QtQuick
import QtQuick.Effects

// Behind a Fit / Center picture: the same picture as soft, dark colour instead of black bars.
// Blurred at 1/32 size and scaled up smoothly, so even pixel art turns into smooth colour.
Item {
    id: root
    property string src
    property bool on
    readonly property int k: 32
    anchors.fill: parent
    visible: on
    clip: true

    Image {
        id: small
        // A little larger than the screen so the blur's faded rim stays off screen.
        width: Math.ceil(root.width / root.k) + 6
        height: Math.ceil(root.height / root.k) + 6
        source: root.on ? "file://" + root.src : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(width, height)
        asynchronous: true
        cache: false
        smooth: true
        visible: false
    }
    MultiEffect {
        source: small
        width: small.width
        height: small.height
        x: -3 * root.k
        y: -3 * root.k
        scale: root.k
        transformOrigin: Item.TopLeft
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1.0
        blurMax: 32
        blurMultiplier: 1.0
        brightness: -0.3
        saturation: -0.15
        layer.enabled: true
        layer.smooth: true
    }
}
