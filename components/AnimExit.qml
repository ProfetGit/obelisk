import QtQuick
import qs.theme

NumberAnimation {
    duration: Math.round(Theme.anim.med * Theme.anim.exitScale)
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.anim.exit
}
