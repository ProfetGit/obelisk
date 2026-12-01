import QtQuick
import qs.theme

// For hover-driven numbers: quick in, gentle out.
NumberAnimation {
    property bool entering: true
    duration: entering ? Theme.anim.hoverIn : Theme.anim.hoverOut
    easing.type: Easing.OutCubic
}
