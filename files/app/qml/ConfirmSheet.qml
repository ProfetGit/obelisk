import QtQuick

Sheet {
    id: root
    property string title
    property string message
    property string confirmText: "Confirm"
    property bool danger: true
    property var onConfirm: null
    cardWidth: 400

    function ask(t, m, c, danger_, fn) {
        title = t; message = m; confirmText = c; danger = danger_; onConfirm = fn; open = true;
    }
    function accept() { const f = onConfirm; open = false; if (f) f(); }
    onDismissed: open = false

    StyledText { width: parent.width; text: root.title; font.pixelSize: Theme.font.lg; font.weight: Font.Medium; wrapMode: Text.Wrap }
    StyledText { width: parent.width; text: root.message; color: Theme.color.textDim; wrapMode: Text.Wrap; lineHeight: 1.15 }
    Item { width: 1; height: 2 }
    Row {
        anchors.right: parent.right
        spacing: 8
        Button { text: "Cancel"; onClicked: root.open = false }
        Button { text: root.confirmText; primary: !root.danger; danger: root.danger; onClicked: root.accept() }
    }
}
