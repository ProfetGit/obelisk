import QtQuick

// Small footer button: glyph + label on a matte pill.
Rectangle {
    id: root
    property string glyph
    property string text
    signal clicked()

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 36
    radius: height / 2
    color: mouse.containsMouse ? Qt.rgba(0.165, 0.165, 0.188, 0.92) : Qt.rgba(0.086, 0.086, 0.098, 0.72)
    border.color: "#2b2b31"
    border.width: 1
    scale: mouse.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: mouse.containsMouse ? 90 : 280 } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            name: root.glyph
            size: 16
            color: "#a0a0a8"
            visible: root.glyph !== ""
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: "#e7e7ea"
            font.family: "Inter"
            font.pixelSize: 13
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
