pragma Singleton
import QtQuick
import ObeliskFiles

QtObject {
    id: root

    readonly property QtObject color: QtObject {
        readonly property color base: "#0e0e10"
        readonly property color surface: "#161619"
        readonly property color surface2: "#1c1c20"
        readonly property color surface3: "#24242a"
        readonly property color hover: "#2a2a30"
        readonly property color border: "#2b2b31"
        readonly property color text: "#e7e7ea"
        readonly property color textDim: "#a0a0a8"
        readonly property color textFaint: "#62626a"
        readonly property color accent: root._accent
        readonly property color accentText: root._accentText
        readonly property color accentSoft: Qt.alpha(root._accent, 0.16)
        readonly property color danger: "#d0605e"
        readonly property color scrim: Qt.rgba(0, 0, 0, 0.45)
        readonly property color islandTop: Qt.rgba(0.106, 0.106, 0.122, 0.96)
        readonly property color islandBottom: Qt.rgba(0.075, 0.075, 0.086, 0.96)
        readonly property color islandEdge: Qt.rgba(1, 1, 1, 0.065)
        readonly property color divider: Qt.rgba(1, 1, 1, 0.08)
    }

    property color _accent: Config.accent
    property color _accentText: Config.accentText
    Behavior on _accent { ColorAnimation { duration: 900; easing.type: Easing.InOutQuad } }
    Behavior on _accentText { ColorAnimation { duration: 900; easing.type: Easing.InOutQuad } }

    readonly property QtObject radius: QtObject {
        readonly property int sm: 6
        readonly property int md: 10
        readonly property int lg: 14
        readonly property int full: 999
    }

    readonly property QtObject font: QtObject {
        readonly property string family: "Inter"
        readonly property string mono: "JetBrains Mono"
        readonly property int xs: 11
        readonly property int sm: 12
        readonly property int md: 13
        readonly property int lg: 15
        readonly property int xl: 20
        readonly property int huge: 34
    }

    readonly property QtObject space: QtObject {
        readonly property int xs: 4
        readonly property int sm: 8
        readonly property int md: 12
        readonly property int lg: 16
        readonly property int xl: 24
    }

    readonly property real speed: Math.max(0.1, Config.animSpeed)
    readonly property QtObject anim: QtObject {
        readonly property int fast: Math.round(150 / root.speed)
        readonly property int med: Math.round(240 / root.speed)
        readonly property int slow: Math.round(360 / root.speed)
        readonly property int xslow: Math.round(560 / root.speed)
        readonly property real exitScale: 0.7
        readonly property int hoverIn: Math.round(90 / root.speed)
        readonly property int hoverOut: Math.round(280 / root.speed)
        readonly property list<real> enter: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
        readonly property list<real> standard: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
        readonly property list<real> exit: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]
        readonly property int snap: Math.round(140 / root.speed)
        readonly property int snapOut: Math.round(200 / root.speed)
        readonly property list<real> snapCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
    }
}
