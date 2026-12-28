pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification server. Every notification stays in history until dismissed;
// pop-ups are a separate short-lived list. Do not disturb and gaming hold the
// pop-ups (critical ones still show outside games).
//
// Saving any shell file reloads it, and the server then hands every kept
// notification back: those are restored quietly, never announced again.
Singleton {
    id: root

    readonly property var history: server.trackedNotifications.values.slice().reverse()
    // History grouped per app, newest group first.
    readonly property var groups: {
        const out = [];
        for (const n of history) {
            const app = n.appName || "Notification";
            let g = out.find(x => x.app === app);
            if (!g) { g = { app: app, items: [] }; out.push(g); }
            g.items.push(n);
        }
        return out;
    }
    function dismissGroup(app) { for (const n of history.filter(x => (x.appName || "Notification") === app)) n.dismiss(); }

    // Muted apps: their notifications go quietly into the list, no pop-up or sound.
    function isMuted(app) { return Config.settings.mutedApps.indexOf(app) >= 0; }
    function setMuted(app, muted) {
        const l = Array.from(Config.settings.mutedApps).filter(a => a !== app);
        if (muted) l.push(app);
        Config.settings.mutedApps = l;
        if (muted) for (const n of history.filter(x => x.appName === app)) root.unpop(n.id);
    }
    // Survives a reload. Declared before the server so it is restored first.
    PersistentProperties {
        id: kept
        reloadableId: "obelisk-notifications"
        property int unread: 0
        property int heldWhilePlaying: 0
        property string times: "{}"        // id -> ms since epoch
    }
    property alias unread: kept.unread
    property alias heldWhilePlaying: kept.heldWhilePlaying
    readonly property var _times: JSON.parse(kept.times)
    readonly property int historyLimit: 100
    // The same message again this soon replaces the old one without a new pop-up.
    readonly property int repeatWindow: 15000

    // Pop-up queue as ids; the cards look the objects up with byId().
    signal popup(int id)
    signal unpop(int id)
    property var _objects: ({})

    function byId(id) { return _objects[id] ?? null; }
    function timeOf(n) { const t = _times[n?.id]; return t ? new Date(t) : new Date(); }
    function setTime(id, ms) {
        const t = JSON.parse(kept.times);
        if (ms) t[id] = ms; else delete t[id];
        kept.times = JSON.stringify(t);
    }
    function sameMessage(a, b) { return a.appName === b.appName && a.summary === b.summary && a.body === b.body && a.image === b.image; }

    function register(n) {
        const id = n.id;
        const objs = Object.assign({}, _objects); objs[id] = n; _objects = objs;
        n.closed.connect(() => {
            root.unpop(id);
            // A newer object may already own the id.
            if (root._objects[id] === n) root.setTime(id, 0);
        });
    }

    function ago(n) {
        const s = Math.max(0, (clock.date - timeOf(n)) / 1000);
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + " min";
        if (s < 86400) return Math.floor(s / 3600) + " h";
        return Qt.formatDate(timeOf(n), "d MMM");
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    function dismissAll() { for (const n of server.trackedNotifications.values.slice()) n.dismiss(); }

    // Picture for the app that sent it, "" when there is none (cards then show its first letter).
    function iconFor(n) {
        const i = n?.appIcon || n?.desktopEntry || "";
        if (i.startsWith("/")) return "file://" + i;
        if (i.startsWith("file:") || i.startsWith("image:")) return i;
        const name = String(n?.appName ?? "").toLowerCase();
        return (i && Quickshell.iconPath(i, true)) || (name && Quickshell.iconPath(name, true)) || "";
    }

    // Default action if the app offers one, otherwise just let it go.
    function activate(n) {
        const a = (n.actions || []).find(x => x.identifier === "default");
        if (a) a.invoke(); else n.dismiss();
    }

    // Kind of notification, from the standard "category" hint ("im.received" -> "im").
    function kindOf(n) { const c = String(n?.hints?.category ?? ""); return c ? c.split(".")[0] : ""; }
    function kindLabel(kind) {
        return ({ im: "messages", email: "emails", transfer: "downloads and transfers", device: "devices plugged in",
                  network: "network", presence: "online status", call: "calls", x: "system" })[kind] ?? kind;
    }
    // Case-insensitive: an app's reported name can change case between versions
    // (e.g. "Spotify" vs "spotify") without the user's quieted list going stale.
    function isSilencedApp(app) {
        const a = (app || "").toLowerCase();
        return Config.settings.silencedApps.some(x => x.toLowerCase() === a);
    }
    function isSilencedKind(kind) { return kind !== "" && Config.settings.silencedKinds.indexOf(kind) >= 0; }
    function isSilenced(n) { return isSilencedApp(n.appName) || isSilencedKind(kindOf(n)); }
    // The app itself asked us not to play a sound (freedesktop "suppress-sound" hint) -
    // the general, standards-based version of "this app already has its own sound".
    function suppressesSound(n) { const h = n?.hints?.["suppress-sound"]; return h === true || h === "true" || h === 1; }
    function toggleList(key, value, on) {
        const l = Array.from(Config.settings[key]).filter(x => x !== value);
        if (on) l.push(value);
        Config.settings[key] = l;
    }
    function setSilencedApp(app, on) { toggleList("silencedApps", app, on); }
    function setSilencedKind(kind, on) { toggleList("silencedKinds", kind, on); }

    // General guard against doubling up with an app's own sound: rather than a
    // per-app list (always one step behind the next app that does this), watch
    // PipeWire for any brand-new audio stream that isn't our own chime. If one
    // shows up within a beat of a notification - before or after, apps differ -
    // treat it as that app's own cue and stay quiet, whoever it was.
    readonly property int sameSoundWindow: 900
    property var _otherSoundTimes: []
    function _pruneOtherSoundTimes(now) { root._otherSoundTimes = root._otherSoundTimes.filter(t => now - t < root.sameSoundWindow + 400); }
    function _sawOtherSoundNear(now) {
        root._pruneOtherSoundTimes(now);
        return root._otherSoundTimes.some(t => Math.abs(now - t) < root.sameSoundWindow);
    }
    Process {
        id: soundWatch
        command: ["python3", "-I", Quickshell.shellDir + "/tools/sound-watch"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                let msg;
                try { msg = JSON.parse(line); } catch (e) { return; }
                if (msg.other) { root._otherSoundTimes.push(msg.ts); root._pruneOtherSoundTimes(Date.now()); }
            }
        }
        onExited: soundWatchRestart.start()
    }
    Timer { id: soundWatchRestart; interval: 1500; onTriggered: soundWatch.running = true }

    function playSound() {
        if (!Config.settings.notifSound) return;
        if (root._sawOtherSoundNear(Date.now())) return; // already made its own sound
        // A brief grace period for an app whose own cue lands just after it notifies
        // (the common order - IDM used to do this too, see daemon.py's suppress-sound
        // hint) - checked again once it elapses, so a late arrival still wins.
        chimeGuard.restart();
    }
    Timer {
        id: chimeGuard
        interval: 280
        onTriggered: {
            if (root._sawOtherSoundNear(Date.now())) return;
            sound.running = false;
            sound.running = true;
        }
    }
    // Tagged so sound-watch can tell our own chime apart from everything else.
    Process { id: sound; command: ["pw-play", "-P", "{ application.name = \"Obelisk Chime\" }", "--volume", "0.8", "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga"] }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        actionIconsSupported: true
        imageSupported: true
        inlineReplySupported: true

        onNotification: n => {
            n.tracked = true;
            root.register(n);
            // Handed back after a reload: it has been announced already.
            if (n.lastGeneration) { if (!root._times[n.id]) root.setTime(n.id, Date.now()); return; }

            // Apps that send the same thing again: keep only the newest copy.
            const now = Date.now();
            let repeat = false;
            for (const old of server.trackedNotifications.values.slice()) {
                if (old === n || old.id === n.id || !root.sameMessage(old, n)) continue;
                if (now - root.timeOf(old).getTime() < root.repeatWindow) repeat = true;
                old.expire();
            }
            root.setTime(n.id, now);
            const all = server.trackedNotifications.values;
            for (const old of all.slice(0, Math.max(0, all.length - root.historyLimit))) if (old !== n) old.expire();

            const critical = n.urgency === NotificationUrgency.Critical;
            const quiet = !critical && (GameMode.sleeping || Config.settings.dnd || root.isMuted(n.appName));
            // "Transient" ones are only worth showing now, never worth keeping.
            if (quiet && n.transient) { n.expire(); return; }
            if (!repeat && Ui.open !== "control" && !n.transient) root.unread++;
            // Playing: hold everything but urgent ones (like Do not disturb).
            if (GameMode.sleeping && !critical) { if (!repeat) root.heldWhilePlaying++; return; }
            if (quiet) return;
            if (repeat) return;
            root.popup(n.id);
            // Stay quiet for apps that already play their own sound: ones that say so
            // (the "suppress-sound" hint) and ones the user quieted from the "…" menu.
            if (n.urgency !== NotificationUrgency.Low && !root.isSilenced(n) && !root.suppressesSound(n)) root.playSound();
        }
    }

    // Seeing the list in the control center counts as read.
    Connections {
        target: Ui
        function onOpenChanged() { if (Ui.open === "control") root.unread = 0; }
    }

    // Back from a game: one quiet summary instead of a burst.
    property int summary: 0
    Connections {
        target: GameMode
        function onSleepingChanged() {
            if (!GameMode.sleeping && root.heldWhilePlaying > 0) {
                root.summary = root.heldWhilePlaying;
                root.heldWhilePlaying = 0;
                root.popup(-1);
            }
        }
    }
}
