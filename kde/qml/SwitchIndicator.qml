/*
    Obelisk switch for KDE's QtQuick Controls style (replaces
    org.kde.desktop.private SwitchIndicator). Same look as obelisk/components/Switch.qml:
    40x24 pill, accent when on, 18 px knob, calm decelerating slide.
    SPDX-License-Identifier: LGPL-3.0-only OR GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

Item {
    id: indicator
    implicitWidth: 40
    implicitHeight: 24
    layer.enabled: control.opacity < 1.0

    property T.AbstractButton control
    property alias handle: handle

    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property bool lightAccent: (0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b) > 0.55
    readonly property bool hot: control.hovered || control.visualFocus

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 24
        radius: 12
        color: indicator.control.checked ? indicator.accent : "#24242a"
        border.width: 1
        border.color: indicator.control.checked ? Qt.alpha(indicator.accent, 0.6)
                    : (indicator.hot ? "#62626a" : "#2b2b31")
        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 140 } }
    }

    Rectangle {
        id: handle
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        radius: 9
        x: 3 + indicator.control.visualPosition * (indicator.width - width - 6)
        color: indicator.control.checked ? (indicator.lightAccent ? "#0e0e10" : "#ffffff") : "#a0a0a8"
        Behavior on x {
            enabled: !indicator.control.pressed
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
        Behavior on color { ColorAnimation { duration: 180 } }
    }
}
