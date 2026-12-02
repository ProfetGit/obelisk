import QtQuick

NumberAnimation {
    duration: Theme.anim.slow
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.anim.enter
}
