pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Launcher data: apps, Steam games, files (plocate), calculator (qalc), usage ranking.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")

    property string query: ""
    property var results: []
    property var calc: null
    property var files: []

    property var usage: ({})
    property var games: []

    // Every launchable app, including ones hidden from the grid.
    readonly property var allApps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name))
    readonly property var apps: allApps.filter(a => Config.settings.hiddenApps.indexOf(a.id) < 0)

    // System Settings pages: hidden kcm_*.desktop files (DesktopEntries.applications
    // leaves hidden entries out, but byId finds them). Keywords come from the files.
    property var settingsPages: []
    Process {
        command: ["python3", "-I", Quickshell.shellDir + "/tools/settings-pages"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.settingsPages = JSON.parse(text)
                        .map(p => ({ entry: DesktopEntries.byId(p.id), keywords: p.keywords }))
                        .filter(p => p.entry !== null);
                } catch (e) {}
            }
        }
    }

    function isHidden(id) { return Config.settings.hiddenApps.indexOf(id) >= 0; }
    function setHidden(id, hidden) {
        const l = Array.from(Config.settings.hiddenApps).filter(x => x !== id);
        if (hidden) l.push(id);
        Config.settings.hiddenApps = l;
    }

    function isPinned(id) { return Config.settings.pinned.indexOf("applications:" + id + ".desktop") >= 0; }
    function setPinned(id, pinned) {
        const url = "applications:" + id + ".desktop";
        const l = Array.from(Config.settings.pinned).filter(x => x !== url);
        if (pinned) l.push(url);
        Config.settings.pinned = l;
    }

    // Session actions. confirm: needs a second Enter/click.
    readonly property var systemActions: [
        { name: "Lock screen", words: ["lock", "lock screen", "power"], icon: "system-lock-screen", cmd: ["loginctl", "lock-session"] },
        { name: "Obelisk settings", words: ["settings", "preferences", "obelisk", "accent", "colour", "color", "shortcuts", "dock", "options"], glyph: "gear", cmd: ["qs", "ipc", "-c", "obelisk", "call", "settings", "open"] },
        { name: "Ask the assistant", words: ["ai", "assistant", "claude", "chat", "ask"], glyph: "obelisk", cmd: ["qs", "ipc", "-c", "obelisk", "call", "ai", "toggle"] },
        { name: "Customize the top bar", words: ["top bar", "customize", "customise", "island", "bar", "icons"], glyph: "sliders", cmd: ["qs", "ipc", "-c", "obelisk", "call", "settings", "page", "topbar"] },
        { name: "Update the system", words: ["update", "updates", "upgrade", "software update"], icon: "system-software-update", cmd: ["qs", "ipc", "-c", "obelisk", "call", "updates", "open"] },
        { name: "Sleep", words: ["sleep", "suspend", "power"], icon: "system-suspend", cmd: ["systemctl", "suspend"] },
        { name: "Restart", words: ["restart", "reboot", "power"], icon: "system-reboot", confirm: "Press Enter or click again to restart", cmd: ["qs", "ipc", "-c", "obelisk", "call", "session", "start", "restart"] },
        { name: "Shut down", words: ["shut down", "shutdown", "power off", "turn off"], icon: "system-shutdown", confirm: "Press Enter or click again to shut down", cmd: ["qs", "ipc", "-c", "obelisk", "call", "session", "start", "shutdown"] },
        { name: "Log out", words: ["log out", "logout", "sign out", "power"], icon: "system-log-out", confirm: "Press Enter or click again to log out", cmd: ["qs", "ipc", "-c", "obelisk", "call", "session", "start", "logout"] }
    ]

    // ---- usage ----------------------------------------------------------
    FileView {
        id: usageFile
        path: Config.dir + "/usage.json"
        onLoaded: { try { root.usage = JSON.parse(text()); } catch (e) { root.usage = {}; } }
    }

    function score(id) {
        const u = usage[id];
        if (!u) return 0;
        const days = (Date.now() - u.last) / 86400000;
        return u.count / (1 + days / 7);
    }

    function bump(id) {
        const u = usage[id] || { count: 0, last: 0 };
        u.count += 1;
        u.last = Date.now();
        const next = Object.assign({}, usage);
        next[id] = u;
        usage = next;
        usageFile.setText(JSON.stringify(next));
    }

    // ---- favourites: ordered top-level items, each an app or a group ------
    // Stored as Config.settings.favourites: "app-id" or { name, apps: ["app-id"] }.
    function entryFor(id) { return apps.find(a => a.id === id) ?? null; }

    readonly property var favourites: {
        const out = [];
        const raw = Config.settings.favourites || [];
        for (let i = 0; i < raw.length; i++) {
            const it = raw[i];
            if (typeof it === "string") {
                const e = entryFor(it);
                if (e) out.push({ kind: "app", key: it, entry: e, raw: i });
            } else if (it && it.apps && it.apps.length !== undefined) {
                const entries = Array.from(it.apps).map(entryFor).filter(e => e !== null);
                if (entries.length) out.push({ kind: "group", key: "group:" + i + ":" + it.name, name: it.name || "Group", entries: entries, raw: i });
            }
        }
        return out;
    }

    function rawFavs() { return JSON.parse(JSON.stringify(Config.settings.favourites || [])); }
    function saveFavs(list) {
        // A group left with one app turns back into that app; empty groups go away.
        const clean = [];
        for (const it of list) {
            if (typeof it === "string") clean.push(it);
            else if (it.apps.length === 1) clean.push(it.apps[0]);
            else if (it.apps.length > 1) clean.push(it);
        }
        Config.settings.favourites = clean;
    }

    function isFavourite(id) {
        return (Config.settings.favourites || []).some(it => it === id || (it && it.apps && Array.from(it.apps).indexOf(id) >= 0));
    }

    function toggleFavourite(id) {
        if (isFavourite(id)) removeFavourite(id);
        else { const l = rawFavs(); l.push(id); saveFavs(l); }
    }

    function removeFavourite(id) {
        saveFavs(rawFavs().filter(it => it !== id).map(it => typeof it === "string" ? it : { name: it.name, apps: it.apps.filter(a => a !== id) }));
    }

    // Top-level reorder; indices are into `favourites` (raw indices are looked up).
    function moveFavourite(from, to) {
        const f = favourites;
        if (from === to || !f[from] || !f[to]) return;
        const l = rawFavs();
        const [it] = l.splice(f[from].raw, 1);
        l.splice(f[to].raw, 0, it);
        saveFavs(l);
    }

    // Drop favourite `from` onto `onto`: app+app makes a group, app+group joins it.
    function groupFavourites(from, onto) {
        const f = favourites;
        const a = f[from], b = f[onto];
        if (!a || !b || from === onto || a.kind !== "app") return;
        const l = rawFavs();
        if (b.kind === "group") l[b.raw].apps.push(a.key);
        else l[b.raw] = { name: "New group", apps: [b.key, a.key] };
        l.splice(a.raw, 1);
        saveFavs(l);
    }

    function renameGroup(index, name) {
        const g = favourites[index];
        if (!g || g.kind !== "group") return;
        const l = rawFavs();
        l[g.raw].name = name.trim() || "Group";
        saveFavs(l);
    }

    function ungroup(index) {
        const g = favourites[index];
        if (!g || g.kind !== "group") return;
        const l = rawFavs();
        l.splice(g.raw, 1, ...l[g.raw].apps);
        saveFavs(l);
    }

    // Take an app out of a group and put it right after the group.
    function removeFromGroup(index, id) {
        const g = favourites[index];
        if (!g || g.kind !== "group") return;
        const l = rawFavs();
        l[g.raw].apps = l[g.raw].apps.filter(a => a !== id);
        l.splice(g.raw + 1, 0, id);
        saveFavs(l);
    }

    function moveInGroup(index, from, to) {
        const g = favourites[index];
        if (!g || g.kind !== "group" || from === to) return;
        const l = rawFavs();
        const apps2 = l[g.raw].apps.filter(id => entryFor(id) !== null);
        const [it] = apps2.splice(from, 1);
        apps2.splice(to, 0, it);
        l[g.raw].apps = apps2;
        saveFavs(l);
    }

    readonly property var frequent: {
        const ranked = apps.filter(a => score("app:" + a.id) > 0 && !isFavourite(a.id))
            .sort((a, b) => score("app:" + b.id) - score("app:" + a.id));
        return ranked.slice(0, 12);
    }

    function appIcon(icon) {
        if (!icon) return Quickshell.iconPath("application-x-executable");
        if (icon.startsWith("/")) return "file://" + icon;
        return Quickshell.iconPath(icon, true) || Quickshell.iconPath("application-x-executable");
    }

    // ---- matching ---------------------------------------------------------
    // fuzzy: also accept letters in order (only used for names).
    function match(q, text, fuzzy) {
        if (!text) return 0;
        const t = text.toLowerCase();
        if (t === q) return 120;
        if (t.startsWith(q)) return 100;
        if (t.split(/[\s\-_.:]+/).some(w => w.startsWith(q))) return 80;
        if (t.indexOf(q) >= 0) return 60;
        if (!fuzzy || q.length < 2) return 0;
        let i = 0;
        for (const ch of t) if (ch === q[i]) i++;
        return i === q.length ? 25 : 0;
    }

    function rank(q) {
        const out = [];
        for (const a of allApps) {
            const s = Math.max(match(q, a.name, true),
                               0.7 * match(q, a.genericName),
                               0.6 * (a.keywords || []).reduce((m, k) => Math.max(m, match(q, k)), 0),
                               0.4 * (match(q, a.comment) >= 80 ? 80 : 0));
            if (s > 0) out.push({ kind: "app", group: "Apps", name: a.name, sub: isHidden(a.id) ? "Hidden from launcher" : ([a.genericName, a.comment].find(t => t && t !== a.name) ?? ""), icon: appIcon(a.icon), entry: a, key: "app:" + a.id, s: s + Math.min(40, score("app:" + a.id) * 4) });
        }
        for (const g of games) {
            const s = match(q, g.name, true);
            if (s > 0) out.push({ kind: "game", group: "Games", name: g.name, sub: "Steam", icon: g.icon ? "file://" + g.icon : Quickshell.iconPath("steam", "applications-games"), game: g, key: "game:" + g.id, s: s + Math.min(40, score("game:" + g.id) * 4) });
        }
        for (const p of settingsPages) {
            const k = p.entry;
            const s = Math.max(match(q, k.name), 0.75 * p.keywords.reduce((m, w) => Math.max(m, match(q, w)), 0), 0.5 * (match(q, k.comment) >= 80 ? 80 : 0));
            if (s >= 50) out.push({ kind: "setting", group: "Settings", name: k.name, sub: k.comment && k.comment !== k.name ? k.comment : "System Settings", icon: appIcon(k.icon), entry: k, key: "app:" + k.id, s: s - 10 });
        }
        for (const a of systemActions) {
            const s = Math.max(match(q, a.name), ...a.words.map(w => match(q, w)));
            if (s >= 60 && q.length >= 3) out.push({ kind: "system", group: "System", name: a.name, sub: "", glyph: a.glyph ?? "", icon: a.glyph ? "" : Quickshell.iconPath(a.icon, "system-run"), action: a, confirm: a.confirm, key: "system:" + a.name, s: s });
        }
        out.sort((a, b) => b.s - a.s);
        // Drop weak letter-order matches when there are real ones.
        const best = out.length ? out[0].s : 0;
        return out.filter(r => best < 50 || r.s >= 30).slice(0, 10);
    }

    function rebuild() {
        const q = query.trim().toLowerCase();
        if (!q) { results = []; return; }
        const list = [];
        const add = (group, items) => {
            if (!items.length) return;
            list.push({ kind: "header", name: group });
            for (const it of items) list.push(it);
        };
        if (calc) add("Calculator", [{ kind: "calc", name: calc.result, sub: calc.expr, icon: "", key: "calc" }]);
        const ranked = rank(q);
        add("System", ranked.filter(r => r.kind === "system"));
        add("Apps", ranked.filter(r => r.kind === "app"));
        add("Games", ranked.filter(r => r.kind === "game"));
        add("Settings", ranked.filter(r => r.kind === "setting").slice(0, 4));
        add("Files", files);
        const ask = { kind: "ask", name: "Ask the assistant “" + query.trim() + "”", sub: "Answers in the side panel", icon: "", key: "ask" };
        // Something worded like a question goes to the top, so Enter asks it.
        const question = /\?$/.test(q) || (/^(how|what|why|when|where|who|which|can|could|should|is|are|do|does|help|explain|write|make|find me|tell)\b/.test(q) && q.split(/\s+/).length >= 3);
        if (q.length >= 3 && !calc) {
            if (question) list.unshift({ kind: "header", name: "Assistant" }, ask);
            else add("Assistant", [ask]);
        }
        if (q.length >= 2)
            add("Web", [{ kind: "web", name: "Search the web for “" + query.trim() + "”", sub: "", icon: Quickshell.iconPath("internet-web-browser", "applications-internet"), key: "web" }]);
        results = list;
    }

    onQueryChanged: {
        rebuild();
        const q = query.trim();
        calc = null;
        files = [];
        calcTimer.restart();
        fileTimer.restart();
    }
    onCalcChanged: rebuild()
    onFilesChanged: rebuild()

    // ---- calculator ------------------------------------------------------
    function looksLikeMath(q) {
        if (q.startsWith("=")) return true;
        return /\d/.test(q) && (/[+\-*\/^%()×÷]/.test(q) || /\b(to|in|sqrt|sin|cos|tan|log|ln)\b/i.test(q));
    }

    Timer {
        id: calcTimer
        interval: 90
        onTriggered: {
            const q = root.query.trim().replace(/^=/, "");
            if (!root.looksLikeMath(root.query.trim())) return;
            calcProc.expr = q;
            calcProc.command = ["qalc", "-t", "--", q];
            calcProc.running = true;
        }
    }
    Process {
        id: calcProc
        property string expr
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.trim();
                if (r && r !== calcProc.expr && calcProc.expr === root.query.trim().replace(/^=/, "") && !/error|warning/i.test(r))
                    root.calc = { expr: calcProc.expr, result: r };
            }
        }
    }

    // ---- files -------------------------------------------------------------
    Timer {
        id: fileTimer
        interval: 260
        onTriggered: {
            const q = root.query.trim();
            if (q.length < 3 || root.looksLikeMath(q)) return;
            // /home is not in the plocate database here, so search it with fd
            // (skips hidden and git-ignored files).
            fileProc.running = false;
            fileProc.forQuery = q;
            fileProc.command = ["fd", "-i", "-F", "--max-results", "60", "--max-depth", "7",
                                "-E", "node_modules", "-E", "__pycache__", "-E", "build", "-E", "target",
                                "--", q, root.home];
            fileProc.running = true;
        }
    }
    Process {
        id: fileProc
        property string forQuery
        stdout: StdioCollector {
            onStreamFinished: {
                if (fileProc.forQuery !== root.query.trim()) return;
                const q = fileProc.forQuery.toLowerCase();
                const seen = [];
                for (const line of text.split("\n")) {
                    const p = line.replace(/\/$/, "");
                    if (!p.startsWith(root.home + "/")) continue;
                    const rel = p.slice(root.home.length + 1);
                    if (/(^|\/)\.|node_modules|__pycache__|\/build\/|\/target\//.test(rel)) continue;
                    const base = rel.split("/").pop();
                    if (base.toLowerCase().indexOf(q) < 0) continue;
                    seen.push({ path: p, rel: rel, base: base });
                }
                seen.sort((a, b) => a.rel.split("/").length - b.rel.split("/").length || a.rel.length - b.rel.length);
                root.files = seen.slice(0, 5).map(f => ({
                    kind: "file", group: "Files", name: f.base, sub: "~/" + f.rel.slice(0, Math.max(0, f.rel.length - f.base.length - 1)),
                    icon: Quickshell.iconPath(root.fileIcon(f.base), true) || Quickshell.iconPath("text-x-generic"), path: f.path, key: "file"
                }));
            }
        }
    }

    function fileIcon(name) {
        const ext = (name.match(/\.([a-z0-9]+)$/i) || [0, ""])[1].toLowerCase();
        if (!ext) return "folder";
        if (["png", "jpg", "jpeg", "webp", "gif", "svg"].includes(ext)) return "image-x-generic";
        if (["mp4", "mkv", "webm", "mov"].includes(ext)) return "video-x-generic";
        if (["mp3", "flac", "ogg", "wav"].includes(ext)) return "audio-x-generic";
        if (ext === "pdf") return "application-pdf";
        if (["zip", "tar", "gz", "7z", "rar", "zst"].includes(ext)) return "package-x-generic";
        if (["py", "js", "qml", "kt", "java", "rs", "c", "cpp", "sh", "json", "toml", "md"].includes(ext)) return "text-x-script";
        return "text-x-generic";
    }

    // ---- Steam -------------------------------------------------------------
    Process {
        id: steamProc
        command: ["python3", "-I", Quickshell.shellDir + "/tools/steam-games"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text);
                    const known = root.apps.map(a => a.execString || "").join("\n");
                    root.games = list.filter(g => known.indexOf("rungameid/" + g.id) < 0);
                } catch (e) {}
            }
        }
    }
    function refreshGames() { if (!steamProc.running) steamProc.running = true; }

    // ---- uninstall ---------------------------------------------------------
    readonly property string uninstallTool: Quickshell.shellDir + "/tools/obelisk-uninstall"
    property var uninstallMap: ({})
    property string uninstallingName: ""

    function uninstallInfo(id) { return (id && uninstallMap[id]) ? uninstallMap[id] : null; }

    Process {
        id: uninstallMapProc
        command: ["python3", "-I", root.uninstallTool, "map"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.uninstallMap = JSON.parse(text); } catch (e) {}
            }
        }
    }
    Timer {
        id: uninstallMapRefresh
        interval: 250
        onTriggered: if (!uninstallMapProc.running) uninstallMapProc.running = true
    }
    onAllAppsChanged: uninstallMapRefresh.restart()

    Process {
        id: uninstallProc
        property string pendingId: ""
        onExited: code => {
            if (code === 0 && pendingId) {
                if (root.isPinned(pendingId)) root.setPinned(pendingId, false);
                if (root.isFavourite(pendingId)) root.removeFavourite(pendingId);
                if (root.isHidden(pendingId)) root.setHidden(pendingId, false);
                const k = "app:" + pendingId;
                if (root.usage[k]) {
                    const next = Object.assign({}, root.usage);
                    delete next[k];
                    root.usage = next;
                    usageFile.setText(JSON.stringify(next));
                }
                uninstallMapRefresh.restart();
            }
            pendingId = "";
            root.uninstallingName = "";
        }
    }

    function uninstallApp(entry, info) {
        if (!entry || !info) return;
        if (uninstallProc.running) {
            Quickshell.execDetached(["notify-send", "-a", "Launcher", "-i", "dialog-information",
                                    "Uninstall in progress", "Please wait for " + uninstallingName + " to finish."]);
            return;
        }
        uninstallingName = entry.name || entry.id;
        uninstallProc.pendingId = entry.id;
        uninstallProc.command = ["python3", "-I", uninstallTool, "run", info.kind, info.target, entry.id, uninstallingName];
        uninstallProc.running = true;
    }

    // ---- actions -----------------------------------------------------------
    function launch(item, alt) {
        if (!item) return;
        if (item.kind === "app") { bump(item.key); item.entry.execute(); }
        else if (item.kind === "game") { bump(item.key); Quickshell.execDetached(["steam", "steam://rungameid/" + item.game.id]); }
        else if (item.kind === "file") {
            if (alt) Quickshell.execDetached(["obelisk-files", "--select", item.path]);
            else Quickshell.execDetached(["xdg-open", item.path]);
        } else if (item.kind === "calc") Quickshell.execDetached(["wl-copy", "--", item.name]);
        else if (item.kind === "setting") item.entry.execute();
        else if (item.kind === "system") Quickshell.execDetached(item.action.cmd);
        else if (item.kind === "ask") { const text = query.trim(); Qt.callLater(() => Ai.askFromLauncher(text)); }
        else if (item.kind === "web") Quickshell.execDetached(["xdg-open", Config.settings.webSearch.replace("%s", encodeURIComponent(query.trim()))]);
    }

    function launchApp(entry) { launch({ kind: "app", entry: entry, key: "app:" + entry.id }); }
}
