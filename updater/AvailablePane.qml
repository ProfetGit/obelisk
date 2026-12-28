import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

// Not updating right now: either "up to date" or what's waiting, anything that
// blocks it, the lists, and the one big button.
Column {
    id: root
    width: parent ? parent.width : 400
    spacing: Theme.space.md

    property string expanded: ""
    readonly property var c: Updates.check
    readonly property bool upToDate: Updates.hasData && Updates.count === 0 && !c.blurRebuild
    readonly property bool aurWanted: Updates.prefs.includeAur && Updates.aurReady.length > 0

    function toggle(k) { expanded = expanded === k ? "" : k; }

    // ---- first check ----
    Row {
        visible: !Updates.hasData
        spacing: 10
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "refresh"
            size: 16
            color: Theme.color.textDim
            RotationAnimation on rotation { running: Updates.checking; loops: Animation.Infinite; from: 0; to: 360; duration: 1100 }
        }
        StyledText { text: Updates.checking ? "Looking for updates…" : "Not checked yet"; color: Theme.color.textDim }
    }

    // ---- up to date ----
    Row {
        visible: root.upToDate
        width: parent.width
        spacing: 12
        Rectangle {
            width: 40
            height: 40
            radius: 20
            color: Theme.color.accentSoft
            Icon { anchors.centerIn: parent; name: "check"; size: 20; strokeWidth: 2.2; color: Theme.color.accent }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            StyledText { text: "Everything is up to date"; font.pixelSize: Theme.font.lg; font.weight: Font.DemiBold }
            StyledText { text: "Checked " + Updates.ago(root.c.time); color: Theme.color.textDim; font.pixelSize: Theme.font.sm }
        }
    }

    // ---- summary ----
    Column {
        visible: Updates.hasData && !root.upToDate
        width: parent.width
        spacing: 6
        Row {
            spacing: 8
            StyledText {
                text: Updates.count
                font.pixelSize: Theme.font.huge
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            StyledText {
                anchors.baseline: parent.children[0].baseline
                text: Updates.count === 1 ? "update" : "updates"
                font.pixelSize: Theme.font.lg
                color: Theme.color.textDim
            }
        }
        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            color: Theme.color.textDim
            font.pixelSize: Theme.font.sm
            text: {
                const l = [];
                if (root.c.downloadBytes) l.push(Updates.bytes(root.c.downloadBytes) + " to download");
                l.push("checked " + Updates.ago(root.c.time));
                return l.join("  ·  ");
            }
        }
        // Notable parts, so a big update is understandable at a glance.
        Flow {
            width: parent.width
            spacing: 6
            topPadding: 4
            visible: (root.c.highlights ?? []).length > 0
            Repeater {
                model: root.c.highlights ?? []
                Rectangle {
                    required property var modelData
                    width: chip.implicitWidth + 18
                    height: 24
                    radius: 12
                    color: Theme.color.surface2
                    border.width: 1
                    border.color: Theme.color.border
                    StyledText { id: chip; anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: Theme.font.xs }
                }
            }
        }
        StyledText {
            width: parent.width
            visible: (root.c.restart ?? []).length > 0
            text: "You'll need to restart the computer afterwards."
            font.pixelSize: Theme.font.xs
            color: Theme.color.textFaint
            topPadding: 2
        }
    }

    // ---- things that block or need a word ----
    RestartNotice { visible: Updates.needsRestart && root.upToDate }

    Notice {
        visible: Updates.interrupted
        tone: "danger"
        title: "The last update was interrupted"
        text: "It stopped before finishing. Run it again to complete it."
    }
    Notice {
        visible: Updates.gameRunning && !root.upToDate
        icon: "monitor"
        title: "A game or full-screen app is running"
        text: "Updating waits until you close it, so nothing changes under a running game."
    }
    Repeater {
        model: Updates.blockingNews
        Notice {
            id: note
            required property var modelData
            tone: "danger"
            title: "Read this first: " + modelData.title
            text: "Arch Linux says this update may need a manual step. " + (modelData.summary ? modelData.summary.slice(0, 220) + "…" : "")
            UButton { icon: "open"; text: "Read it"; onClicked: { Quickshell.execDetached(["xdg-open", note.modelData.link]); Ui.close(); } }
            UButton { text: "I've read it"; onClicked: Updates.ack(note.modelData.link) }
        }
    }
    Notice {
        visible: Updates.lowDisk && !root.upToDate
        tone: "danger"
        icon: "warning"
        title: "Not enough free disk space"
        text: "The update needs about " + Updates.bytes(root.c.need) + " free; there is " + Updates.bytes(root.c.free) + "."
    }
    Notice {
        visible: Updates.busyElsewhere
        title: "Another installer is running"
        text: "Wait for it to finish, then check again."
    }
    Repeater {
        model: Updates.aurHeld
        Notice {
            id: note
            required property var modelData
            icon: "warning"
            title: modelData.name + " changed hands, so it waits"
            text: modelData.maintainer
                  ? "Its AUR page has a new owner (" + modelData.maintainer + ", was " + (modelData.before || "nobody") + "). Hijacked AUR packages are how malware spreads, so it isn't updated until you say so."
                  : "Nobody looks after it on the AUR any more, so it isn't updated automatically."
            UButton { icon: "open"; text: "Look at it"; onClicked: { Quickshell.execDetached(["xdg-open", "https://aur.archlinux.org/packages/" + note.modelData.name]); Ui.close(); } }
            UButton { text: "Trust and update"; onClicked: Updates.ack("aur:" + note.modelData.name) }
        }
    }
    Repeater {
        model: root.c.errors ?? []
        Notice { required property string modelData; title: "Couldn't check everything"; text: modelData }
    }

    // ---- lists ----
    Column {
        visible: Updates.hasData && !root.upToDate
        width: parent.width
        spacing: 2
        Group {
            title: "Apps"
            items: Updates.apps
            open: root.expanded === "apps"
            onToggled: root.toggle("apps")
        }
        Group {
            title: "System"
            sub: "drivers, desktop, libraries"
            items: Updates.system
            open: root.expanded === "system"
            onToggled: root.toggle("system")
        }
        Group {
            title: "Flatpak"
            items: Updates.flatpak
            open: root.expanded === "flatpak"
            onToggled: root.toggle("flatpak")
        }
        Group {
            title: "AUR"
            sub: Updates.prefs.includeAur ? "built on this PC" : "skipped"
            items: Updates.aur
            dim: !Updates.prefs.includeAur
            open: root.expanded === "aur"
            onToggled: root.toggle("aur")
        }
    }

    // ---- options ----
    Column {
        visible: Updates.hasData && !root.upToDate
        width: parent.width
        spacing: 6
        Toggle {
            visible: Updates.aur.length > 0
            text: "Include AUR apps"
            sub: "Built from source after the rest; takes longer and asks for the password once more."
            checked: Updates.prefs.includeAur
            onToggled: v => Updates.prefs.includeAur = v
        }
        Toggle {
            text: "Make a restore point first"
            sub: "A snapshot of the system to fall back to if something breaks. Old ones are cleared automatically."
            checked: Updates.prefs.snapshot
            onToggled: v => Updates.prefs.snapshot = v
        }
    }

    // ---- go ----
    Column {
        visible: Updates.hasData && !root.upToDate
        width: parent.width
        spacing: 7
        UButton {
            width: parent.width
            primary: true
            icon: "update"
            text: "Update everything"
            enabled: Updates.canStart
            onClicked: Updates.start(false)
        }
        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Theme.font.xs
            color: Theme.color.textFaint
            text: "Asks for your password once" + (root.aurWanted || root.c.blurRebuild ? ", and once more to install the AUR apps" + (root.c.blurRebuild && !root.aurWanted ? " (window blur must be rebuilt for the new KWin)" : "") : "") + "."
        }
    }

    // ---- tidy up (opt-in, asks for the password) ----
    Item {
        visible: Updates.hasData && (root.c.cacheBytes ?? 0) > 500 * 1024 * 1024
        width: parent.width
        height: 32
        StyledText {
            anchors.left: parent.left
            anchors.right: cleanBtn.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: "Old update downloads take " + Updates.bytes(root.c.cacheBytes ?? 0) + "."
            elide: Text.ElideRight
            font.pixelSize: Theme.font.sm
            color: Theme.color.textDim
        }
        UButton {
            id: cleanBtn
            anchors.right: parent.right
            text: "Free up space"
            enabled: !Updates.running
            onClicked: Updates.cleanCache()
        }
    }

    // ---- footer ----
    Item {
        visible: Updates.hasData && (root.upToDate ? (root.c.news ?? []).length > 0 : !!root.c.newsError)
        width: parent.width
        height: 20
        StyledText {
            visible: root.upToDate && (root.c.news ?? []).length > 0 && !!root.c.newsError === false
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Arch news: " + ((root.c.news ?? [])[0]?.title ?? "")
            width: parent.width - 20
            elide: Text.ElideRight
            font.pixelSize: Theme.font.xs
            color: newsLink.containsMouse ? Theme.color.text : Theme.color.textFaint
            MouseArea { id: newsLink; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Quickshell.execDetached(["xdg-open", (root.c.news ?? [])[0]?.link ?? "https://archlinux.org/news/"]); Ui.close(); } }
        }
        StyledText {
            visible: !!root.c.newsError && !root.upToDate
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Couldn't check the Arch news; worth a look at archlinux.org before big updates."
            width: parent.width
            elide: Text.ElideRight
            font.pixelSize: Theme.font.xs
            color: Theme.color.textFaint
        }
    }
}
