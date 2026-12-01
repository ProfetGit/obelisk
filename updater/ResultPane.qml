import QtQuick
import qs.theme
import qs.services
import qs.components

// After a run: what happened, in plain words, and what (if anything) to do.
Column {
    id: root
    width: parent ? parent.width : 400
    spacing: Theme.space.md

    readonly property var p: Updates.progress
    readonly property var r: p.result ?? {}
    readonly property bool ok: p.state === "done"
    readonly property bool cancelled: p.state === "cancelled"
    readonly property var counts: r.counts ?? {}
    readonly property int minutes: p.ended && p.started ? Math.max(1, Math.round((p.ended - p.started) / 60)) : 0

    function summary() {
        const parts = [];
        if (counts.upgraded) parts.push(counts.upgraded + " updated");
        if (counts.installed) parts.push(counts.installed + " new");
        if (counts.removed) parts.push(counts.removed + " removed");
        if (minutes) parts.push(minutes + " min");
        return parts.join("  ·  ");
    }

    Row {
        width: parent.width
        spacing: 12
        Rectangle {
            width: 40
            height: 40
            radius: 20
            color: root.ok ? Theme.color.accent : root.cancelled ? Theme.color.surface3 : Qt.alpha(Theme.color.danger, 0.18)
            Icon {
                anchors.centerIn: parent
                name: root.ok ? "check" : root.cancelled ? "close" : "warning"
                size: 20
                strokeWidth: 2.2
                color: root.ok ? Theme.color.accentText : root.cancelled ? Theme.color.textDim : Theme.color.danger
            }
        }
        Column {
            width: parent.width - 52
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            StyledText {
                width: parent.width
                text: root.ok ? ((root.r.reboot ?? []).length ? "Updated — restart to finish" : "All updated") : (root.r.title ?? "The update stopped")
                font.pixelSize: Theme.font.lg
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            StyledText {
                width: parent.width
                visible: text !== ""
                text: root.ok ? root.summary() : ""
                color: Theme.color.textDim
                font.pixelSize: Theme.font.sm
                font.features: { "tnum": 1 }
            }
        }
    }

    StyledText {
        width: parent.width
        visible: !root.ok
        text: root.r.text ?? ""
        wrapMode: Text.Wrap
        color: Theme.color.textDim
        lineHeight: 1.15
    }

    RestartNotice {
        reasons: root.r.reboot ?? []
        visible: root.ok && reasons.length > 0 && (root.p.ended ?? 0) * 1000 > Updates.bootTime
    }

    Repeater {
        model: root.ok ? (root.r.warnings ?? []) : []
        Notice {
            required property string modelData
            icon: "warning"
            title: modelData
        }
    }

    StyledText {
        width: parent.width
        visible: root.ok && (root.r.pacnew ?? []).length > 0
        text: (root.r.pacnew ?? []).length + " settings file" + ((root.r.pacnew ?? []).length > 1 ? "s have" : " has") + " a newer default version. Yours " + ((root.r.pacnew ?? []).length > 1 ? "were" : "was") + " kept; nothing to do unless something misbehaves."
        wrapMode: Text.Wrap
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
    }
    StyledText {
        width: parent.width
        visible: root.ok && !!root.r.snapshot
        text: "A restore point was saved before updating."
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
    }

    Flow {
        width: parent.width
        spacing: 8
        UButton {
            visible: !root.ok && root.r.action === "retry"
            primary: true
            icon: "refresh"
            text: "Try again"
            enabled: Updates.canStart
            onClicked: Updates.start(false)
        }
        UButton {
            visible: !root.ok && root.r.action === "terminal"
            icon: "open"
            text: "Open in a terminal"
            onClicked: Updates.openTerminal()
        }
        UButton {
            visible: !root.ok
            text: "Show the log"
            onClicked: Updates.openLog()
        }
        UButton {
            text: root.ok ? "Done" : "Close"
            onClicked: Updates.dismiss()
        }
    }
}
