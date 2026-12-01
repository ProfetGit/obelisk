import QtQuick

// Obelisk lock screen. The greeter (kscreenlocker_greet) loads this file and talks
// to the root through these properties and signals, so keep them as they are.
Item {
    id: root
    property bool debug: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    property bool viewVisible: false

    implicitWidth: 800
    implicitHeight: 600

    LockScreenUi {
        anchors.fill: parent
        lockRoot: root
    }
}
