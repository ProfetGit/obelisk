pragma Singleton
import QtQuick
import Quickshell

// Unread counts and progress published by apps (via tools/obelisk-hub).
// Keyed by desktop file name without ".desktop", e.g. "vesktop".
Singleton {
    id: root
    property var byApp: ({})

    function update(json) {
        let d;
        try { d = JSON.parse(json); } catch (e) { return; }
        const key = String(d.app || "").replace(/^application:\/\//, "").replace(/\.desktop$/, "");
        if (!key) return;
        const prev = byApp[key] || {};
        const next = Object.assign({}, prev, d);
        const all = Object.assign({}, byApp);
        all[key] = next;
        byApp = all;
    }

    function forApp(appId, launcherUrl) {
        const fromUrl = String(launcherUrl || "").replace(/^applications:/, "").replace(/\.desktop$/, "");
        return byApp[fromUrl] || byApp[appId] || byApp[String(appId).toLowerCase()] || null;
    }
}
