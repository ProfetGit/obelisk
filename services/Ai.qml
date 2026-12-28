pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// The AI side panel's state. The assistant itself (tools/obelisk-ai) runs apart
// from the shell and keeps going when the panel is closed or the shell reloads;
// this connects to it and mirrors what it is doing.
Singleton {
    id: root

    readonly property ListModel messages: ListModel {}
    readonly property ListModel questions: ListModel {}   // waiting for Allow / No
    property bool busy: false
    property bool fresh: true           // the next words start a new answer instead of joining the last one
    property string step: ""
    property string note: ""
    property string suggestion: ""     // a likely next message, offered in the empty input box
    property string chatId: ""
    property string chatTitle: ""
    property var chats: []           // [{id, title, updated}], newest first
    property var found: null         // ids matching the history search, or null
    property var files: []           // paths waiting to be sent
    property string selection: ""    // highlighted text waiting to be sent
    property bool recording: false
    property bool writing: false     // turning speech into text
    property bool speaking: false
    property bool aside: false        // pinned panel steps out of the way (screen grab, file window)
    property bool unseen: false      // an answer arrived while the panel was closed
    property string view: "chat"     // chat | history | memory | activity | options
    property var memory: []          // [{id, text, kind}]
    property var activity: []        // what it did, newest first
    property var mcp: ({ enabled: true, servers: [] })   // connections (MCP servers)
    property var mcpCand: []         // servers found in the user's other Claude tools
    property string mcpError: ""
    readonly property int mcpActive: Config.settings.aiMcp !== false && mcp.enabled ? mcp.servers.filter(s => s.enabled).length : 0
    property var models: ({ codex: [], agy: [], have: { codex: false, agy: false, sandbox: true } })

    // ---- which brain answers ------------------------------------------------
    readonly property var order: ["none", "low", "medium", "high", "xhigh", "max", "ultra", "persistent"]
    readonly property var levelNames: ({ none: "None", low: "Low", medium: "Medium", high: "High", xhigh: "Extra", max: "Max", ultra: "Ultra", persistent: "Persistent" })
    readonly property var claudeModels: [
        { id: "quick", name: "Haiku", about: "Fastest. Light on your Claude limit" },
        { id: "smart", name: "Sonnet", about: "Balanced, good for everyday things" },
        { id: "deep", name: "Opus", about: "Most capable. Slower, uses the most of your limit" }
    ]
    readonly property string provider: Config.settings.aiProvider ?? "claude"
    readonly property var providers: {
        const l = [{ id: "claude", name: "Claude" }];
        if (models.have.codex) l.push({ id: "codex", name: "Codex" });
        if (models.have.agy) l.push({ id: "agy", name: "Antigravity" });
        l.push({ id: "local", name: "Local" });
        return l;
    }
    readonly property var codexModel: models.codex.find(m => m.id === Config.settings.aiCodexModel) ?? models.codex[0] ?? null
    readonly property var agyModel: models.agy.find(m => m.id === Config.settings.aiAgyModel) ?? models.agy[0] ?? null
    readonly property var levels: provider === "codex" ? (codexModel?.levels ?? ["low", "medium", "high"])
                                : provider === "agy" ? (agyModel?.levels ?? [])
                                : provider === "claude" ? ["low", "medium", "high", "xhigh", "max"] : []
    // The level asked for, or the nearest one this model has.
    readonly property string effort: {
        if (levels.length === 0) return "";
        const want = order.indexOf(Config.settings.aiEffort);
        let best = levels[0], gap = 99;
        for (const l of levels) { const g = Math.abs(order.indexOf(l) - want); if (g < gap) { gap = g; best = l; } }
        return best;
    }
    readonly property string effortName: levelNames[effort] ?? ""
    readonly property string modelName: provider === "codex" ? (codexModel?.name ?? "Codex")
                                      : provider === "agy" ? (agyModel?.name ?? "Antigravity")
                                      : provider === "local" ? "Local"
                                      : (claudeModels.find(m => m.id === Config.settings.aiMode)?.name ?? "Sonnet")
    readonly property string modelAbout: provider === "codex" ? "OpenAI's coding agent, through your ChatGPT subscription. Works in a fenced room unless Full access is on."
                                       : provider === "agy" ? "Google's Antigravity agent, through your Google subscription. Works in a fenced room unless Full access is on."
                                       : provider === "local" ? "Stays on this computer. Can only talk, and uses graphics memory"
                                       : (claudeModels.find(m => m.id === Config.settings.aiMode)?.about ?? "")
    function brain() {
        if (provider === "local") return { provider: "claude", mode: "private", model: "", effort: "medium" };
        if (provider === "codex") return { provider: "codex", mode: "smart", model: codexModel?.id ?? "", effort: effort };
        if (provider === "agy") return { provider: "agy", mode: "smart", model: agyModel?.id ?? "", effort: effort };
        return { provider: "claude", mode: Config.settings.aiMode, model: "", effort: effort };
    }
    property var rich: ({})          // card key -> what the daemon fetched for it
    property var lightbox: null      // {file, caption, url}: a picture shown large
    property var peeks: []           // pictures looked at during the answer in progress
    property var skills: []          // what "/" offers in the message box
    property string modelView: ""    // the 3D model open in the large window
    property string audioPlaying: ""    // the sound file playing in the chat, one at a time
    property bool mapHover: false    // the pointer is over a map, so the wheel zooms it
    property var thumbs: ({})        // product page -> {file, price}
    property var suggestions: []     // notes proposed from past chats
    property bool reviewing: false
    property string reviewNote: ""
    property bool chatForget: false  // the open chat teaches it nothing
    signal changed()
    signal opened()
    signal heard(string text)
    signal plainPaste()
    signal menuRequest(string kind)
    signal mcpForm(string mode)

    // ---- connection ------------------------------------------------------
    property string stamp: ""
    property var queue: []
    function send(obj) {
        const line = JSON.stringify(obj) + "\n";
        if (link.connected) { link.write(line); link.flush(); }
        else { queue = queue.concat([line]); connect(); }
    }
    function connect() { if (!link.connected && !ensure.running) ensure.running = true; }
    Process {
        id: ensure
        command: ["python3", "-I", Quickshell.shellDir + "/tools/obelisk-ai", "ensure"]
        stdout: StdioCollector { id: ensured }
        onExited: code => {
            if (code !== 0) { root.note = "The assistant could not start."; return; }
            try {
                const i = JSON.parse(ensured.text);
                root.stamp = i.stamp;
                link.connected = false;
                link.path = i.socket;
                link.connected = true;
            } catch (e) { root.note = "The assistant could not start."; }
        }
    }
    Socket {
        id: link
        parser: SplitParser {
            onRead: line => {
                let e;
                try { e = JSON.parse(line); } catch (x) { return; }
                root.handle(e);
            }
        }
        onConnectedChanged: {
            if (!connected) { root.busy = false; root.step = ""; root.questions.clear(); retry.restart(); return; }
            write(JSON.stringify({ type: "hello", stamp: root.stamp }) + "\n");
            for (const l of root.queue) write(l);
            flush();
            root.queue = [];
        }
    }
    Timer { id: retry; interval: 1500; onTriggered: root.connect() }
    Component.onCompleted: connect()

    // ---- the panel -------------------------------------------------------
    function show() { aside = false; connect(); view = "chat"; unseen = false; Ui.show("ai"); opened(); }
    function toggle() { if (Ui.open === "ai") Ui.close(); else show(); }
    Connections { target: Ui; function onOpenChanged() { if (Ui.open === "ai") root.unseen = false; } }

    function ask(text) {
        const t = text.trim();
        if (busy || (!t && !files.length && !selection)) return false;
        send(Object.assign({ type: "ask", text: t, files: files, selection: selection }, brain(), { length: Config.settings.aiLength, about: Config.settings.aiAbout, full: Config.settings.aiFullAccess, memory: Config.settings.aiMemory }));
        files = []; selection = ""; busy = true; step = "Thinking"; note = ""; suggestion = "";
        view = "chat";
        return true;
    }
    function retryLast() { if (!busy) send(Object.assign({ type: "retry" }, brain(), { length: Config.settings.aiLength, about: Config.settings.aiAbout, full: Config.settings.aiFullAccess, memory: Config.settings.aiMemory })); }
    function answer(id, ok, always) { send({ type: "answer", id: id, ok: ok, always: always === true }); drop(id); step = ok ? "Working" : "Thinking"; }
    function drop(id) { for (let i = questions.count - 1; i >= 0; i--) if (questions.get(i).qid === id) questions.remove(i); }
    property bool halted: false
    function stop() { halted = busy; send({ type: "stop" }); }
    onBusyChanged: {
        if (busy) { halted = false; return; }
        // Stopped before a word came: say so, or the message just hangs there.
        if (halted && messages.count && messages.get(messages.count - 1).role === "user") note = "Stopped.";
        halted = false;
    }
    function reset() { send({ type: "new" }); files = []; selection = ""; note = ""; view = "chat"; opened(); }
    function openChat(id) { send({ type: "open", id: id }); view = "chat"; opened(); }
    function remove(id) { send({ type: "delete", id: id }); }
    function rename(id, title) { send({ type: "rename", id: id, title: title }); }
    function search(q) { if (q.trim()) send({ type: "search", q: q }); else found = null; }
    function exportChat() { send({ type: "export" }); }
    function undo(ids) { send({ type: "undo", ids: ids }); }
    function clearLog() { send({ type: "clearlog" }); }
    // A question typed in the launcher: a fresh chat of its own.
    function askFromLauncher(text) {
        show();
        if (busy) { heard(text); note = "Still working on the last one. Your question is in the box."; return; }
        reset();
        ask(text);
    }
    function mcpSend(o) { send(Object.assign({ type: "mcp" }, o)); }
    function mcpAdd(name, spec, keep) { mcpSend({ action: "add", name: name, spec: spec, keep: keep ?? "" }); }
    function mcpJson(text) { mcpSend({ action: "json", text: text }); }
    function mcpToggle(name, on) { mcpSend({ action: "toggle", name: name, on: on }); }
    function mcpAll(on) { mcpSend({ action: "all", on: on }); }
    function mcpTrust(name, trust) { mcpSend({ action: "trust", name: name, trust: trust }); }
    function mcpTool(name, tool, on) { mcpSend({ action: "tool", name: name, tool: tool, on: on }); }
    function mcpProbe(name) { mcpSend({ action: "probe", name: name }); }
    function mcpProbeAll() { mcpSend({ action: "probeall" }); }
    function mcpRemove(name) { mcpSend({ action: "remove", name: name }); }
    function mcpCandidates() { mcpCand = []; mcpSend({ action: "candidates" }); }
    function mcpImport(names) { mcpSend({ action: "import", names: names }); }
    function noteAdd(text, kind) { send({ type: "note", action: "add", text: text, kind: kind ?? "about" }); }
    function noteEdit(id, text) { send({ type: "note", action: "edit", id: id, text: text }); }
    function noteRemove(id) { send({ type: "note", action: "remove", id: id }); }
    function noteClear() { send({ type: "note", action: "clear" }); }
    function learnChat(on) { chatForget = !on; send({ type: "learnchat", on: on }); }
    function review() { reviewNote = ""; suggestions = []; send({ type: "review" }); }
    function keep(list) { for (const s of list) noteAdd(s.text, s.kind); suggestions = []; }
    function mic() { if (!writing) send({ type: "record", on: !recording }); }
    function speak(text) { send({ type: "speak", text: text, voice: Config.settings.aiVoice }); }
    function hush() { send({ type: "hush" }); }
    function addFiles(paths) {
        const l = files.slice();
        for (const p of paths) if (p && l.indexOf(p) < 0 && l.length < 10) l.push(p);
        files = l;
    }
    function removeFile(p) { files = files.filter(x => x !== p); }
    // The file window would open underneath the panel, so the panel steps aside.
    function pickFiles() { Ui.close(); aside = true; send({ type: "pick" }); }
    function paste() { send({ type: "paste" }); }

    // ---- ask about a piece of the screen, or about highlighted text --------
    function askScreen() {
        Ui.close();
        aside = true;
        shot.path = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/obelisk-ai-" + Date.now() + ".png";
        delay.restart();
    }
    function askSelection() { grab.running = true; }
    Timer { id: delay; interval: 380; onTriggered: shot.running = true }
    Process {
        id: shot
        property string path: ""
        command: ["spectacle", "-b", "-r", "-n", "-o", path]
        onExited: check.running = true
    }
    Process {
        id: check
        command: ["test", "-s", shot.path]
        onExited: code => { root.aside = false; if (code === 0) { root.show(); root.addFiles([shot.path]); } }
    }
    Process {
        id: grab
        command: ["wl-paste", "--primary", "--no-newline", "--type", "text"]
        stdout: StdioCollector { id: grabbed }
        onExited: code => {
            root.selection = code === 0 ? grabbed.text.trim().slice(0, 20000) : "";
            root.show();
            if (!root.selection) root.note = "Highlight some text first, then press the shortcut again.";
        }
    }

    function tell(title, body) { Quickshell.execDetached(["notify-send", "-a", "Assistant", "-i", "dialog-information", "--", title, body]); }

    function handle(e) {
        if (e.ev === "history") {
            chatId = e.id; chatTitle = e.title; chatForget = e.forget === true;
            messages.clear();
            questions.clear();
            peeks = [];
            fresh = true;
            suggestion = e.next ?? "";
            for (const m of e.messages) messages.append({ role: m.role, body: m.text, time: m.t ?? 0, ref: m.ref ?? "", files: JSON.stringify(m.files ?? []) });
        } else if (e.ev === "sync") {
            busy = e.busy; step = e.step; recording = e.recording;
            if (e.busy) suggestion = "";
            fresh = !(e.busy && e.partial);
            if (!fresh) messages.append({ role: "assistant", body: e.partial, time: 0, ref: "", files: "" });
        } else if (e.ev === "chats") chats = e.list;
        else if (e.ev === "found") found = e.ids;
        else if (e.ev === "delta") {
            const last = messages.count - 1;
            if (last >= 0 && messages.get(last).role === "assistant" && !fresh) messages.setProperty(last, "body", messages.get(last).body + e.text);
            else messages.append({ role: "assistant", body: e.text, time: Math.floor(Date.now() / 1000), ref: "", files: "" });
            fresh = false;
            step = "";
        } else if (e.ev === "step") step = e.text;
        else if (e.ev === "permission") {
            drop(e.id);
            questions.append({ qid: e.id, title: e.title, detail: e.detail, body: e.body, browser: e.browser === true });
            // Never pops open over what you are doing; the bar button and a note say so.
            if (Ui.open !== "ai") { unseen = true; tell("The assistant needs your OK", e.detail || e.title); }
        } else if (e.ev === "answered") drop(e.id);
        else if (e.ev === "cleared") questions.clear();
        else if (e.ev === "note") note = e.text;
        else if (e.ev === "error") messages.append({ role: "error", body: e.text, time: 0, ref: "", files: "" });
        else if (e.ev === "memory") memory = e.notes;
        else if (e.ev === "activity") activity = e.list;
        else if (e.ev === "rich") { const t = Object.assign({}, rich); t[e.key] = e.data; rich = t; return; }
        else if (e.ev === "models") models = { codex: e.codex, agy: e.agy, have: e.have };
        else if (e.ev === "peek") peeks = e.files;
        else if (e.ev === "skills") { skills = e.list; return; }
        else if (e.ev === "mcp") mcp = { enabled: e.enabled, servers: e.servers };
        else if (e.ev === "mcpcand") mcpCand = e.list;
        else if (e.ev === "mcperror") mcpError = e.text;
        else if (e.ev === "rewrite") { for (let i = messages.count - 1; i >= 0; i--) if (messages.get(i).role === "assistant") { messages.setProperty(i, "body", e.text); break; } }
        else if (e.ev === "thumb") { const t = Object.assign({}, thumbs); t[e.url] = { file: e.file, price: e.price }; thumbs = t; return; }
        else if (e.ev === "changed") messages.append({ role: "change", body: e.text, time: 0, ref: e.id, files: "" });
        else if (e.ev === "learned") messages.append({ role: "memo", body: e.text, time: 0, ref: e.id, files: "" });
        else if (e.ev === "reviewing") reviewing = e.on;
        else if (e.ev === "suggestions") { suggestions = e.list; reviewNote = e.problem; }
        else if (e.ev === "done") {
            busy = false; fresh = true; suggestion = e.next ?? ""; step = ""; questions.clear();
            // The previews stay with the answer they belong to.
            const end = messages.count - 1;
            if (peeks.length && end >= 0 && messages.get(end).role === "assistant") messages.setProperty(end, "files", JSON.stringify(peeks));
            peeks = [];
            if (Ui.open !== "ai") { unseen = true; if (Config.settings.aiNotify) tell("Your answer is ready", e.title || ""); }
        } else if (e.ev === "files") {
            aside = false;
            if (e.picked) show();
            addFiles(e.paths);
        } else if (e.ev === "nopaste") plainPaste();
        else if (e.ev === "recording") { recording = e.on; writing = e.writing === true; }
        else if (e.ev === "heard") { writing = false; if (e.text) heard(e.text); else note = "I didn't catch that. Try again, a bit closer to the microphone."; }
        else if (e.ev === "speaking") speaking = e.on;
        else if (e.ev === "saved") note = "Saved to Documents, in the folder “AI chats”.";
        changed();
    }

    IpcHandler {
        target: "ai"
        function toggle(): void { root.toggle(); }
        function screen(): void { root.askScreen(); }
        function text(): void { root.askSelection(); }
        function mcpform(mode: string): void { root.show(); root.view = "mcp"; root.mcpForm(mode); }
        function provider(id: string): void { Config.settings.aiProvider = id; }
        function menu(kind: string): void { root.show(); root.menuRequest(kind); }
        function view(name: string): void { root.show(); root.view = name; }
    }
}
