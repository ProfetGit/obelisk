import QtQuick
import QtQuick3D
import QtQuick3D.AssetUtils
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// One 3D model: drag to rotate, right drag (or Shift drag) to move, wheel to zoom.
ClippingRectangle {
    id: card
    property string path: ""
    property bool big: false    // the large window, not the card in the chat
    readonly property var found: Ai.rich["model:" + path] ?? null
    property real yaw: 35
    property real pitch: -25
    property real panX: 0
    property real panY: 0
    property real distance: 260
    function reset() { yaw = 35; pitch = -25; panX = 0; panY = 0; distance = 260; }

    // Animations: the chosen one is played here, looping, by moving the model's parts.
    readonly property var anims: found?.anims ?? []
    property int current: 0
    property bool playing: true
    property real time: 0
    property var parts: ({})
    property var rest: ({})
    onAnimsChanged: Qt.callLater(collect)
    function collect() {
        const p = {}, r = {};
        const names = {};
        for (const a of anims) for (const t of a.tracks) names[t.node] = true;
        const walk = o => {
            if (names[o.objectName]) {
                p[o.objectName] = o;
                const v = x => Qt.vector3d(x.x, x.y, x.z), q = o.rotation;
                // Copies: a plain read would keep following the part as it moves.
                r[o.objectName] = { translation: v(o.position), rotation: Qt.quaternion(q.scalar, q.x, q.y, q.z), scale: v(o.scale) };
            }
            for (const c of (o.children || [])) walk(c);
        };
        walk(loader);
        parts = p; rest = r;
        pose();
    }
    function pose() {
        const a = anims[current];
        if (!a) return;
        for (const t of a.tracks) {
            const o = parts[t.node];
            if (!o) continue;
            let lo = 0, hi = t.times.length - 1;
            while (hi - lo > 1) { const m = (lo + hi) >> 1; if (t.times[m] <= time) lo = m; else hi = m; }
            const span = t.times[hi] - t.times[lo];
            let f = span > 0 ? Math.max(0, Math.min(1, (time - t.times[lo]) / span)) : 0;
            if (t.step) f = f < 1 ? 0 : 1;
            const x = t.values[lo], y = t.values[hi];
            // Take the short way round between two rotations.
            const sign = t.path === "rotation" && x[0] * y[0] + x[1] * y[1] + x[2] * y[2] + x[3] * y[3] < 0 ? -1 : 1;
            const v = x.map((n, i) => n + (y[i] * sign - n) * f);
            if (t.path === "rotation") {
                const l = Math.hypot(v[0], v[1], v[2], v[3]) || 1;
                o.rotation = Qt.quaternion(v[3] / l, v[0] / l, v[1] / l, v[2] / l);
            } else if (t.path === "scale") o.scale = Qt.vector3d(v[0], v[1], v[2]);
            else o.position = Qt.vector3d(v[0], v[1], v[2]);
        }
    }
    function play(i) {
        for (const n in parts) { parts[n].position = rest[n].translation; parts[n].rotation = rest[n].rotation; parts[n].scale = rest[n].scale; }
        current = i; time = 0; playing = true;
        pose();
    }
    FrameAnimation {
        running: card.playing && card.visible && card.anims.length > 0 && (card.big || Ai.modelView === "")
        onTriggered: {
            const len = card.anims[card.current]?.length ?? 0;
            card.time = len > 0 ? (card.time + Math.min(frameTime, 0.1)) % len : 0;
            card.pose();
        }
    }
    implicitHeight: Math.round(width * 0.8)
    radius: Theme.radius.lg
    color: Theme.color.surface2
    border.width: 1
    border.color: Theme.color.border

    View3D {
        anchors.fill: parent
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
        }
        PerspectiveCamera { id: camera; position: Qt.vector3d(card.panX, card.panY, card.distance); clipNear: 1; clipFar: 5000 }
        DirectionalLight { eulerRotation: Qt.vector3d(-35, -30, 0); brightness: 1.1; ambientColor: Qt.rgba(0.4, 0.4, 0.43, 1) }
        DirectionalLight { eulerRotation: Qt.vector3d(20, 140, 0); brightness: 0.35 }
        Node {
            eulerRotation.x: -card.pitch
            Node {
                eulerRotation.y: card.yaw
                // Every model is centred and sized to fit, whatever units it was made in.
                Node {
                    id: fit
                    readonly property var lo: loader.bounds.minimum
                    readonly property var hi: loader.bounds.maximum
                    readonly property real span: Math.max(1e-6, Math.hypot(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z))
                    readonly property real k: 180 / span
                    scale: Qt.vector3d(k, k, k)
                    position: Qt.vector3d(-(lo.x + hi.x) / 2 * k, -(lo.y + hi.y) / 2 * k, -(lo.z + hi.z) / 2 * k)
                    RuntimeLoader {
                        id: loader
                        onBoundsChanged: Qt.callLater(card.collect)
                        source: card.found?.file ? "file://" + card.found.file : ""
                        onStatusChanged: if (status === RuntimeLoader.Success) Qt.callLater(card.collect)
                        Component.onCompleted: if (status === RuntimeLoader.Success) Qt.callLater(card.collect)
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        // Same switch the map uses: the chat leaves the wheel alone while the pointer is here.
        hoverEnabled: true
        onContainsMouseChanged: Ai.mapHover = containsMouse
        Component.onDestruction: if (containsMouse) Ai.mapHover = false
        property real lx: 0
        property real ly: 0
        onPressed: m => { lx = m.x; ly = m.y; }
        onPositionChanged: m => {
            if (!pressedButtons) return;   // hovering alone does nothing
            const dx = m.x - lx, dy = m.y - ly;
            lx = m.x; ly = m.y;
            if ((pressedButtons & (Qt.RightButton | Qt.MiddleButton)) || (m.modifiers & Qt.ShiftModifier)) {
                // World units per pixel at the model's distance (60 degree view).
                const u = 2 * card.distance * Math.tan(Math.PI / 6) / card.height;
                card.panX -= dx * u; card.panY += dy * u;
            } else {
                card.yaw += dx * 0.6;
                card.pitch = Math.max(-89, Math.min(89, card.pitch - dy * 0.6));
            }
        }
        onDoubleClicked: card.reset()
        onWheel: w => { card.distance = Math.max(60, Math.min(1200, card.distance * Math.pow(0.999, w.angleDelta.y))); w.accepted = true; }
    }

    Flow {
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 4
        visible: card.anims.length > 0
        Chip { height: 26; label: card.playing ? "Pause" : "Play"; onClicked: card.playing = !card.playing }
        Repeater {
            model: card.anims.length
            Chip {
                required property int index
                height: 26
                on: card.current === index
                label: card.anims[index].name
                onClicked: card.play(index)
            }
        }
    }

    StyledText {
        anchors.centerIn: parent
        visible: text !== ""
        text: !card.found ? "Loading the model…" : card.found.ok === false ? "Could not open this model" : loader.status === RuntimeLoader.Error ? "Could not draw this model" : ""
        color: Theme.color.textDim
    }
    StyledText {
        x: 10
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: parent.width - 54
        text: card.path.split("/").pop() + "  ·  drag: rotate  ·  right drag: move  ·  wheel: zoom"
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
    }

    IconButton {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 4
        size: 32; iconSize: 15; color: Theme.color.textDim
        icon: card.big ? "close" : "expand"
        tooltip: card.big ? "Close (Esc)" : "Bigger view"
        onClicked: Ai.modelView = card.big ? "" : card.path
    }
}
