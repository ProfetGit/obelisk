pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import org.kde.taskmanager as TM

// Shut down / restart / log out, done kindly:
//  1. ask every open window to close (apps get to say "Save changes?"),
//  2. if an app is still open after a moment, show which one and why, with
//     Show / Close anyway / Cancel,
//  3. warn about anything holding the PC on (an update installing, another
//     program's shut-down block),
//  4. only then hand over to KDE (org.kde.Shutdown) to end the session.
// The screen (session/SessionOverlay.qml) animates through all of it, so the
// last picture before the PC turns off is a calm dark one, not a frozen desktop.
Singleton {
    id: root

    // "shutdown" | "restart" | "logout" | "firmware"
    property string action: ""
    // idle → closing → (waiting) → ending → (stuck)
    property string phase: "idle"
    readonly property bool active: phase !== "idle"
    // Apps still open: [{ key, pid, appId, name, icon, windows, state, since }]
    //   state: "closing" | "asking" (opened a question, e.g. "Save changes?") | "slow"
    property var apps: []
    // How many apps there were when it started (for the "3 of 5 closed" line).
    property int total: 0
    // Things holding the PC on: [{ who, why, ours }]
    property var blockers: []
    // The full screen steps aside so you can answer an app.
    property bool aside: false
    property string asideFor: ""
    // Tests: dry = nothing is closed or shut down (fake apps); onlyPids = close
    // only these processes' windows and stop before shutting down.
    property bool dry: false
    property var onlyPids: []
    readonly property bool testing: dry || onlyPids.length > 0
    property string testResult: ""

    readonly property var words: ({
        shutdown: { title: "Shutting down", done: "See you soon", button: "Shut down" },
        restart: { title: "Restarting", done: "Back in a moment", button: "Restart" },
        logout: { title: "Logging out", done: "Bye for now", button: "Log out" },
        firmware: { title: "Restarting to BIOS", done: "Opening the BIOS", button: "Restart to BIOS" }
    })
    readonly property var w: words[action] ?? words.shutdown

    function start(a) {
        if (active || !words[a]) return;
        action = a;
        aside = false;
        asideFor = "";
        blockers = [];
        testResult = "";
        phase = "closing";
        Ui.close();
        startedAt = Date.now();
        if (dry) { apps = fakeApps(); total = apps.length; tick.restart(); return; }
        apps = snapshot().map(x => Object.assign(x, { state: "closing", since: Date.now() }));
        total = apps.length;
        for (const app of apps) for (const k of app.keys) closeWindow(k);
        inhibitors.running = true;
        tick.restart();
    }

    function cancel() {
        if (!active || phase === "ending") return;
        tick.stop();
        stuckTimer.stop();
        phase = "idle";
        aside = false;
        dry = false;
        onlyPids = [];
        apps = [];
    }

    // ---- windows ----------------------------------------------------------
    readonly property var model: Tasks.windows
    function winKey(idx) { return JSON.stringify(model.data(idx, TM.AbstractTasksModel.WinIdList) || []); }
    // One entry per app (process); its windows are listed by key.
    function snapshot() {
        const byPid = {};
        const n = model.rowCount();
        for (let i = 0; i < n; i++) {
            const idx = model.index(i, 0);
            const pid = model.data(idx, TM.AbstractTasksModel.AppPid) || 0;
            if (onlyPids.length && onlyPids.indexOf(pid) < 0) continue;
            const appId = model.data(idx, TM.AbstractTasksModel.AppId) || "";
            const name = model.data(idx, TM.AbstractTasksModel.AppName) || model.data(idx, Qt.DisplayRole) || "An app";
            const e = DesktopEntries.heuristicLookup(appId);
            const k = String(pid || appId || i);
            if (!byPid[k]) byPid[k] = { key: k, pid: pid, appId: appId, name: e?.name || name, icon: Search.appIcon(e?.icon || appId), keys: [], titles: [], attention: false };
            byPid[k].keys.push(winKey(idx));
            byPid[k].titles.push(model.data(idx, Qt.DisplayRole) || "");
            if (model.data(idx, TM.AbstractTasksModel.IsDemandingAttention)) byPid[k].attention = true;
        }
        return Object.values(byPid);
    }
    function findIndex(key) {
        const n = model.rowCount();
        for (let i = 0; i < n; i++) {
            const idx = model.index(i, 0);
            if (winKey(idx) === key) return idx;
        }
        return null;
    }
    function closeWindow(key) {
        const idx = findIndex(key);
        if (idx) model.requestClose(idx);
    }
    function showApp(key) {
        const app = apps.find(a => a.key === key);
        if (!app) return;
        aside = true;
        asideFor = app.name;
        if (dry) return;
        // Newest window first: that's usually the question the app just asked.
        const now = snapshot().find(a => a.key === key);
        const keys = now ? now.keys : app.keys;
        const idx = findIndex(keys[keys.length - 1]);
        if (idx) model.requestActivate(idx);
    }
    function backFromAside() { aside = false; asideFor = ""; }
    function forceClose(key) {
        const app = apps.find(a => a.key === key);
        if (!app) return;
        if (dry) { apps = apps.filter(a => a.key !== key); return; }
        if (app.pid > 0) {
            Quickshell.execDetached(["kill", "-TERM", String(app.pid)]);
            Quickshell.execDetached(["sh", "-c", "sleep 3; kill -0 " + app.pid + " 2>/dev/null && kill -KILL " + app.pid]);
        }
        apps = apps.map(a => a.key === key ? Object.assign({}, a, { state: "closing", since: Date.now(), forced: true }) : a);
    }
    // Ask an app to close again (e.g. after you pressed "Cancel" in its save question).
    function closeAgain(key) {
        const app = apps.find(a => a.key === key);
        if (!app || dry) return;
        const now = snapshot().find(a => a.key === key);
        for (const k of (now ? now.keys : app.keys)) closeWindow(k);
        apps = apps.map(a => a.key === key ? Object.assign({}, a, { asked: false, state: "closing", since: Date.now(), keys: now ? now.keys : a.keys }) : a);
    }
    // From the KWin script: process `pid` just opened a question box.
    function dialogFrom(pid) {
        if (!active || !pid) return;
        apps = apps.map(a => a.pid === pid ? Object.assign({}, a, { asked: true, state: "asking" }) : a);
        if (phase === "closing") phase = "waiting";
    }
    function forceCloseAll() { for (const a of apps) forceClose(a.key); }
    function ignoreBlockers() { blockers = blockers.filter(b => b.ours && b.hard); }

    // ---- the loop -----------------------------------------------------------
    property real startedAt: 0
    Timer {
        id: tick
        interval: 400
        repeat: true
        onTriggered: root.step()
    }
    function step() {
        if (phase === "ending" || phase === "stuck" || phase === "idle") return;
        if (!dry) {
            const now = snapshot();
            const t = Date.now();
            apps = apps.filter(a => now.some(n => n.key === a.key)).map(a => {
                const n = now.find(x => x.key === a.key);
                // A new window (or a request for attention) after we asked it to close
                // means it's asking you something.
                // Stays "asking" once seen, even after you dismiss the question.
                const asked = !!a.asked || n.keys.some(k => a.keys.indexOf(k) < 0) || n.attention;
                const state = asked ? "asking" : (t - a.since > 6000 ? "slow" : "closing");
                return Object.assign({}, a, { asked: asked, state: state, keys: a.keys.concat(n.keys.filter(k => a.keys.indexOf(k) < 0)), titles: n.titles });
            });
            // Our own updater counts as a blocker while it installs.
            const upd = Updates.running;
            blockers = blockers.filter(b => !b.ours).concat(upd ? [{ who: "System update", why: "An update is installing. Turning off now could leave the system broken.", ours: true, hard: true }] : []);
        }
        if (aside && !apps.some(a => a.name === asideFor)) backFromAside();
        const waited = Date.now() - startedAt;
        if (apps.length === 0 && blockers.length === 0) { finish(); return; }
        if (phase === "closing" && (waited > 2500 || blockers.length > 0 || apps.some(a => a.state === "asking"))) phase = "waiting";
    }

    function finish() {
        tick.stop();
        aside = false;
        phase = "ending";
        endTimer.restart();
    }
    // Let the goodbye animation play before the session ends.
    Timer {
        id: endTimer
        interval: 1400
        onTriggered: {
            if (root.testing) {
                root.testResult = "would " + root.action + " now (test)";
                console.log("session test:", root.testResult);
                testReset.restart();
                return;
            }
            const c = ["qdbus6", "org.kde.Shutdown", "/Shutdown"];
            const cmd = root.action === "shutdown" ? c.concat(["org.kde.Shutdown.logoutAndShutdown"])
                      : root.action === "restart" ? c.concat(["org.kde.Shutdown.logoutAndReboot"])
                      : root.action === "logout" ? c.concat(["org.kde.Shutdown.logout"])
                      : ["systemctl", "reboot", "--firmware-setup"];
            console.log("session: ending,", root.action);
            Quickshell.execDetached(cmd);
            stuckTimer.restart();
        }
    }
    Timer { id: testReset; interval: 2500; onTriggered: { root.phase = "idle"; root.dry = false; root.onlyPids = []; } }
    // Still here long after asking KDE to end the session: something stopped it.
    Timer { id: stuckTimer; interval: 25000; onTriggered: if (root.phase === "ending") root.phase = "stuck" }
    function tryAgain() {
        phase = "closing";
        startedAt = Date.now();
        apps = snapshot().map(x => Object.assign(x, { state: "closing", since: Date.now() }));
        for (const app of apps) for (const k of app.keys) closeWindow(k);
        inhibitors.running = true;
        tick.restart();
    }
    // Straight to the system, skipping KDE's session end (last resort).
    function forceNow() {
        const cmd = action === "restart" || action === "firmware" ? ["systemctl", "reboot"] : action === "logout" ? ["loginctl", "terminate-user", Quickshell.env("USER")] : ["systemctl", "poweroff"];
        if (testing) { testResult = "would run " + cmd.join(" ") + " (test)"; return; }
        Quickshell.execDetached(cmd);
    }

    // Other programs that block shutting down (logind "block" inhibitors).
    Process {
        id: inhibitors
        command: ["systemd-inhibit", "--list", "--json=short", "--no-pager"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try { list = JSON.parse(text); } catch (e) { return; }
                const blocking = list.filter(i => i.mode === "block" && /(^|:)shutdown(:|$)/.test(i.what) && !/obelisk/i.test(i.who + i.why))
                    .map(i => ({ who: i.who || i.comm, why: i.why || "", ours: false }));
                root.blockers = root.blockers.filter(b => b.ours).concat(blocking);
            }
        }
    }

    function fakeApps() {
        const t = Date.now();
        return [
            { key: "1", name: "Kate", icon: Search.appIcon("kate"), state: "asking", since: t, keys: [], titles: ["notes.txt — Kate", "Close Document — Kate"] },
            { key: "2", name: "Zen Browser", icon: Search.appIcon("zen"), state: "closing", since: t, keys: [], titles: ["Zen"] },
            { key: "3", name: "Steam", icon: Search.appIcon("steam"), state: "slow", since: t - 9000, keys: [], titles: ["Steam"] }
        ];
    }

    // `qs ipc -c obelisk call session …`
    IpcHandler {
        target: "session"
        function start(a: string): string { root.start(a); return root.phase; }
        function cancel(): void { root.cancel(); }
        function forceAll(): void { root.forceCloseAll(); }
        // Pretend run with fake apps; nothing is closed, nothing shuts down.
        // stage: closing | waiting | aside | ending | stuck | blocked
        function preview(a: string, stage: string): string {
            root.dry = true;
            root.start(a);
            if (stage === "closing") { root.apps = root.apps.map(x => Object.assign({}, x, { state: "closing" })); tick.stop(); }
            else if (stage === "waiting") { root.phase = "waiting"; tick.stop(); }
            else if (stage === "blocked") { root.phase = "waiting"; root.apps = []; root.blockers = [{ who: "System update", why: "An update is installing. Turning off now could leave the system broken.", ours: true, hard: true }]; tick.stop(); }
            else if (stage === "aside") { root.phase = "waiting"; tick.stop(); root.showApp("1"); }
            else if (stage === "ending") { root.apps = []; }
            else if (stage === "stuck") { tick.stop(); root.phase = "stuck"; }
            return root.phase;
        }
        // Real closing, limited to these processes (comma-separated pids); stops before shutting down.
        function test(a: string, pids: string): string {
            root.onlyPids = pids.split(",").map(Number).filter(n => n > 0);
            root.start(a);
            return JSON.stringify(root.apps.map(x => x.name));
        }
        function state(): string {
            return JSON.stringify({ action: root.action, phase: root.phase, aside: root.aside, test: root.testResult,
                apps: root.apps.map(a => a.name + ":" + a.state), blockers: root.blockers.map(b => b.who) });
        }
    }
}
