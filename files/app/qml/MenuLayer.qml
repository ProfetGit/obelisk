import QtQuick

Item {
    id: root
    anchors.fill: parent
    property bool open: false
    property var entries: []
    property var subEntries: []
    property bool subOpen: false
    signal picked(var entry)
    signal sliderMoved(string id, real value)
    signal closed()

    visible: open || primary.opacity > 0.01
    z: 900

    function show(list, x, y, up) {
        subOpen = false;
        entries = list;
        primary.hovered = -1;
        Qt.callLater(() => {
            primary.x = Math.max(8, Math.min(root.width - primary.width - 8, x));
            primary.y = Math.max(8, Math.min(root.height - primary.height - 8, up ? y - primary.height : y));
            open = true;
        });
    }
    function close() {
        if (!open) return;
        open = false;
        subOpen = false;
        closed();
    }

    function showSub(e, rowY) {
        if (!e.sub) { subOpen = false; return; }
        subEntries = e.sub;
        secondary.rowY = rowY;
        subOpen = true;
        Qt.callLater(() => {
            const right = primary.x + primary.width - 4;
            secondary.x = right + secondary.width + 8 > root.width ? primary.x - secondary.width + 4 : right;
            secondary.y = Math.max(8, Math.min(root.height - secondary.height - 8, primary.y + rowY));
        });
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.open
        acceptedButtons: Qt.AllButtons
        onPressed: root.close()
    }

    MenuCard {
        id: primary
        entries: root.entries
        shown: root.open
        onPicked: e => { root.picked(e); root.close(); }
        onSliderMoved: (id, v) => root.sliderMoved(id, v)
        onSubRequested: (e, rowY) => root.showSub(e, rowY)
    }
    MenuCard {
        id: secondary
        property real rowY: 0
        level: 1
        entries: root.subEntries
        shown: root.open && root.subOpen
        onPicked: e => { root.picked(e); root.close(); }
        onSliderMoved: (id, v) => root.sliderMoved(id, v)
    }
}
