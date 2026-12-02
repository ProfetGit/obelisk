import QtQuick

Rectangle {
    id: root
    required property var ctl
    property bool editing: false
    property var completions: []
    signal focusRestore()

    height: 32
    radius: Theme.radius.md
    color: Theme.color.surface2
    border.width: 1
    border.color: editing ? Theme.color.accent : (fieldHover.hovered ? Theme.color.textFaint : Theme.color.border)
    Behavior on border.color { HoverColor { entering: root.editing || fieldHover.hovered } }
    HoverHandler { id: fieldHover }

    function startEdit() {
        if (editing) return;
        editing = true;
        input.text = ctl.path;
        input.forceActiveFocus();
        input.selectAll();
    }
    function cancel() {
        editing = false;
        completions = [];
        focusRestore();
    }
    function submit() {
        const t = input.text.trim();
        editing = false;
        completions = [];
        if (t && t !== ctl.path) {
            const full = t.startsWith("~") || t.startsWith("/") || t.startsWith("file:") || t.startsWith("trash:") ? t : ctl.path + "/" + t;
            ctl.navigate(full);
        }
        focusRestore();
    }
    function refreshCompletions() {
        if (!editing) return;
        const r = ctl.complete(input.text);
        completions = r.items ? r.items.slice(0, 8).map(n => ({ name: n, dir: r.dir })) : [];
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.editing
        cursorShape: Qt.IBeamCursor
        onClicked: root.startEdit()
    }

    Item {
        id: viewport
        anchors.fill: parent
        anchors.margins: 4
        clip: true
        visible: !root.editing

        Row {
            id: row
            height: parent.height
            x: Math.min(0, viewport.width - width)
            Behavior on x { Anim {} }
            spacing: 0
            Repeater {
                model: root.ctl.crumbs
                delegate: Row {
                    id: seg
                    required property var modelData
                    required property int index
                    height: row.height
                    Item {
                        visible: seg.index > 0
                        width: 14
                        height: parent.height
                        Icon { anchors.centerIn: parent; name: "chevronRight"; size: 12; color: Theme.color.textFaint }
                    }
                    Item {
                        width: lbl.implicitWidth + 18
                        height: parent.height
                        readonly property bool last: seg.index === root.ctl.crumbs.length - 1
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius.sm
                            color: Theme.color.hover
                            opacity: (segMouse.containsMouse || dz.containsDrag) ? 1 : 0
                            Behavior on opacity { HoverAnim { entering: segMouse.containsMouse || dz.containsDrag } }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius.sm
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.color.accent
                            opacity: dz.containsDrag ? 1 : 0
                            Behavior on opacity { HoverAnim { entering: dz.containsDrag } }
                        }
                        StyledText {
                            id: lbl
                            anchors.centerIn: parent
                            text: seg.modelData.name
                            color: parent.last || segMouse.containsMouse ? Theme.color.text : Theme.color.textDim
                            font.weight: parent.last ? Font.Medium : Font.Normal
                        }
                        MouseArea {
                            id: segMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.ctl.navigate(seg.modelData.path)
                        }
                        DropArea {
                            id: dz
                            anchors.fill: parent
                            keys: ["text/uri-list"]
                            onDropped: drop => {
                                if (drop.hasUrls) {
                                    root.ctl.dropUrls(drop.urls, seg.modelData.path, drop.proposedAction);
                                    drop.accept(Qt.CopyAction);
                                }
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            visible: row.width > viewport.width
            width: 28
            height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.color.surface2 }
                GradientStop { position: 1; color: "transparent" }
            }
        }
    }

    TextInput {
        id: input
        visible: root.editing
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.color.text
        selectionColor: Theme.color.accent
        selectedTextColor: Theme.color.accentText
        font.family: Theme.font.mono
        font.pixelSize: Theme.font.md
        clip: true
        selectByMouse: true
        onTextEdited: root.refreshCompletions()
        onActiveFocusChanged: if (!activeFocus && root.editing) Qt.callLater(() => { if (root.editing && !input.activeFocus) root.cancel(); })
        Keys.onEscapePressed: root.cancel()
        Keys.onReturnPressed: root.submit()
        Keys.onEnterPressed: root.submit()
        Keys.onTabPressed: {
            const r = root.ctl.complete(text);
            if (r.common && r.common.length >= text.length) { text = r.common; cursorPosition = text.length; }
            root.refreshCompletions();
        }
    }

    Rectangle {
        id: popup
        visible: root.editing && root.completions.length > 0
        y: parent.height + 6
        width: parent.width
        height: compCol.height + 10
        radius: Theme.radius.md
        color: Theme.color.surface
        border.width: 1
        border.color: Theme.color.border
        z: 50
        Column {
            id: compCol
            x: 5
            y: 5
            width: parent.width - 10
            Repeater {
                model: root.completions
                delegate: Item {
                    required property var modelData
                    width: compCol.width
                    height: 28
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius.sm
                        color: Theme.color.hover
                        opacity: cm.containsMouse ? 1 : 0
                    }
                    Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; name: "folder"; size: 14; color: Theme.color.textDim }
                    StyledText {
                        x: 32
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 40
                        text: modelData.name
                        elide: Text.ElideRight
                        font.family: Theme.font.mono
                        font.pixelSize: Theme.font.sm
                    }
                    MouseArea {
                        id: cm
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            const d = modelData.dir === "/" ? "" : modelData.dir;
                            input.text = d + "/" + modelData.name + "/";
                            input.cursorPosition = input.text.length;
                            root.refreshCompletions();
                            input.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
}
