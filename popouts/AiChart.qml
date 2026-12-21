import QtQuick
import qs.theme
import qs.services
import qs.components

// A small bar or line chart for numbers in an answer.
Rectangle {
    id: root
    property var payload: ({})
    readonly property var labels: (payload.labels ?? []).map(String).slice(0, 40)
    readonly property var series: (payload.series ?? []).filter(s => s && Array.isArray(s.values)).slice(0, 4)
    readonly property bool isLine: payload.type === "line"
    readonly property real peak: {
        let m = 0;
        for (const s of series) for (const v of s.values) m = Math.max(m, Number(v) || 0);
        return m <= 0 ? 1 : m;
    }
    readonly property var palette: [Theme.color.accent, "#7aa8d8", "#d8a87a", "#9ad88a"]
    function nice(v) { return Math.abs(v) >= 100 ? Math.round(v) : Math.round(v * 10) / 10; }

    width: 400
    height: 40 + (payload.title ? 22 : 0) + plot.height + (series.length > 1 ? 26 : 0) + 34
    radius: Theme.radius.lg
    color: Theme.color.surface2
    border.width: 1
    border.color: Theme.color.border

    StyledText { visible: !!root.payload.title; x: 16; y: 14; width: parent.width - 32; text: String(root.payload.title ?? ""); textFormat: Text.PlainText; font.weight: Font.DemiBold; elide: Text.ElideRight }
    Item {
        id: plot
        x: 16
        y: 18 + (root.payload.title ? 24 : 0)
        width: parent.width - 32
        height: 150
        // grid lines
        Repeater {
            model: 4
            Item {
                required property int index
                y: plot.height * (1 - (index + 1) / 4)
                width: plot.width
                Rectangle { width: parent.width; height: 1; color: Theme.color.border; opacity: 0.7 }
                StyledText { y: -15; text: root.nice(root.peak * (index + 1) / 4); font.pixelSize: 10; color: Theme.color.textFaint }
            }
        }
        readonly property int n: root.labels.length || (root.series[0]?.values.length ?? 0)
        readonly property real slot: n > 0 ? width / n : width
        // bars
        Repeater {
            model: root.isLine ? 0 : plot.n * root.series.length
            Rectangle {
                required property int index
                readonly property int cat: Math.floor(index / root.series.length)
                readonly property int ser: index % root.series.length
                readonly property real val: Math.max(0, Number(root.series[ser].values[cat]) || 0)
                readonly property real bw: Math.min(34, (plot.slot - 8) / root.series.length)
                x: cat * plot.slot + (plot.slot - bw * root.series.length) / 2 + ser * bw
                width: bw - 2
                property real shown: 0
                height: shown
                y: plot.height - height
                radius: 3
                color: root.palette[ser]
                readonly property real goal: plot.height * val / root.peak
                onGoalChanged: if (armed) shown = goal
                property bool armed: false
                Behavior on shown { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }
                Timer { running: true; interval: 30 + cat * 35; onTriggered: { parent.armed = true; parent.shown = parent.goal; } }
            }
        }
        // lines
        Canvas {
            visible: root.isLine
            anchors.fill: parent
            onPaint: {
                const c = getContext("2d");
                c.clearRect(0, 0, width, height);
                c.lineWidth = 2.2; c.lineJoin = "round"; c.lineCap = "round";
                root.series.forEach((s, si) => {
                    c.strokeStyle = String(root.palette[si]);
                    c.beginPath();
                    s.values.forEach((v, i) => {
                        const x = plot.slot * (i + 0.5), y = height - height * (Math.max(0, Number(v) || 0) / root.peak);
                        if (i === 0) c.moveTo(x, y); else c.lineTo(x, y);
                    });
                    c.stroke();
                    c.fillStyle = String(root.palette[si]);
                    s.values.forEach((v, i) => {
                        const x = plot.slot * (i + 0.5), y = height - height * (Math.max(0, Number(v) || 0) / root.peak);
                        c.beginPath(); c.arc(x, y, 3, 0, Math.PI * 2); c.fill();
                    });
                });
            }
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
        }
        // labels
        Repeater {
            model: root.labels
            StyledText {
                required property string modelData
                required property int index
                x: index * plot.slot
                y: plot.height + 6
                width: plot.slot
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 10
                color: Theme.color.textDim
                visible: plot.slot > 22 || index % 2 === 0
            }
        }
    }
    Row {
        visible: root.series.length > 1
        x: 16
        y: parent.height - 28
        spacing: 14
        Repeater {
            model: root.series
            Row {
                required property var modelData
                required property int index
                spacing: 6
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 2; color: root.palette[index] }
                StyledText { text: String(modelData.name ?? ""); textFormat: Text.PlainText; font.pixelSize: Theme.font.xs; color: Theme.color.textDim }
            }
        }
    }
}
