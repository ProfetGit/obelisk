import QtQuick
import qs.theme

// Selection highlights and hover pops: quick and decisive, no lag behind the pointer.
NumberAnimation {
    property bool entering: true
    duration: entering ? Theme.anim.snap : Theme.anim.snapOut
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.anim.snapCurve
}
