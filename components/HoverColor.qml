import QtQuick
import qs.theme

// For hover-driven colours: quick in, gentle out.
ColorAnimation {
    property bool entering: true
    duration: entering ? Theme.anim.hoverIn : Theme.anim.hoverOut
    easing.type: Easing.OutCubic
}
