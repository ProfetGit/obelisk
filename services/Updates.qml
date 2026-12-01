pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// System updates. Checking needs no password; installing runs
// tools/obelisk-updates as its own systemd user unit (survives shell restarts)
// and asks for the password once through pkexec. This file only reads the
// state files it writes and starts/cancels it.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/tools/obelisk-updates"
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/obelisk/updates"

    property var check: ({})
    property var progress: ({})
    property var history: []
    property bool checking: false
    property bool unitActive: false

    readonly property alias prefs: prefsAdapter

    // ---- derived -----------------------------------------------------------
    readonly property var repo: check.repo ?? []
    readonly property var apps: repo.filter(p => !!p.label)
    readonly property var system: repo.filter(p => !p.label)
    readonly property var aur: check.aur ?? []
    readonly property var aurReady: aur.filter(p => !p.held)
    readonly property var aurHeld: aur.filter(p => p.held)
    readonly property var flatpak: check.flatpak ?? []
    readonly property int count: repo.length + flatpak.length + (prefs.includeAur ? aurReady.length : 0)
    readonly property bool hasData: check.time !== undefined
    readonly property var blockingNews: (check.news ?? []).filter(n => n.blocking)
    readonly property bool lowDisk: (check.free ?? 1) < (check.need ?? 0)
    readonly property bool gameRunning: GameMode.sleeping || Tasks.activeFullscreen
    readonly property bool busyElsewhere: check.lock === "busy"
    readonly property bool canStart: count + (check.blurRebuild ? 1 : 0) > 0 && !running && !gameRunning
                                     && blockingNews.length === 0 && !lowDisk && !busyElsewhere

    property bool starting: false
    readonly property bool running: (progress.state === "running" && unitActive) || starting
    // A finished run stays on screen until dismissed.
    readonly property bool showResult: !running && progress.state !== undefined && progress.state !== "running"
                                       && prefs.dismissed !== String(progress.started)
    readonly property bool interrupted: progress.state === "running" && !unitActive && unitChecked

    // Restart pending: last good run needs one and we haven't booted since.
    property real bootTime: 0
    readonly property var lastRun: history.length ? history[0] : null
    readonly property var rebootReasons: lastRun && lastRun.result === "done" && (lastRun.ended * 1000) > bootTime ? (lastRun.reboot ?? []) : []
    readonly property bool needsRestart: rebootReasons.length > 0

    function reasonText(list) {
        const words = { kernel: "the Linux kernel", driver: "the NVIDIA driver", desktop: "the desktop", core: "core system parts" };
        const l = list.map(r => words[r] ?? r);
        return l.length > 1 ? l.slice(0, -1).join(", ") + " and " + l[l.length - 1] : (l[0] ?? "");
    }
    function bytes(n) {
        if (!n) return "0 MB";
        if (n >= 1e9) return (n / 1e9).toFixed(1) + " GB";
        return Math.max(1, Math.round(n / 1e6)) + " MB";
    }
    function ago(t) {
        if (!t) return "never";
        const s = Date.now() / 1000 - t;
        if (s < 90) return "just now";
        if (s < 3600) return Math.round(s / 60) + " min ago";
        if (s < 86400) return Math.round(s / 3600) + " h ago";
        return Math.round(s / 86400) + " days ago";
    }

    // ---- actions -------------------------------------------------------------
    function refresh() {
        if (checking || running) return;
        checking = true;
        checker.running = true;
    }
    function start(demo) {
        if (running || starter.running) return;
        if (!demo && !canStart) return;
        const args = ["run"];
        if (prefs.includeAur) args.push("--aur");
        if (!prefs.snapshot) args.push("--no-snapshot");
        if (demo) args.push("--demo");
        const py = ["python3", "-I", tool].concat(args);
        const wrap = demo ? py : ["systemd-inhibit", "--what=shutdown:sleep", "--who=Obelisk", "--why=Installing updates", "--mode=block"].concat(py);
        starter.command = ["systemd-run", "--user", "--unit=obelisk-update", "--collect", "--quiet", "--"].concat(wrap);
        if (progress.started) prefs.dismissed = String(progress.started);
        starting = true;
        startGuard.restart();
        starter.running = true;
        unitActive = true;
        unitPoll.restart();
    }
    function cancel() { Quickshell.execDetached(["python3", "-I", tool, "cancel"]); }
    function dismiss() { prefs.dismissed = String(progress.started); }
    function ack(link) { acker.command = ["python3", "-I", tool, "ack", link]; acker.running = true; }
    function openLog() { if (progress.log) Quickshell.execDetached(["xdg-open", progress.log]); }
    function openTerminal() {
        Quickshell.execDetached(["konsole", "--hold", "-e", "sudo", "pacman", "-Syu"]);
    }
    function restartNow() { Quickshell.execDetached(["qdbus6", "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logoutAndReboot"]); }
    function cleanCache() {
        cleaner.running = true;
    }

    // ---- processes -------------------------------------------------------------
    Process {
        id: checker
        command: ["python3", "-I", root.tool, "check"]
        onExited: { root.checking = false; checkFile.reload(); }
    }
    Process { id: starter; onExited: (code) => { if (code !== 0) console.warn("updates: systemd-run failed", code); } }
    Process { id: acker; onExited: checkFile.reload() }
    Process {
        id: cleaner
        command: ["python3", "-I", root.tool, "clean-cache"]
        onExited: root.refresh()
    }

    // Is the update unit alive? Polled only while a run claims to be going.
    property bool unitChecked: false
    Process {
        id: unitProbe
        command: ["systemctl", "--user", "is-active", "--quiet", "obelisk-update.service"]
        onExited: (code) => { root.unitActive = code === 0; root.unitChecked = true; }
    }
    Timer {
        id: unitPoll
        interval: 3000
        repeat: true
        running: root.progress.state === "running"
        triggeredOnStart: true
        onTriggered: unitProbe.running = true
    }
    Timer { id: startGuard; interval: 20000; onTriggered: root.starting = false }
    onProgressChanged: {
        if (progress.state === "running" && String(progress.started) !== prefs.dismissed) starting = false;
        if (progress.state && progress.state !== "running") { unitProbe.running = true; historyFile.reload(); }
    }

    // ---- state files -------------------------------------------------------------
    FileView {
        id: checkFile
        path: root.stateDir + "/check.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.check = JSON.parse(text()); } catch (e) {} }
    }
    FileView {
        id: progressFile
        path: root.stateDir + "/progress.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.progress = JSON.parse(text()); } catch (e) {} }
    }
    FileView {
        id: historyFile
        path: root.stateDir + "/history.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.history = JSON.parse(text()); } catch (e) {} }
    }
    FileView {
        path: "/proc/uptime"
        onLoaded: root.bootTime = Date.now() - parseFloat(text().split(" ")[0]) * 1000
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/obelisk/updates.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter() }
        JsonAdapter {
            id: prefsAdapter
            property bool includeAur: true      // AUR apps are built after the system update
            property bool snapshot: true        // btrfs restore point before installing
            property bool autoCheck: true
            property int checkHours: 4
            property string dismissed: ""       // run whose result card was closed
        }
    }

    // ---- background checks -------------------------------------------------------
    Timer {
        interval: Math.max(1, root.prefs.checkHours) * 3600 * 1000
        repeat: true
        running: root.prefs.autoCheck
        onTriggered: if (!GameMode.sleeping) root.refresh()
    }
    Timer {
        interval: 90 * 1000
        running: root.prefs.autoCheck
        onTriggered: if (!root.hasData || Date.now() / 1000 - root.check.time > 1800) root.refresh()
    }

    IpcHandler {
        target: "updates"
        function open(): void { Ui.show("updates"); }
        function check(): void { root.refresh(); }
        function demo(): void { root.start(true); Ui.show("updates"); }
        function dismiss(): void { root.dismiss(); }
        function state(): string {
            return `count=${root.count} repo=${root.repo.length} aur=${root.aur.length} flatpak=${root.flatpak.length} running=${root.running} step=${root.progress.step} pct=${root.progress.percent} restart=${root.needsRestart} canStart=${root.canStart} showResult=${root.showResult} dismissed=${root.prefs.dismissed} started=${root.progress.started}`;
        }
    }
}
