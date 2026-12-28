import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

// While updating: what is happening now, one calm progress bar, the steps,
// cancel (only before anything is installed) and the raw output on request.
Column {
    id: root
    width: parent ? parent.width : 400
    spacing: Theme.space.md

    readonly property var p: Updates.progress
    readonly property bool fresh: Updates.starting && p.state !== "running"
    readonly property string step: fresh ? "auth" : (p.step ?? "auth")
    readonly property bool indeterminate: ["auth", "start", "sync", "keyring", "snapshot", "prepare", "aur-install"].indexOf(step) >= 0
    property bool details: false

    SystemClock { id: clock; precision: SystemClock.Seconds; enabled: Updates.running }

    readonly property real elapsed: p.started ? Math.max(0, clock.date.getTime() / 1000 - p.started) : 0
    function eta() {
        const f = p.percent ?? 0;
        if (f < 0.08 || elapsed < 20) return "";
        const left = elapsed * (1 - f) / f;
        if (left < 60) return "Less than a minute left";
        return "About " + Math.round(left / 60) + " min left";
    }

    readonly property var stages: {
        const l = [{ key: "password", text: "Password" }];
        if (Updates.prefs.snapshot) l.push({ key: "restore", text: "Restore point" });
        l.push({ key: "download", text: "Download" }, { key: "install", text: "Install" }, { key: "finish", text: "Finish" });
        if ((Updates.prefs.includeAur && Updates.aurReady.length) || Updates.check.blurRebuild || step.startsWith("aur")) l.push({ key: "aur", text: "AUR" });
        return l;
    }
    readonly property string stage: ({ auth: "password", start: "password", snapshot: "restore", sync: "download", keyring: "download",
                                       download: "download", prepare: "install", install: "install", hooks: "finish",
                                       flatpak: "finish", "aur-build": "aur", "aur-install": "aur" })[step] ?? "password"
    readonly property int stageIndex: stages.findIndex(s => s.key === stage)

    // ---- now ----
    Item {
        width: parent.width
        height: 30
        FadeText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            value: root.fresh ? "Starting" : (root.p.title ?? "Starting")
            font.pixelSize: Theme.font.xl
            font.weight: Font.DemiBold
        }
        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round((root.p.percent ?? 0) * 100) + "%"
            font.pixelSize: Theme.font.lg
            font.weight: Font.Medium
            font.features: { "tnum": 1 }
            color: Theme.color.textDim
        }
    }

    // ---- bar ----
    Rectangle {
        id: track
        width: parent.width
        height: 6
        radius: 3
        color: Theme.color.surface3
        clip: true

        Rectangle {
            height: parent.height
            radius: parent.radius
            color: Theme.color.accent
            width: Math.max(height, parent.width * (root.p.percent ?? 0))
            Behavior on width { Anim { duration: Theme.anim.xslow } }
        }
        // Waiting steps: a soft light sweeps across instead of a fake number.
        Rectangle {
            id: sweep
            visible: root.indeterminate && Updates.running
            width: parent.width * 0.28
            height: parent.height
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Theme.color.accent, 0) }
                GradientStop { position: 0.5; color: Qt.alpha(Theme.color.accent, 0.55) }
                GradientStop { position: 1; color: Qt.alpha(Theme.color.accent, 0) }
            }
            NumberAnimation on x {
                running: sweep.visible
                loops: Animation.Infinite
                from: -sweep.width
                to: track.width
                duration: 1600
                easing.type: Easing.InOutSine
            }
        }
    }

    // ---- detail ----
    Item {
        width: parent.width
        height: 18
        StyledText {
            anchors.left: parent.left
            anchors.right: etaText.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            font.pixelSize: Theme.font.sm
            color: Theme.color.textDim
            font.features: { "tnum": 1 }
            text: {
                const d = root.p.detail ?? "";
                if (root.fresh) return "The password window may appear behind other windows";
                if ((root.step === "download" || root.step === "install" || root.step === "aur-build") && root.p.total)
                    return (d ? d + "  ·  " : "") + (root.p.done ?? 0) + " of " + root.p.total;
                return d;
            }
        }
        StyledText {
            id: etaText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.eta()
            font.pixelSize: Theme.font.sm
            color: Theme.color.textFaint
        }
    }

    // ---- steps ----
    Flow {
        id: steps
        // With the AUR step there are six: closer together, so they stay on one line.
        readonly property bool tight: root.stages.length > 5
        width: parent.width
        spacing: tight ? 8 : 14
        topPadding: 2
        Repeater {
            model: root.stages
            Row {
                id: st
                required property var modelData
                required property int index
                readonly property bool done: index < root.stageIndex
                readonly property bool now: index === root.stageIndex
                spacing: steps.tight ? 3 : 5
                Item {
                    width: 14
                    height: 14
                    anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; visible: st.done; name: "check"; size: 14; strokeWidth: 2.2; color: Theme.color.accent }
                    Rectangle {
                        visible: !st.done
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: st.now ? Theme.color.accent : "transparent"
                        border.width: st.now ? 0 : 1.5
                        border.color: Theme.color.textFaint
                        SequentialAnimation on opacity {
                            running: st.now && Updates.running
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                            onStopped: parent.opacity = 1
                        }
                    }
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: st.modelData.text
                    font.pixelSize: Theme.font.xs
                    color: st.now ? Theme.color.text : st.done ? Theme.color.textDim : Theme.color.textFaint
                    font.weight: st.now ? Font.Medium : Font.Normal
                }
            }
        }
    }

    // ---- actions ----
    Item {
        width: parent.width
        height: 32
        UButton {
            anchors.left: parent.left
            text: root.details ? "Hide details" : "Show details"
            onClicked: root.details = !root.details
        }
        UButton {
            anchors.right: parent.right
            visible: root.p.canCancel === true
            text: "Cancel"
            confirm: "Click again to cancel"
            onClicked: Updates.cancel()
        }
    }

    // ---- raw output ----
    Rectangle {
        width: parent.width
        height: root.details ? logCol.implicitHeight + 16 : 0
        visible: height > 0
        clip: true
        radius: Theme.radius.sm
        color: Theme.color.base
        border.width: 1
        border.color: Theme.color.border
        Behavior on height { Anim {} }

        Column {
            id: logCol
            x: 10
            y: 8
            width: parent.width - 20
            Repeater {
                model: root.p.tail ?? []
                Text {
                    required property string modelData
                    width: logCol.width
                    text: modelData
                    elide: Text.ElideRight
                    color: modelData.startsWith("###") ? Theme.color.textDim : Theme.color.textFaint
                    font.family: Theme.font.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }
            }
            StyledText {
                topPadding: 6
                text: "Open the full log"
                font.pixelSize: Theme.font.xs
                color: logLink.containsMouse ? Theme.color.text : Theme.color.accent
                MouseArea { id: logLink; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Updates.openLog() }
            }
        }
    }

    StyledText {
        width: parent.width
        text: "You can close this card. The update keeps going and the computer won't sleep or shut down until it's done."
        wrapMode: Text.Wrap
        font.pixelSize: Theme.font.xs
        color: Theme.color.textFaint
    }
}
