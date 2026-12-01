/*
    Obelisk window switcher (Alt+Tab): live previews of your windows on a dark card,
    app icon and title under each, a soft ring that glides to the chosen one.
    Colours copy the Obelisk shell's matte greys (KWin runs this, not the shell).
*/
import QtQuick
import org.kde.plasma.core as PlasmaCore
import QtQuick.Effects
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

KWin.TabBoxSwitcher {
    id: tabBox

    readonly property color surface: "#161619"
    readonly property color surface2: "#1c1c20"
    readonly property color surface3: "#24242a"
    readonly property color border: "#2b2b31"
    readonly property color text: "#e7e7ea"
    readonly property color textDim: "#a0a0a8"
    readonly property color textFaint: "#62626a"

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            id: dialog
            location: PlasmaCore.Types.Floating
            visible: true
            // Our own card draws the background (and its shadow), not the Plasma theme.
            backgroundHints: PlasmaCore.Dialog.NoBackground
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - win.width) / 2)
            y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - win.height) / 2)
            onSceneGraphError: () => {}

            mainItem: Item {
            id: win
            width: card.width + 80
            height: card.height + 80

            // ---- sizes: previews shrink a little when there are many windows ----
            readonly property int count: grid.count
            readonly property real maxW: tabBox.screenGeometry.width * 0.86
            readonly property int thumbW: count > 12 ? 200 : count > 8 ? 230 : 260
            readonly property int thumbH: Math.round(thumbW * 0.62)
            readonly property int cellW: thumbW + 20
            readonly property int cellH: thumbH + 52
            readonly property int cols: Math.max(1, Math.min(count, Math.floor((maxW - 28) / cellW)))
            readonly property int rows: Math.max(1, Math.ceil(count / cols))
            readonly property int shownRows: Math.min(rows, 3)

            Item {
                id: card
                anchors.centerIn: parent
                width: Math.max(320, win.cols * win.cellW + 28)
                height: (win.count ? win.shownRows * win.cellH : 120) + 28

                opacity: 0
                scale: 0.97
                Component.onCompleted: { opacity = 1; scale = 1; }
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: Qt.alpha(tabBox.surface, 0.97)
                    border.width: 1
                    border.color: tabBox.border
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0, 0, 0, 0.6)
                        shadowBlur: 1.0
                        shadowVerticalOffset: 10
                        autoPaddingEnabled: true
                    }
                }

                GridView {
                    id: grid
                    x: 14
                    y: 14
                    width: win.cols * win.cellW
                    height: card.height - 28
                    clip: true
                    model: tabBox.model
                    currentIndex: tabBox.currentIndex
                    cellWidth: win.cellW
                    cellHeight: win.cellH
                    keyNavigationWraps: true
                    focus: true
                    boundsBehavior: Flickable.StopAtBounds
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: 120
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    // The chosen window: a lighter plate with a soft ring, gliding between items.
                    highlight: Rectangle {
                        width: win.cellW
                        height: win.cellH
                        radius: 12
                        color: tabBox.surface3
                        border.width: 2
                        border.color: Qt.alpha(tabBox.text, 0.55)
                    }

                    delegate: MouseArea {
                        id: cell
                        required property int index
                        required property var model
                        readonly property bool current: GridView.isCurrentItem
                        width: win.cellW
                        height: win.cellH
                        hoverEnabled: true
                        onClicked: tabBox.model.activate(index)
                        onEntered: grid.currentIndex = index

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: tabBox.surface2
                            visible: cell.containsMouse && !cell.current
                        }

                        Item {
                            id: thumbBox
                            x: 10
                            y: 10
                            width: win.thumbW
                            height: win.thumbH

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: cell.model.windowId
                                opacity: cell.model.minimized ? 0.45 : 1
                            }
                            // Minimized windows say so.
                            Rectangle {
                                visible: cell.model.minimized === true
                                anchors.centerIn: parent
                                height: 22
                                width: minText.implicitWidth + 16
                                radius: 11
                                color: Qt.rgba(0, 0, 0, 0.6)
                                Text {
                                    id: minText
                                    anchors.centerIn: parent
                                    text: "Minimized"
                                    color: tabBox.text
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }
                            // Close on hover.
                            Rectangle {
                                visible: (cell.containsMouse || closeArea.containsMouse) && cell.model.closeable
                                anchors { right: parent.right; top: parent.top; margins: 4 }
                                width: 24
                                height: 24
                                radius: 12
                                color: closeArea.containsMouse ? "#d0605e" : Qt.rgba(0, 0, 0, 0.6)
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: "white"
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: closeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: tabBox.model.close(cell.index)
                                }
                            }
                        }

                        Row {
                            x: 12
                            y: thumbBox.y + thumbBox.height + 9
                            width: win.thumbW - 4
                            spacing: 8
                            Kirigami.Icon {
                                id: appIcon
                                width: 22
                                height: 22
                                source: cell.model.icon
                            }
                            Text {
                                width: parent.width - appIcon.width - 8
                                anchors.verticalCenter: appIcon.verticalCenter
                                text: cell.model.caption
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: cell.current ? tabBox.text : tabBox.textDim
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: cell.current ? Font.Medium : Font.Normal
                            }
                        }
                    }

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Left) grid.moveCurrentIndexLeft();
                        else if (event.key === Qt.Key_Right) grid.moveCurrentIndexRight();
                        else if (event.key === Qt.Key_Up) grid.moveCurrentIndexUp();
                        else if (event.key === Qt.Key_Down) grid.moveCurrentIndexDown();
                        else return;
                        tabBox.currentIndex = grid.currentIndex;
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: win.count === 0
                    text: "No open windows"
                    color: tabBox.textDim
                    font.family: "Inter"
                    font.pixelSize: 14
                }
            }
            }
        }
    }
}
