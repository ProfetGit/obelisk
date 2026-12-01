import QtQuick
import qs.theme

NumberAnimation {
    duration: Theme.anim.med
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.anim.standard
}
