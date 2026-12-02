pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification server. Every notification stays in history until dismissed;
// pop-ups are a separate short-lived list. Do not disturb and gaming hold the
// pop-ups (critical ones still show outside games).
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
    property int unread: 0
    property int heldWhilePlaying: 0

    // Pop-up queue as ids; the cards look the objects up with byId().
    signal popup(int id)
    signal unpop(int id)
    property var _objects: ({})
    property var _times: ({})

    function byId(id) { return _objects[id] ?? null; }
    function timeOf(n) { return _times[n?.id] ?? new Date(); }

    function ago(n) {
        const s = Math.max(0, (clock.date - timeOf(n)) / 1000);
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + " min";
        if (s < 86400) return Math.floor(s / 3600) + " h";
        return Qt.formatDate(timeOf(n), "d MMM");
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    function dismissAll() { for (const n of server.trackedNotifications.values.slice()) n.dismiss(); }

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
    function isSilencedApp(app) { return Config.settings.silencedApps.indexOf(app) >= 0; }
    function isSilencedKind(kind) { return kind !== "" && Config.settings.silencedKinds.indexOf(kind) >= 0; }
    function isSilenced(n) { return isSilencedApp(n.appName) || isSilencedKind(kindOf(n)); }
    function toggleList(key, value, on) {
        const l = Array.from(Config.settings[key]).filter(x => x !== value);
        if (on) l.push(value);
        Config.settings[key] = l;
    }
    function setSilencedApp(app, on) { toggleList("silencedApps", app, on); }
    function setSilencedKind(kind, on) { toggleList("silencedKinds", kind, on); }

    function playSound() {
        if (!Config.settings.notifSound) return;
        sound.running = false;
        sound.running = true;
    }
    Process { id: sound; command: ["pw-play", "--volume", "0.6", "/usr/share/sounds/ocean/stereo/message-new-instant.oga"] }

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
            const objs = Object.assign({}, root._objects); objs[n.id] = n; root._objects = objs;
            const times = Object.assign({}, root._times); times[n.id] = new Date(); root._times = times;
            n.closed.connect(() => root.unpop(n.id));
            if (Ui.open !== "control") root.unread++;

            const critical = n.urgency === NotificationUrgency.Critical;
            // Playing: hold everything but urgent ones (like Do not disturb).
            if (GameMode.sleeping && !critical) { root.heldWhilePlaying++; return; }
            if (Config.settings.dnd && !critical) return;
            if (root.isMuted(n.appName) && !critical) return;
            root.popup(n.id);
            if (n.urgency !== NotificationUrgency.Low && !root.isSilenced(n)) root.playSound();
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
