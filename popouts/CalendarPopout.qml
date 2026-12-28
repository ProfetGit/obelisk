import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

// Month calendar under the clock: Monday first, ISO week numbers, today marked.
Popout {
    id: root
    name: "calendar"
    cardWidth: 340

    SystemClock { id: clock; precision: SystemClock.Minutes }

    property int year: 0
    property int month: 0           // 0..11
    property int slide: 0           // -1 / 1: direction of the last month change

    onWantChanged: if (want) today()
    function today() { const d = clock.date; year = d.getFullYear(); month = d.getMonth(); }
    property var pending: null
    function step(n) {
        slide = n;
        const from = swap.running && pending ? pending : new Date(year, month, 1);
        pending = new Date(from.getFullYear(), from.getMonth() + n, 1);
        swap.restart();
    }
    function goToday() {
        const d = clock.date;
        slide = (d.getFullYear() * 12 + d.getMonth()) > (year * 12 + month) ? 1 : -1;
        pending = new Date(d.getFullYear(), d.getMonth(), 1);
        swap.restart();
    }

    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const day = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - day);
        const y0 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
        return Math.ceil(((t - y0) / 86400000 + 1) / 7);
    }

    // 6 weeks x 7 days starting on the Monday on/before the 1st.
    readonly property var days: {
        const first = new Date(year, month, 1);
        const offset = (first.getDay() + 6) % 7;
        const out = [];
        for (let i = 0; i < 42; i++) out.push(new Date(year, month, 1 - offset + i));
        return out;
    }

    // Header: full date.
    Column {
        width: parent.width
        spacing: 2
        StyledText {
            text: Qt.formatDateTime(clock.date, "dddd")
            color: Theme.color.textDim
            font.pixelSize: Theme.font.sm
        }
        StyledText {
            text: Qt.formatDateTime(clock.date, "d MMMM yyyy")
            font.pixelSize: Theme.font.xl
            font.weight: Font.DemiBold
        }
    }

    // Month switcher.
    Item {
        width: parent.width
        height: 30
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM yyyy")
            font.weight: Font.Medium
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            IconButton {
                visible: root.year !== clock.date.getFullYear() || root.month !== clock.date.getMonth()
                icon: "calendar"
                iconSize: 15
                color: Theme.color.textDim
                tooltip: "Back to today"
                onClicked: root.goToday()
            }
            IconButton { icon: "chevronLeft"; iconSize: 16; tooltip: "Previous month"; onClicked: root.step(-1) }
            IconButton { icon: "chevronRight"; iconSize: 16; tooltip: "Next month"; onClicked: root.step(1) }
        }
    }

    // Grid: week number column + 7 days.
    Item {
        id: gridBox
        width: parent.width
        height: 26 + 6 * 36
        clip: true
        readonly property real cell: (width - 30) / 7

        // Scrolling over the days turns the month.
        WheelHandler {
            property real turned: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: w => {
                turned += w.angleDelta.y;
                if (Math.abs(turned) < 120) return;
                root.step(turned > 0 ? -1 : 1);
                turned = 0;
            }
        }

        Row {
            x: 30
            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                StyledText {
                    required property string modelData
                    required property int index
                    width: gridBox.cell
                    height: 22
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.pixelSize: Theme.font.xs
                    font.weight: Font.DemiBold
                    color: index >= 5 ? Theme.color.textDim : Theme.color.textFaint
                }
            }
        }

        Item {
            id: monthView
            y: 26
            width: parent.width
            height: 6 * 36

            Repeater {
                model: 6
                StyledText {
                    required property int index
                    y: index * 36
                    width: 26
                    height: 36
                    horizontalAlignment: Text.AlignHCenter
                    text: root.isoWeek(root.days[index * 7])
                    font.pixelSize: Theme.font.xs
                    color: Theme.color.textFaint
                    font.features: { "tnum": 1 }
                }
            }

            Repeater {
                model: 42
                Item {
                    required property int index
                    readonly property date day: root.days[index]
                    readonly property bool inMonth: day.getMonth() === root.month
                    readonly property bool isToday: day.toDateString() === clock.date.toDateString()
                    x: 30 + (index % 7) * gridBox.cell
                    y: Math.floor(index / 7) * 36
                    width: gridBox.cell
                    height: 36

                    Rectangle {
                        anchors.centerIn: parent
                        width: 32
                        height: 32
                        radius: 16
                        visible: parent.isToday
                        color: Theme.color.accent
                    }
                    StyledText {
                        anchors.centerIn: parent
                        text: parent.day.getDate()
                        font.features: { "tnum": 1 }
                        font.weight: parent.isToday ? Font.DemiBold : Font.Normal
                        color: parent.isToday ? Theme.color.accentText
                             : !parent.inMonth ? Theme.color.textFaint
                             : (index % 7) >= 5 ? Theme.color.textDim : Theme.color.text
                    }
                }
            }

            // Month change: old month glides out, new one in from the side.
            SequentialAnimation {
                id: swap
                ParallelAnimation {
                    AnimExit { target: monthView; property: "opacity"; to: 0; duration: Theme.anim.fast }
                    AnimExit { target: monthView; property: "x"; to: -18 * root.slide; duration: Theme.anim.fast }
                }
                ScriptAction {
                    script: {
                        if (root.pending) { root.year = root.pending.getFullYear(); root.month = root.pending.getMonth(); }
                        monthView.x = 18 * root.slide;
                    }
                }
                ParallelAnimation {
                    Anim { target: monthView; property: "opacity"; to: 1 }
                    Anim { target: monthView; property: "x"; to: 0 }
                }
            }
        }
    }
}
