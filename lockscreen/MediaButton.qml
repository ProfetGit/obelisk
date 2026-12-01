import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property string glyph
    property bool big: false
    property color accent: "#9aa0ad"
    signal clicked()

    Layout.preferredWidth: big ? 40 : 34
    Layout.preferredHeight: big ? 40 : 34
    radius: width / 2
    color: big ? root.accent : (mouse.containsMouse ? "#2a2a30" : "transparent")
    opacity: enabled ? 1 : 0.35
    scale: mouse.pressed ? 0.94 : 1
    Behavior on color { ColorAnimation { duration: mouse.containsMouse ? 90 : 280 } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    Glyph {
        anchors.centerIn: parent
        name: root.glyph
        size: root.big ? 18 : 16
        color: root.big ? "#0e0e10" : "#e7e7ea"
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
