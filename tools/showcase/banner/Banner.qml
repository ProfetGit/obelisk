import QtQuick
import QtQuick.Shapes

// README banner. Everything is a function of `t` (seconds) and repeats exactly every
// `loop` seconds, so the rendered frames loop seamlessly. render_banner.py steps t.
Rectangle {
    id: root
    width: 1600
    height: 480
    color: "#0b0b0e"

    property real t: 0
    readonly property real loop: 10
    readonly property real ph: (t % loop) / loop

    // The shell's wallpaper palettes; the accent drifts through them like a wallpaper change.
    readonly property var accents: ["#9aa0ad", "#d08866", "#69abc0", "#a0bf84", "#a68ad8"]
    function smooth(x) { return x * x * (3 - 2 * x); }
    readonly property color accent: {
        const n = accents.length;
        const f = ph * n;
        const i = Math.floor(f) % n;
        const u = f - Math.floor(f);
        const k = smooth(Math.min(1, Math.max(0, (u - 0.55) / 0.45)));
        const a = Qt.color(accents[i]), b = Qt.color(accents[(i + 1) % n]);
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    function shade(c, f) { return Qt.rgba(c.r * f, c.g * f, c.b * f, 1); }

    readonly property real cx: 410
    readonly property real gy: 392
    readonly property real capY: 112
    readonly property real apexY: 60
    readonly property real topHw: 24
    readonly property real botHw: 34
    readonly property real shaftBot: 358
    readonly property real sweep: 1.25 - 1.5 * smooth(Math.min(1, Math.max(0, ((t % loop) - 6.2) / 1.8)))

    // ---- background: the real contour wallpaper, still, low key --------------------
    ShaderEffect {
        anchors.fill: parent
        opacity: 0.5
        property real time: 61.0
        property real mode: 2
        property real seed: 3.7
        property size res: Qt.size(width, height)
        property color colA: "#b4b8c2"
        property color colB: "#3a3d46"
        property color base: "#0c0c0f"
        fragmentShader: "file://" + shaderPath
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0.043, 0.043, 0.055, 0.15) }
            GradientStop { position: 0.36; color: Qt.rgba(0.043, 0.043, 0.055, 0.35) }
            GradientStop { position: 0.6; color: Qt.rgba(0.043, 0.043, 0.055, 0.82) }
            GradientStop { position: 1.0; color: Qt.rgba(0.043, 0.043, 0.055, 0.9) }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.043, 0.043, 0.055, 0.55) }
            GradientStop { position: 0.22; color: "transparent" }
            GradientStop { position: 0.78; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(0.043, 0.043, 0.055, 0.7) }
        }
    }

    // ---- accent light behind the obelisk -------------------------------------------
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.GeometryRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.cx; centerY: 190; centerRadius: 430
                focalX: root.cx; focalY: 190
                GradientStop { position: 0.0; color: root.alpha(root.accent, 0.30 + 0.06 * Math.sin(root.ph * 2 * Math.PI)) }
                GradientStop { position: 0.45; color: root.alpha(root.accent, 0.09) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            PathRectangle { x: 0; y: 0; width: root.width; height: root.height }
        }
    }

    // ---- dust: slow twinkle, drifts on a circle so the loop closes -------------------
    Repeater {
        model: 46
        Rectangle {
            required property int index
            readonly property real r1: ((index * 7919) % 1000) / 1000
            readonly property real r2: ((index * 104729) % 1000) / 1000
            readonly property real r3: ((index * 1299709) % 1000) / 1000
            readonly property real a: root.ph * 2 * Math.PI * (1 + index % 2) + r3 * 6.28
            x: 80 + r1 * 900 + 9 * Math.cos(a)
            y: 30 + r2 * 360 + 6 * Math.sin(a)
            width: r3 > 0.8 ? 2 : 1.4
            height: width
            radius: width / 2
            color: index % 5 === 0 ? root.accent : "#ffffff"
            opacity: (0.05 + 0.18 * r3) * (0.55 + 0.45 * Math.sin(a * 2 + r1 * 6))
        }
    }

    // ---- ground ---------------------------------------------------------------------
    Rectangle {
        x: root.cx - 260; y: root.gy; width: 520; height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.16) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.GeometryRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.cx + 30; centerY: root.gy + 4; centerRadius: 150
                focalX: root.cx + 30; focalY: root.gy + 4
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.55) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            PathRectangle { x: root.cx - 140; y: root.gy - 2; width: 340; height: 14 }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.cx; centerY: root.gy + 1; centerRadius: 230
                focalX: root.cx; focalY: root.gy + 1
                GradientStop { position: 0.0; color: root.alpha(root.accent, 0.18) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            PathRectangle { x: root.cx - 240; y: root.gy + 1; width: 480; height: 60 }
        }
    }

    // ---- the obelisk ------------------------------------------------------------------
    Shape {
        id: obelisk
        anchors.fill: parent
        preferredRendererType: Shape.GeometryRenderer
        // plinth, lower step
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: 374; x2: 0; y2: root.gy
                GradientStop { position: 0; color: "#b8b8c0" } GradientStop { position: 1; color: "#8e8e97" } }
            PathPolyline { path: [Qt.point(root.cx - 54, 374), Qt.point(root.cx, 374), Qt.point(root.cx, root.gy), Qt.point(root.cx - 54, root.gy)] }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: 374; x2: 0; y2: root.gy
                GradientStop { position: 0; color: "#3c3c44" } GradientStop { position: 1; color: "#2a2a31" } }
            PathPolyline { path: [Qt.point(root.cx, 374), Qt.point(root.cx + 54, 374), Qt.point(root.cx + 54, root.gy), Qt.point(root.cx, root.gy)] }
        }
        // plinth, upper step
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: root.shaftBot; x2: 0; y2: 374
                GradientStop { position: 0; color: "#c4c4cb" } GradientStop { position: 1; color: "#a2a2aa" } }
            PathPolyline { path: [Qt.point(root.cx - 43, root.shaftBot), Qt.point(root.cx, root.shaftBot), Qt.point(root.cx, 374), Qt.point(root.cx - 43, 374)] }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: root.shaftBot; x2: 0; y2: 374
                GradientStop { position: 0; color: "#44444c" } GradientStop { position: 1; color: "#33333a" } }
            PathPolyline { path: [Qt.point(root.cx, root.shaftBot), Qt.point(root.cx + 43, root.shaftBot), Qt.point(root.cx + 43, 374), Qt.point(root.cx, 374)] }
        }
        // shaft, lit face
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: root.capY; x2: 0; y2: root.shaftBot
                GradientStop { position: 0; color: "#e2e2e7" } GradientStop { position: 1; color: "#a9a9b1" } }
            PathPolyline { path: [Qt.point(root.cx - root.topHw, root.capY), Qt.point(root.cx, root.capY), Qt.point(root.cx, root.shaftBot), Qt.point(root.cx - root.botHw, root.shaftBot)] }
        }
        // shaft, shadow face
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: root.capY; x2: 0; y2: root.shaftBot
                GradientStop { position: 0; color: "#4a4a53" } GradientStop { position: 1; color: "#2e2e35" } }
            PathPolyline { path: [Qt.point(root.cx, root.capY), Qt.point(root.cx + root.topHw, root.capY), Qt.point(root.cx + root.botHw, root.shaftBot), Qt.point(root.cx, root.shaftBot)] }
        }
        // light passing up the lit face once per loop
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: root.capY; x2: 0; y2: root.shaftBot
                GradientStop { position: Math.max(0, Math.min(1, root.sweep - 0.09)); color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: Math.max(0, Math.min(1, root.sweep)); color: Qt.rgba(1, 1, 1, 0.36) }
                GradientStop { position: Math.max(0, Math.min(1, root.sweep + 0.09)); color: Qt.rgba(1, 1, 1, 0) } }
            PathPolyline { path: [Qt.point(root.cx - root.topHw, root.capY), Qt.point(root.cx, root.capY), Qt.point(root.cx, root.shaftBot), Qt.point(root.cx - root.botHw, root.shaftBot)] }
        }
        // pyramidion
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient { x1: root.cx - root.topHw; y1: root.capY; x2: root.cx; y2: root.apexY
                GradientStop { position: 0; color: root.accent } GradientStop { position: 1; color: Qt.lighter(root.accent, 1.25) } }
            PathPolyline { path: [Qt.point(root.cx - root.topHw, root.capY), Qt.point(root.cx, root.apexY), Qt.point(root.cx, root.capY)] }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.shade(root.accent, 0.46)
            PathPolyline { path: [Qt.point(root.cx, root.apexY), Qt.point(root.cx + root.topHw, root.capY), Qt.point(root.cx, root.capY)] }
        }
        // seam under the cap, and a hairline of light on the lit edge
        ShapePath {
            strokeColor: Qt.rgba(0, 0, 0, 0.35); strokeWidth: 1; fillColor: "transparent"
            PathPolyline { path: [Qt.point(root.cx - root.topHw, root.capY + 0.5), Qt.point(root.cx + root.topHw, root.capY + 0.5)] }
        }
        ShapePath {
            strokeColor: Qt.rgba(1, 1, 1, 0.35); strokeWidth: 1; fillColor: "transparent"
            PathPolyline { path: [Qt.point(root.cx - root.topHw + 0.5, root.capY + 1), Qt.point(root.cx - root.botHw + 0.5, root.shaftBot)] }
        }
    }
    // glint at the tip when the light reaches the top
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.GeometryRenderer
        readonly property real g: Math.max(0, 1 - Math.abs((root.t % root.loop) - 8.05) / 0.55)
        opacity: 0.35 + 0.65 * root.smooth(g)
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: root.cx; centerY: root.apexY + 4; centerRadius: 46
                focalX: root.cx; focalY: root.apexY + 4
                GradientStop { position: 0.0; color: root.alpha(Qt.lighter(root.accent, 1.3), 0.55) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            PathRectangle { x: root.cx - 50; y: root.apexY - 46; width: 100; height: 100 }
        }
    }

    // ---- wordmark -----------------------------------------------------------------------
    Column {
        x: 645
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 6
        spacing: 0

        Text {
            text: "Obelisk"
            color: "#eeeef2"
            font.family: "Inter Display"
            font.weight: Font.DemiBold
            font.pixelSize: 118
            font.letterSpacing: -3.5
            renderType: Text.QtRendering
        }
        Item { width: 1; height: 4 }
        Text {
            text: "A calm, matte desktop shell for KDE Plasma 6"
            color: "#a4a4ad"
            font.family: "Inter"
            font.pixelSize: 29
            font.letterSpacing: -0.2
            renderType: Text.QtRendering
        }
        Item { width: 1; height: 30 }
        Row {
            spacing: 10
            Repeater {
                model: ["Quickshell", "Wayland", "KWin", "One accent, from your wallpaper"]
                Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool dot: index === 3
                    height: 36
                    width: label.implicitWidth + 34 + (dot ? 18 : 0)
                    radius: 18
                    color: Qt.rgba(0.086, 0.086, 0.098, 0.92)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.075)
                    Rectangle {
                        visible: parent.dot
                        x: 16; width: 9; height: 9; radius: 4.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.accent
                    }
                    Text {
                        id: label
                        x: parent.dot ? 34 : 17
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData
                        color: "#b4b4bc"
                        font.family: "Inter"
                        font.weight: Font.Medium
                        font.pixelSize: 16
                        renderType: Text.QtRendering
                    }
                }
            }
        }
    }
}
