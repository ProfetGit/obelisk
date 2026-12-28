import QtQuick
import qs.theme
import qs.services
import qs.components

// Past updates, newest first. Click one to see what changed.
Column {
    id: root
    width: parent ? parent.width : 400
    spacing: 2

    property string openId: ""

    function when(t) {
        const d = new Date(t * 1000);
        return Qt.formatDate(d, "d MMM yyyy") + ", " + Sys.clockTime(d);
    }
    function line(h) {
        if (h.result === "done") {
            const c = h.counts ?? {};
            const n = (c.upgraded ?? 0) + (c.installed ?? 0) + (c.downgraded ?? 0) + (c.reinstalled ?? 0);
            return n + " updated" + (c.removed ? ", " + c.removed + " removed" : "") + ((h.warnings ?? []).length ? "  ·  with notes" : "");
        }
        if (h.result === "cancelled") return "Cancelled";
        return "Failed: " + (h.error?.title ?? "stopped");
    }
    function verb(a) { return ({ upgraded: "", installed: "new", removed: "removed", downgraded: "older", reinstalled: "again" })[a] ?? a; }

    StyledText {
        visible: Updates.history.length === 0
        text: "No updates made with this yet."
        color: Theme.color.textDim
        topPadding: 4
        bottomPadding: 4
    }

    Repeater {
        model: Updates.history.slice(0, 15)
        Column {
            id: entry
            required property var modelData
            readonly property bool open: root.openId === modelData.id
            width: root.width

            Item {
                width: parent.width
                height: 44
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius.sm
                    color: Theme.color.hover
                    opacity: rowMouse.containsMouse ? 1 : 0
                    Behavior on opacity { HoverAnim { entering: rowMouse.containsMouse } }
                }
                Rectangle {
                    id: dot
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: entry.modelData.result === "done" ? Theme.color.accent : entry.modelData.result === "cancelled" ? Theme.color.textFaint : Theme.color.danger
                }
                Column {
                    anchors.left: dot.right
                    anchors.leftMargin: 12
                    anchors.right: chev.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    StyledText { text: root.when(entry.modelData.started); font.weight: Font.Medium }
                    StyledText { width: parent.width; text: root.line(entry.modelData); elide: Text.ElideRight; color: Theme.color.textDim; font.pixelSize: Theme.font.xs }
                }
                Icon {
                    id: chev
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    name: "chevronDown"
                    size: 15
                    color: Theme.color.textDim
                    rotation: entry.open ? 0 : -90
                    Behavior on rotation { Anim {} }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openId = entry.open ? "" : entry.modelData.id
                }
            }

            Item {
                width: parent.width
                height: entry.open ? Math.min(changes.contentHeight, 220) + 8 : 0
                clip: true
                Behavior on height { Anim { duration: Theme.anim.slow } }
                ListView {
                    id: changes
                    width: parent.width
                    height: parent.height - 8
                    model: entry.open ? (entry.modelData.changes ?? []) : []
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Item {
                        required property var modelData
                        width: ListView.view.width
                        height: 22
                        StyledText {
                            x: 30
                            width: parent.width * 0.55 - 30
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData[1] + (root.verb(modelData[0]) ? "  (" + root.verb(modelData[0]) + ")" : "")
                            elide: Text.ElideRight
                            font.pixelSize: Theme.font.xs
                        }
                        StyledText {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            width: parent.width * 0.45 - 10
                            horizontalAlignment: Text.AlignRight
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideLeft
                            text: modelData[2] ? modelData[2] + "  →  " + modelData[3] : modelData[3]
                            color: Theme.color.textFaint
                            font.pixelSize: Theme.font.xs
                            font.features: { "tnum": 1 }
                        }
                    }
                }
            }
        }
    }
}
