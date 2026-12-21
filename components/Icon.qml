import QtQuick
import QtQuick.Shapes
import qs.theme

Item {
    id: root
    property string name
    property real size: 16
    property color color: Theme.color.text
    property real strokeWidth: 2
    readonly property var glyph: Icons.glyphs[name] ?? null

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
        // Second face of two-tone glyphs: the same colour, in shade.
        ShapePath {
            fillColor: root.glyph?.shade ? Qt.alpha(root.color, root.color.a * 0.45) : "transparent"
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg { path: root.glyph?.shade ?? "" }
        }
    }
    Behavior on color { CAnim {} }
}
