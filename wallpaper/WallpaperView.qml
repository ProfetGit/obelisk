import QtQuick
import qs.theme
import qs.services

// Shows `source`, crossfading to each new one once it has loaded.
Item {
    id: root
    property string source: Wallpaper.current
    property bool animate: true

    // Two slots: the one in front fades in over the other, then the old one is dropped.
    property bool frontIsA: true
    readonly property WallLayer front: frontIsA ? a : b
    readonly property WallLayer back: frontIsA ? b : a

    function swap() {
        if (front.source === source) return;
        if (front.source === "") { front.source = source; return; }
        const next = back, prev = front;
        frontIsA = !frontIsA;
        next.z = 1; prev.z = 0;
        next.opacity = 0;
        next.source = source;
        if (next.ready) fadeIn.restart();
    }
    onSourceChanged: swap()
    Component.onCompleted: swap()

    WallLayer {
        id: a
        anchors.fill: parent
        animate: root.animate && root.front === a
        onReadyChanged: if (ready && root.front === a) fadeIn.restart()
    }
    WallLayer {
        id: b
        anchors.fill: parent
        animate: root.animate && root.front === b
        onReadyChanged: if (ready && root.front === b) fadeIn.restart()
    }

    SequentialAnimation {
        id: fadeIn
        NumberAnimation {
            target: root.front
            property: "opacity"
            to: 1
            duration: 700
            easing.type: Easing.InOutQuad
        }
        ScriptAction { script: if (root.back.source !== root.source) root.back.source = ""; }
    }
}
