import QtQuick
import qs.theme

// Enter: slow decelerating glide. Exit: quicker gentle ease.
NumberAnimation {
    property bool entering: true
    duration: entering ? Theme.anim.slow : Math.round(Theme.anim.med * Theme.anim.exitScale)
    easing.type: Easing.BezierSpline
    easing.bezierCurve: entering ? Theme.anim.enter : Theme.anim.exit
}
