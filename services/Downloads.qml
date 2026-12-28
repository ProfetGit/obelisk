pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Live state of the obelisk-idm daemon (tools/obelisk-idm/). The daemon owns
// the actual downloading, resuming and history; this just mirrors it and
// sends it commands. Runs `ctl.py watch`, which stays open and prints one
// JSON line per download event (first a full snapshot, then updates).
//
// Backed by a ListModel (not a plain JS array) so the popout's Repeater can
// update a row in place on every progress tick instead of tearing down and
// rebuilding every delegate each time — that's what caused the popup to look
// like it was constantly "refreshing".
Singleton {
    id: root

    readonly property string ctl: Quickshell.shellDir + "/tools/obelisk-idm/ctl.py"
    readonly property alias dlModel: _model
    ListModel { id: _model }

    readonly property var items: { const out = []; for (let i = 0; i < _model.count; i++) out.push(_model.get(i)); return out; }
    readonly property var active: items.filter(d => d.state === "queued" || d.state === "downloading" || d.state === "paused")
    readonly property var history: items.filter(d => d.state === "completed" || d.state === "failed" || d.state === "cancelled")
    readonly property var byId: { const m = {}; for (const d of items) m[d.id] = d; return m; }
    readonly property bool hasAny: _model.count > 0

    // A download that just finished keeps showing in the compact island for a
    // bit before dropping back to idle (it's always in `history` either way).
    property string justFinishedId: ""
    Timer { id: justFinishedTimer; interval: 10000; onTriggered: root.justFinishedId = "" }

    function _normalize(d) {
        return {
            id: d.id, url: d.url ?? "", filename: d.filename ?? "", path: d.path ?? "", state: d.state ?? "",
            total_bytes: (d.total_bytes === null || d.total_bytes === undefined) ? -1 : d.total_bytes,
            received_bytes: d.received_bytes ?? 0,
            speed_bps: d.speed_bps ?? 0,
            connections: d.connections ?? 0,
            boosted: d.boosted ?? false,
            error: d.error ?? "",
            created_at: d.created_at ?? "", updated_at: d.updated_at ?? "", completed_at: d.completed_at ?? ""
        };
    }
    function _indexOf(id) {
        for (let i = 0; i < _model.count; i++) if (_model.get(i).id === id) return i;
        return -1;
    }
    function _applySnapshot(downloads) {
        _model.clear();
        for (const d of downloads) _model.append(root._normalize(d));
    }
    function _applyUpdate(d) {
        const n = root._normalize(d);
        const idx = root._indexOf(d.id);
        const prevState = idx >= 0 ? _model.get(idx).state : null;
        if (idx >= 0) _model.set(idx, n);
        else _model.insert(0, n);
        if (prevState && prevState !== "completed" && prevState !== "failed" && (n.state === "completed" || n.state === "failed")) {
            root.justFinishedId = n.id;
            justFinishedTimer.restart();
        }
    }

    Process {
        id: watch
        command: ["python3", "-I", root.ctl, "watch"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                let msg;
                try { msg = JSON.parse(line); } catch (e) { return; }
                if (msg.event === "snapshot") root._applySnapshot(msg.downloads ?? []);
                else if (msg.event === "update" && msg.download) root._applyUpdate(msg.download);
            }
        }
        onExited: restart.start()
    }
    Timer { id: restart; interval: 1500; onTriggered: watch.running = true }

    function _run(cmd, id) { Quickshell.execDetached(["python3", "-I", root.ctl, cmd, id]); }
    function pause(id) { _run("pause", id); }
    function resume(id) { _run("resume", id); }
    function cancel(id) { _run("cancel", id); }
    function retry(id) { _run("retry", id); }
    function boost(id) { _run("boost", id); }
    // The daemon doesn't send an event for its own "remove" — drop it from
    // our model right away instead of waiting for one that never comes.
    function remove(id) {
        _run("remove", id);
        const idx = _indexOf(id);
        if (idx >= 0) _model.remove(idx);
        if (root.justFinishedId === id) root.justFinishedId = "";
    }

    function clearHistory() { for (const id of history.map(d => d.id)) remove(id); }

    function openFile(d) { Quickshell.execDetached(["xdg-open", d.path]); }
    function openFolder(d) { Quickshell.execDetached(["xdg-open", d.path.slice(0, d.path.lastIndexOf("/")) || "/"]); }
    function copyLink(d) { Quickshell.execDetached(["wl-copy", "--", d.url]); }

    function speedLabel(bps) {
        if (!bps || bps <= 0) return "";
        if (bps < 1024 * 1024) return Math.round(bps / 1024) + " KB/s";
        return Math.round(bps / (1024 * 1024)) + " MB/s";
    }
    function sizeLabel(bytes) {
        if (bytes === null || bytes === undefined || bytes < 0) return "";
        if (bytes < 1024 * 1024) return Math.round(bytes / 1024) + " KB";
        if (bytes < 1024 * 1024 * 1024) return Math.round(bytes / (1024 * 1024)) + " MB";
        return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GB";
    }
    // Never show received past total — a daemon-side counter hiccup (e.g.
    // a brief double-counted race during a boost) shouldn't read as having
    // downloaded more than the file's actual size.
    function receivedLabel(d) { return sizeLabel(d.total_bytes > 0 ? Math.min(d.received_bytes, d.total_bytes) : d.received_bytes); }
    // "129 MB / 286 MB", or just what has arrived when the site gave no size.
    function amountLabel(d) { return receivedLabel(d) + (d.total_bytes > 0 ? " / " + sizeLabel(d.total_bytes) : ""); }
    function facts(parts) { return parts.filter(p => p !== "").join("  ·  "); }
    function errorLabel(e) {
        if (!e) return "Failed";
        if (/\b(404|410)\b/.test(e)) return "The site no longer has this file";
        if (/\b(401|403)\b/.test(e)) return "The site refused it. Start it again from the web page";
        if (/\b5\d\d\b/.test(e)) return "The site has a problem right now. Try again later";
        if (/no space left/i.test(e)) return "The disk is full";
        if (/timed? ?out|unreachable|refused|reset|name resolution|name or service/i.test(e)) return "Lost the connection to the site";
        return e;
    }
    function progress(d) { return d.total_bytes > 0 ? Math.min(1, d.received_bytes / d.total_bytes) : 0; }

    // Short tag for a little file-type badge: "ZIP", "MP4", up to 4 chars, or
    // a generic fallback for anything without a recognisable extension.
    function ext(filename) {
        const i = filename.lastIndexOf(".");
        if (i < 0 || i === filename.length - 1) return "FILE";
        return filename.slice(i + 1, i + 5).toUpperCase();
    }
}
