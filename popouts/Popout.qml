import QtQuick
import qs.theme
import qs.services
import qs.components

// One page of the pop-up card (stats, control center, calendar, window menu).
// PopoutHost owns the card, its motion and outside clicks; a page only says
// what goes inside and how wide it is.
Item {
    id: page
    property string name
    property real cardWidth: 380
    default property alias content: body.data

    readonly property bool want: Ui.open === name
    readonly property real cardHeight: body.implicitHeight + Theme.space.lg * 2

    width: cardWidth
    height: cardHeight
    visible: opacity > 0.01

    // Content arrives a beat after the card shape and leaves first.
    opacity: want ? 1 : 0
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: page.want ? 70 : 0 }
            NumberAnimation {
                duration: page.want ? Theme.anim.med : Math.round(Theme.anim.fast * 0.8)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: page.want ? Theme.anim.enter : Theme.anim.exit
            }
        }
    }

    Column {
        id: body
        x: Theme.space.lg
        y: Theme.space.lg
        width: page.cardWidth - Theme.space.lg * 2
        spacing: Theme.space.lg
        // Slight drift down with the fade-in.
        transform: Translate {
            y: page.want ? 0 : -4
            Behavior on y { AnimInOut { entering: page.want } }
        }
    }
}
