import QtQuick
import qs.theme

// Text that glides out and back in when its value changes.
StyledText {
    id: root
    property string value
    property real slide: 4

    Component.onCompleted: text = value
    onValueChanged: if (text !== value) swap.restart()

    transform: Translate { id: shift }

    SequentialAnimation {
        id: swap
        ParallelAnimation {
            AnimExit { target: root; property: "opacity"; to: 0; duration: Theme.anim.fast }
            AnimExit { target: shift; property: "y"; to: -root.slide; duration: Theme.anim.fast }
        }
        ScriptAction { script: { root.text = root.value; shift.y = root.slide; } }
        ParallelAnimation {
            Anim { target: root; property: "opacity"; to: 1 }
            Anim { target: shift; property: "y"; to: 0 }
        }
    }
}
