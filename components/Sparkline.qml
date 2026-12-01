import QtQuick
import QtQuick.Shapes
import qs.theme

// Scrolling history graph, 0-100 values, newest on the right.
Item {
    id: root
    property list<real> values: []
    property int capacity: 60
    property int stepMs: 2000
    property color color: Theme.color.accent

    implicitHeight: 44
    clip: true

    readonly property real step: width / Math.max(1, capacity - 1)

    function pts(closed) {
        const n = values.length;
        const out = [];
        for (let i = 0; i < n; i++) {
            const x = width - (n - 1 - i) * step;
            const y = height - 1 - Math.max(0, Math.min(100, values[i])) / 100 * (height - 3);
            out.push(Qt.point(x, y));
        }
        if (closed && n) {
            out.push(Qt.point(width, height));
            out.push(Qt.point(out[0].x, height));
        }
        return out;
    }

    onValuesChanged: { slide.stop(); shift.x = step; slide.start(); }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius.sm
        color: Theme.color.surface2
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Translate { id: shift }

        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                y1: 0; y2: root.height
                GradientStop { position: 0; color: Qt.alpha(root.color, 0.22) }
                GradientStop { position: 1; color: Qt.alpha(root.color, 0.0) }
            }
            PathPolyline { path: root.pts(true) }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: 1.5
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathPolyline { path: root.pts(false) }
        }
    }

    NumberAnimation {
        id: slide
        target: shift
        property: "x"
        to: 0
        duration: root.stepMs
        easing.type: Easing.Linear
    }
}
