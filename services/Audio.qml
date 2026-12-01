pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property list<PwNode> nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => n.audio && !n.isSink && !n.isStream)
    // Apps currently playing sound.
    readonly property var streams: nodes.filter(n => n.audio && n.isStream && n.isSink)
    // Streams grouped per app (Minecraft opens several "java" streams).
    readonly property var streamGroups: {
        const groups = [];
        for (const n of streams) {
            const name = streamLabel(n);
            let g = groups.find(x => x.name === name);
            if (!g) { g = { name: name, icon: streamIcon(n), nodes: [] }; groups.push(g); }
            g.nodes.push(n);
        }
        return groups;
    }
    function groupVolume(g) { return g.nodes.reduce((m, n) => Math.max(m, n.audio?.volume ?? 0), 0); }
    function groupMuted(g) { return g.nodes.every(n => n.audio?.muted ?? false); }
    function setGroupVolume(g, v) { fromUi(); for (const n of g.nodes) if (n.audio) { n.audio.muted = false; n.audio.volume = v; } }
    function toggleGroupMute(g) { fromUi(); const m = !groupMuted(g); for (const n of g.nodes) if (n.audio) n.audio.muted = m; }

    // Apps currently recording (microphone in use).
    readonly property var recorders: nodes.filter(n => n.audio && n.isStream && !n.isSink)

    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false

    // Properties of nodes are only live while tracked.
    PwObjectTracker { objects: root.nodes }

    // Changes made from sliders in our own UI don't pop the on-screen display.
    property real uiChangeAt: 0
    function fromUi() { uiChangeAt = Date.now(); }

    function setVolume(v) { fromUi(); if (sink?.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1.5, v)); } }
    function toggleMute() { fromUi(); if (sink?.audio) sink.audio.muted = !sink.audio.muted; }
    function setMicVolume(v) { fromUi(); if (source?.audio) { source.audio.muted = false; source.audio.volume = Math.max(0, Math.min(1.5, v)); } }
    function toggleMicMute() { fromUi(); if (source?.audio) source.audio.muted = !source.audio.muted; }
    function useSink(n) { fromUi(); Pipewire.preferredDefaultAudioSink = n; }
    function useSource(n) { fromUi(); Pipewire.preferredDefaultAudioSource = n; }

    // Keyboard volume keys and scrolling on the bar icon (these do show the OSD).
    function step(dir, small) {
        if (!sink?.audio) return;
        const d = small ? 0.01 : 0.05;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, Math.round((sink.audio.volume + dir * d) / d) * d));
        osd("volume");
    }
    function micStep(dir) {
        if (!source?.audio) return;
        source.audio.muted = false;
        source.audio.volume = Math.max(0, Math.min(1, Math.round((source.audio.volume + dir * 0.05) * 20) / 20));
        osd("mic");
    }
    function keyMute() { if (sink?.audio) { sink.audio.muted = !sink.audio.muted; osd("volume"); } }
    function keyMicMute() { if (source?.audio) { source.audio.muted = !source.audio.muted; osd("mic"); } }
    function key(what) {
        if (what === "up") step(1, false);
        else if (what === "down") step(-1, false);
        else if (what === "up-small") step(1, true);
        else if (what === "down-small") step(-1, true);
        else if (what === "mute") keyMute();
        else if (what === "mic-mute") keyMicMute();
        else if (what === "mic-up") micStep(1);
        else if (what === "mic-down") micStep(-1);
    }

    signal osd(string kind)
    // Changes from elsewhere (other apps, pavucontrol) also show the OSD.
    property real startedAt: Date.now()
    function external(kind) { if (Date.now() - uiChangeAt > 500 && Date.now() - startedAt > 3000) osd(kind); }
    onVolumeChanged: external("volume")
    onMutedChanged: external("volume")
    onMicMutedChanged: external("mic")
    onSinkChanged: external("device")

    function label(n) {
        if (!n) return "";
        return n.nickname || n.description || n.name;
    }
    function streamLabel(n) {
        const p = n.properties || {};
        return p["application.name"] || n.description || n.name;
    }
    function streamIcon(n) {
        const p = n.properties || {};
        return p["application.icon-name"] || p["application.process.binary"] || "audio-volume-high";
    }
}
