import QtQuick
import qs.theme
import qs.services
import qs.components

Popout {
    id: root
    name: "downloads"
    cardWidth: 400

    Item {
        width: parent.width
        height: 26
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: "Downloads"
            font.pixelSize: Theme.font.lg
            font.weight: Font.DemiBold
        }
        IconButton {
            visible: Downloads.history.length > 0
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            icon: "trash"
            iconSize: 14
            color: Theme.color.textDim
            tooltip: "Clear the list (your files stay)"
            onClicked: Downloads.clearHistory()
        }
    }

    Column {
        width: parent.width
        spacing: 2
        visible: Downloads.dlModel.count === 0
        StyledText { text: "Nothing downloaded yet"; color: Theme.color.textDim }
    }

    Flickable {
        id: view
        width: parent.width
        // A long history scrolls instead of running off the screen.
        height: Math.min(rows.implicitHeight, 460)
        contentHeight: rows.implicitHeight
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        visible: Downloads.dlModel.count > 0
        SmoothWheel { view: view }

        Column {
            id: rows
            width: parent.width
            spacing: 4

            Repeater {
                // A ListModel, not a plain array: rows update their own roles in
                // place on every tick instead of the whole list being torn down
                // and rebuilt, which is what made this popup look like it kept
                // refreshing itself.
                model: Downloads.dlModel
                delegate: Item {
                    id: row
                    required property string id
                    required property string url
                    required property string filename
                    required property string path
                    required property string state
                    required property real total_bytes
                    required property real received_bytes
                    required property real speed_bps
                    required property bool boosted
                    required property string error
                    readonly property var d: ({ id: id, url: url, filename: filename, path: path, state: state, total_bytes: total_bytes, received_bytes: received_bytes, speed_bps: speed_bps, error: error })

                    width: parent.width
                    implicitHeight: content.implicitHeight + 10

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius.sm
                        color: Theme.color.hover
                        opacity: rowHover.hovered ? 1 : 0
                        Behavior on opacity { HoverAnim { entering: rowHover.hovered } }
                    }
                    HoverHandler { id: rowHover }

                    Column {
                        id: content
                        x: 8
                        y: 5
                        width: parent.width - 16
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 26
                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 30
                                    height: 20
                                    radius: Theme.radius.sm
                                    color: row.state === "completed" ? Theme.color.accentSoft : row.state === "failed" ? Qt.alpha(Theme.color.danger, 0.16) : Theme.color.surface3
                                    StyledText {
                                        anchors.centerIn: parent
                                        text: Downloads.ext(row.filename)
                                        font.pixelSize: Theme.font.sm - 1
                                        font.weight: Font.DemiBold
                                        color: row.state === "completed" ? Theme.color.accent : row.state === "failed" ? Theme.color.danger : Theme.color.textDim
                                    }
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.filename
                                    width: Math.min(implicitWidth, content.width - 38 - buttons.width - 10)
                                    elide: Text.ElideRight
                                    font.weight: Font.Medium
                                }
                            }
                            Row {
                                id: buttons
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0
                                IconButton {
                                    visible: row.state === "downloading"
                                    icon: "bolt"
                                    iconSize: 13
                                    active: row.boosted
                                    tooltip: row.boosted ? "Boosted" : "Boost: use more connections"
                                    onClicked: if (!row.boosted) Downloads.boost(row.id)
                                }
                                IconButton { visible: row.state === "downloading" || row.state === "queued"; icon: "pause"; iconSize: 13; tooltip: "Pause"; onClicked: Downloads.pause(row.id) }
                                IconButton { visible: row.state === "paused"; icon: "play"; iconSize: 13; tooltip: "Resume"; onClicked: Downloads.resume(row.id) }
                                IconButton { visible: row.state === "downloading" || row.state === "queued" || row.state === "paused"; icon: "close"; iconSize: 13; tooltip: "Cancel"; onClicked: Downloads.cancel(row.id) }
                                IconButton { visible: row.state === "failed" || row.state === "cancelled"; icon: "refresh"; iconSize: 13; tooltip: "Retry"; onClicked: Downloads.retry(row.id) }
                                IconButton { visible: row.state === "completed"; icon: "open"; iconSize: 13; tooltip: "Open file"; onClicked: Downloads.openFile(row.d) }
                                IconButton { visible: row.state === "completed"; icon: "folder"; iconSize: 13; tooltip: "Open folder"; onClicked: Downloads.openFolder(row.d) }
                                IconButton { icon: "copy"; iconSize: 13; tooltip: "Copy link"; onClicked: Downloads.copyLink(row.d) }
                                IconButton { visible: row.state === "completed" || row.state === "failed" || row.state === "cancelled"; icon: "trash"; iconSize: 13; tooltip: row.state === "completed" ? "Remove from the list (the file stays)" : "Remove"; onClicked: Downloads.remove(row.id) }
                            }
                        }

                        StyledText {
                            color: Theme.color.textDim
                            font.pixelSize: Theme.font.sm
                            font.features: { "tnum": 1 }
                            width: parent.width
                            elide: Text.ElideRight
                            text: row.state === "downloading" ? Downloads.facts([row.total_bytes > 0 ? Math.round(Downloads.progress(row.d) * 100) + "%" : "", Downloads.speedLabel(row.speed_bps), Downloads.amountLabel(row.d)])
                                : row.state === "paused" ? Downloads.facts(["Paused", Downloads.amountLabel(row.d)])
                                : row.state === "queued" ? "Queued"
                                : row.state === "failed" ? Downloads.errorLabel(row.error)
                                : row.state === "cancelled" ? "Cancelled"
                                : Downloads.sizeLabel(row.total_bytes > 0 ? row.total_bytes : row.received_bytes)
                        }

                        Rectangle {
                            width: parent.width
                            height: 3
                            radius: 1.5
                            color: Theme.color.surface3
                            visible: row.total_bytes > 0 && (row.state === "downloading" || row.state === "paused")
                            Rectangle {
                                width: parent.width * Downloads.progress(row.d)
                                height: parent.height
                                radius: parent.radius
                                color: Theme.color.accent
                                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }
}
