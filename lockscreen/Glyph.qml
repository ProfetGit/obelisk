import QtQuick
import QtQuick.Shapes

// 24x24 vector glyphs, same drawing rules as the Obelisk shell's Icon.
Item {
    id: root
    property string name
    property real size: 16
    property color color: "#e7e7ea"
    property real strokeWidth: 2

    readonly property var glyphs: ({
        play: { fill: true, d: "M8 5.6v12.8a1.1 1.1 0 0 0 1.7.93l10.2-6.4a1.1 1.1 0 0 0 0-1.86L9.7 4.67A1.1 1.1 0 0 0 8 5.6z" },
        pause: { fill: true, d: "M6.5 5.5a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-2a1 1 0 0 1-1-1z M13.5 5.5a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-2a1 1 0 0 1-1-1z" },
        next: { fill: true, d: "M5 6.3v11.4a.9.9 0 0 0 1.4.75l8.3-5.7a.9.9 0 0 0 0-1.5L6.4 5.55A.9.9 0 0 0 5 6.3z M17 5.5a1 1 0 0 1 2 0v13a1 1 0 0 1-2 0z" },
        previous: { fill: true, d: "M19 6.3v11.4a.9.9 0 0 1-1.4.75l-8.3-5.7a.9.9 0 0 1 0-1.5l8.3-5.7A.9.9 0 0 1 19 6.3z M5 5.5a1 1 0 0 1 2 0v13a1 1 0 0 1-2 0z" },
        moon: { fill: false, d: "M19.5 14.5A7.5 7.5 0 0 1 9.5 4.5a7.5 7.5 0 1 0 10 10z" },
        lock: { fill: false, d: "M6.5 11h11v9h-11z M8.5 11V8a3.5 3.5 0 0 1 7 0v3" },
        arrow: { fill: false, d: "M5 12h13 M13 7l5 5-5 5" },
        music: { fill: false, d: "M9 18V5.5l11-2V16 M9 18a3 3 0 1 1-6 0a3 3 0 1 1 6 0z M20 16a3 3 0 1 1-6 0a3 3 0 1 1 6 0z" },
        warning: { fill: false, d: "M12 4.5l8.5 15h-17z M12 10v4 M12 17h.01" },
        users: { fill: false, d: "M9 4.5a3.5 3.5 0 1 1 0 7a3.5 3.5 0 1 1 0-7z M2.5 20a6.5 6.5 0 0 1 13 0 M16 4.8a3.5 3.5 0 0 1 0 6.4 M18.5 14.2a6.5 6.5 0 0 1 3 5.8" },
        keyboard: { fill: false, d: "M4 6.5h16a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1z M7 10h.01 M10.3 10h.01 M13.7 10h.01 M17 10h.01 M8 14h8" },
        caps: { fill: false, d: "M12 4l7 7.5h-4V15H9v-3.5H5z M9 19h6" }
    })
    readonly property var glyph: glyphs[name] ?? null

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        visible: root.glyph !== null

        ShapePath {
            fillColor: root.glyph?.fill ? root.color : "transparent"
            strokeColor: root.glyph?.fill ? "transparent" : root.color
            strokeWidth: root.glyph?.fill ? 0 : root.strokeWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.glyph?.d ?? "" }
        }
    }
}
