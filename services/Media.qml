pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    readonly property list<MprisPlayer> players: Mpris.players.values
    readonly property MprisPlayer active: pick()

    readonly property bool present: active !== null && (active.trackTitle || "") !== ""
    readonly property bool playing: active?.isPlaying ?? false
    readonly property string title: active?.trackTitle ?? ""
    readonly property string artist: active?.trackArtist ?? ""
    readonly property string art: active?.trackArtUrl ?? ""
    readonly property real length: active?.length ?? 0
    property real position: 0
    readonly property real progress: length > 0 ? Math.min(1, position / length) : 0

    function isCadence(p) {
        const s = ((p.identity || "") + " " + (p.desktopEntry || "") + " " + (p.dbusName || "")).toLowerCase();
        return s.indexOf("cadence") >= 0;
    }

    function pick() {
        const ps = players;
        let cadence = null, playing = null;
        for (const p of ps) {
            if (isCadence(p)) {
                if (p.isPlaying) return p;
                cadence = p;
            } else if (p.isPlaying && !playing) {
                playing = p;
            }
        }
        if (playing) return playing;
        return cadence ?? (ps.length ? ps[0] : null);
    }

    onActiveChanged: position = active?.position ?? 0

    function toggle() { active?.togglePlaying(); }

    // Keyboard media keys: act and show the now-playing pop-up.
    signal osd()
    function key(what) {
        if (!active) return;
        if (what === "toggle") active.togglePlaying();
        else if (what === "next") active.next();
        else if (what === "previous") active.previous();
        else if (what === "stop") active.stop();
        else if (what === "pause") active.pause();
        osd();
    }
    // Start listening from nothing: Cadence starts quietly in the tray, and once
    // YouTube Music has loaded the last queue it is told to play. If no track
    // turns up (empty queue, sign-in), its window opens instead.
    readonly property MprisPlayer cadence: {
        for (const p of players) if (isCadence(p)) return p;
        return null;
    }
    property bool starting: false
    property real _startedAt: 0
    property bool _launched: false
    function startListening() {
        if (starting) return;
        if (cadence && (cadence.trackTitle || "") !== "") { Quickshell.execDetached(["cadence", "ctl", "play"]); return; }
        starting = true;
        _startedAt = Date.now();
        _launched = !cadence;
        _playSent = 0;
        if (cadence) Quickshell.execDetached(["cadence", "ctl", "play"]);
        else Quickshell.execDetached(["cadence", "--hidden"]);
        startWatch.restart();
    }
    function openCadence() { Quickshell.execDetached(["cadence"]); }
    property real _playSent: 0
    Timer {
        id: startWatch
        interval: 400
        repeat: true
        onTriggered: {
            const c = root.cadence;
            const now = Date.now();
            const hasTrack = !!c && (c.trackTitle || "") !== "";
            if (hasTrack && c.isPlaying) { root.starting = false; stop(); return; }
            if (hasTrack && now - root._playSent > 1500) {
                root._playSent = now;
                Quickshell.execDetached(["cadence", "ctl", "play"]);
            }
            if (now - root._startedAt > (root._launched ? 40000 : 8000)) {
                root.starting = false;
                stop();
                if (!hasTrack) root.openCadence();
            }
        }
    }

    function next() { active?.next(); }
    function previous() { active?.previous(); }
    function raise() { if (active?.canRaise) active.raise(); }

    Timer {
        interval: 1000
        repeat: true
        running: root.playing && !GameMode.sleeping
        triggeredOnStart: true
        onTriggered: { root.active.positionChanged(); root.position = root.active.position; }
    }
}
