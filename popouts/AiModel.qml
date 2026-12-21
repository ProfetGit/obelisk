import QtQuick

// The 3D model cards in an answer.
Column {
    id: root
    property var payload: []
    readonly property var items: (Array.isArray(payload) ? payload : [payload]).filter(v => v && v.path).slice(0, 4)
    spacing: 8

    Repeater {
        model: root.items
        AiModelView {
            required property var modelData
            width: root.width
            path: String(modelData.path)
        }
    }
}
