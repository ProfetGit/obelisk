import QtQuick
import QtQuick.Shapes
import qs.theme
import qs.services
import qs.components

// Bar icon, only when there's something to say: updates waiting, an update
// running (ring fills up), a restart pending or the last run failed.
IconButton {
    id: root
    property Item island: parent

    readonly property bool failed: Updates.showResult && Updates.progress.state === "failed"
    readonly property bool wanted: Updates.running || Updates.needsRestart || failed
                                   || (Updates.count > 0 && !Updates.gameRunning)

    visible: wanted
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    iconSize: 15
    size: 26
    icon: Updates.needsRestart && !Updates.running ? "refresh" : failed ? "warning" : "update"
    color: failed ? Theme.color.danger : (Updates.running || Updates.needsRestart) ? Theme.color.accent : Theme.color.textDim
    active: Ui.open === "updates"
    tooltip: Updates.running ? (Updates.progress.title ?? "Updating") + "  ·  " + Math.round((Updates.progress.percent ?? 0) * 100) + "%"
           : Updates.needsRestart ? "Restart to finish updating"
           : failed ? "The update needs attention"
           : Updates.count + (Updates.count === 1 ? " update" : " updates") + " available"
    onClicked: Ui.toggleAt("updates", island)

    // Progress ring while running.
    Shape {
        anchors.fill: parent
        visible: Updates.running
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.color.surface3
            strokeWidth: 2
            PathAngleArc { centerX: 13; centerY: 13; radiusX: 11.5; radiusY: 11.5; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.color.accent
            strokeWidth: 2
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: 13; centerY: 13; radiusX: 11.5; radiusY: 11.5
                startAngle: -90
                sweepAngle: Math.max(4, 360 * (Updates.progress.percent ?? 0))
                Behavior on sweepAngle { Anim { duration: Theme.anim.xslow } }
            }
        }
    }
}
