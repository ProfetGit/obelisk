import QtQuick

// Mouse-wheel scrolling for a Flickable: a good step per notch, eased, and it keeps
// adding up while the wheel keeps turning. Put it inside the Flickable and set `view`.
WheelHandler {
    id: root
    property Flickable view
    property real step: 1.6
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null
    property NumberAnimation glide: NumberAnimation { target: root.view; property: "contentY"; duration: 180; easing.type: Easing.OutCubic }
    onWheel: w => {
        if (!view) return;
        // A list that lost or gained rows at its start no longer begins at 0.
        const min = view.originY, max = min + Math.max(0, view.contentHeight - view.height);
        const base = glide.running ? glide.to : view.contentY;
        const pixels = w.pixelDelta.y !== 0;
        const to = Math.max(min, Math.min(max, base - (pixels ? w.pixelDelta.y : w.angleDelta.y * step)));
        if (pixels) { glide.stop(); view.contentY = to; }
        else { glide.to = to; glide.restart(); }
    }
}
