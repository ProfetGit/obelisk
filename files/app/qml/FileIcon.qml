import QtQuick

Item {
    id: root
    property string iconName: "text-x-generic"
    property string thumb: ""
    property real size: 64
    property bool dim: false
    readonly property real px: Math.ceil(size * (Screen.devicePixelRatio || 1))

    implicitWidth: size
    implicitHeight: size
    opacity: dim ? 0.5 : 1
    Behavior on opacity { Anim { duration: Theme.anim.fast } }

    Image {
        id: icon
        anchors.fill: parent
        source: "image://icon/" + root.iconName + "?" + Math.round(root.px / 16)
        sourceSize: Qt.size(root.px, root.px)
        fillMode: Image.PreserveAspectFit
        smooth: true
        opacity: thumbImg.status === Image.Ready ? 0 : 1
        Behavior on opacity { Anim { duration: Theme.anim.med } }
    }
    Item {
        anchors.fill: parent
        visible: thumbImg.status === Image.Ready
        opacity: thumbImg.status === Image.Ready ? 1 : 0
        Behavior on opacity { Anim { duration: Theme.anim.med } }
        Image {
            id: thumbImg
            anchors.fill: parent
            anchors.margins: 1
            source: root.thumb
            asynchronous: true
            cache: true
            sourceSize: Qt.size(root.px, root.px)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Rectangle {
            anchors.centerIn: parent
            width: thumbImg.paintedWidth
            height: thumbImg.paintedHeight
            radius: 4
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
        }
    }
}
