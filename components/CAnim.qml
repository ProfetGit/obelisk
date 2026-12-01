import QtQuick
import qs.theme

ColorAnimation {
    duration: Theme.anim.med
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.anim.standard
}
