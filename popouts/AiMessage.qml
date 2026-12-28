import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services
import qs.components

// One message, with its actions underneath on hover. Answers are set as proper
// blocks (headings, paragraphs, lists, tables, code) with room to breathe. All
// text is escaped first, so pictures and raw HTML in answers are never loaded.
Item {
    id: root
    required property string role
    required property string body
    required property int time
    required property int index
    required property string ref
    required property string files
    readonly property bool memo: role === "memo"
    readonly property bool change: role === "change"
    readonly property bool line: memo || change
    readonly property bool mine: role === "user"
    readonly property bool boxed: mine || role === "error"
    // The last real message: memory lines under it don't take its buttons away.
    readonly property bool isLast: {
        for (let i = Ai.messages.count - 1; i > index; i--) { const r = Ai.messages.get(i).role; if (r !== "memo" && r !== "change") return false; }
        return true;
    }
    readonly property int size: Config.settings.aiTextSize
    readonly property color soft: "#d4d4da"
    readonly property var filesList: { try { return files ? JSON.parse(files) : []; } catch (e) { return []; } }
    readonly property string shown: mine && filesList.length ? body.replace(/^\[[^\]]*\]\n?/, "") : body
    readonly property var blocks: line ? [] : boxed ? (shown.trim() ? [{ kind: "plain", text: shown, gap: 0 }] : []) : parse(body)
    readonly property var richKinds: ["video", "images", "map", "weather", "links", "files", "timer", "chart", "model", "audio"]
    signal edit(string text)

    width: 400
    height: line ? saved.height : bubble.height + (role === "error" ? 0 : 28)

    // ---- markdown, the small safe subset an answer uses -------------------
    function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;"); }
    function inline(t) {
        const kept = [];
        const keep = html => "\u0001" + (kept.push(html) - 1) + "\u0001";
        let s = esc(t.replace(/\u0001/g, ""));
        s = s.replace(/`([^`]+)`/g, (m, c) => keep("<span style=\"font-family:'" + Theme.font.mono + "'; font-size:" + (size - 1) + "px; background-color:#2a2a32; color:#ececf0;\">&#8202;" + c + "&#8202;</span>"));
        const link = (url, label) => keep("<a href=\"" + url + "\" style=\"color:" + Theme.color.accent + "; text-decoration:underline;\">" + label + "</a>");
        s = s.replace(/!?\[([^\]]*)\]\((https?:\/\/[^\s)]+)\)/g, (m, label, url) => link(url, label || url));
        s = s.replace(/\bhttps?:\/\/[^\s<]*[^\s<.,;:!?)\]]/g, url => link(url, url));
        s = s.replace(/\*\*([^*]+(?:\*[^*]+)*?)\*\*/g, "<span style=\"font-weight:600; color:" + Theme.color.text + ";\">$1</span>");
        s = s.replace(/(^|[\s(])\*([^*\s][^*]*)\*(?=$|[\s).,;:!?])/g, "$1<i>$2</i>");
        s = s.replace(/(^|[\s(])_([^_\s][^_]*)_(?=$|[\s).,;:!?])/g, "$1<i>$2</i>");
        return s.replace(/\u0001(\d+)\u0001/g, (m, i) => kept[Number(i)]);
    }
    function cells(line) { return line.trim().replace(/^\||\|$/g, "").split("|").map(c => c.trim()); }
    function parse(src) {
        const out = [];
        const lines = src.replace(/\r/g, "").split("\n");
        let para = [], blank = false;
        const push = b => {
            const prev = out[out.length - 1];
            b.gap = !prev ? 0 : b.kind === "heading" ? 20 : prev.kind === "heading" ? 8 : b.kind === "item" && prev.kind === "item" ? 8 : 13;
            out.push(b);
        };
        const flush = () => { if (para.length) { push({ kind: "para", text: para.join("\n") }); para = []; } };
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i], t = line.trim();
            let m;
            if (t.startsWith("```")) {
                flush();
                const lang = t.slice(3).trim(), code = [];
                while (++i < lines.length && !lines[i].trim().startsWith("```")) code.push(lines[i]);
                if (richKinds.indexOf(lang) >= 0) {
                    let data = null;
                    try { data = JSON.parse(code.join("\n")); } catch (e) {}
                    // Half-arrived while streaming: a quiet placeholder instead of raw JSON.
                    if (data) push({ kind: "rich", what: lang, src: JSON.stringify(data), text: "" });
                    else push({ kind: "para", text: "*Getting the " + (lang === "files" ? "file" : lang) + " ready…*" });
                } else if (lang === "products") {
                    let items = null;
                    try { items = JSON.parse(code.join("\n")).filter(p => p && p.name && String(p.url).startsWith("https://")); } catch (e) {}
                    // Half-arrived while streaming: say so instead of showing the raw list.
                    if (items && items.length) push({ kind: "products", items: items.slice(0, 6), text: "" });
                    else push({ kind: "para", text: "*Getting the products ready…*" });
                } else push({ kind: "code", lang: lang, text: code.join("\n"), closed: i < lines.length });
            } else if ((m = t.match(/^!\[([^\]]*)\]\((https:\/\/[^\s)]+)\)$/))) { flush(); push({ kind: "rich", what: "images", src: JSON.stringify([{ url: m[2], caption: m[1] }]), text: "" }); }
            else if (!t) { flush(); blank = true; continue; }
            else if ((m = t.match(/^(#{1,6})\s+(.*?)\s*#*$/))) { flush(); push({ kind: "heading", level: m[1].length, text: m[2].replace(/\*\*/g, "") }); }
            else if ((m = t.match(/^\*\*([^*]{1,70})\*\*:?$/))) { flush(); push({ kind: "heading", level: 3, text: m[1].replace(/:$/, "") }); }
            else if (/^([-*_])(\s*\1){2,}$/.test(t)) { flush(); push({ kind: "rule", text: "" }); }
            else if (t.startsWith("|") && i + 1 < lines.length && /^\|?[\s:|-]*-[\s:|-]*$/.test(lines[i + 1].trim())) {
                flush();
                const rows = [cells(t)];
                for (i += 2; i < lines.length && lines[i].trim().startsWith("|"); i++) rows.push(cells(lines[i]));
                i--;
                push({ kind: "table", rows: rows, text: "" });
            } else if ((m = line.match(/^(\s*)([-*+•]|\d{1,3}[.)])\s+(.*)$/))) {
                flush();
                const numbered = /\d/.test(m[2]);
                push({ kind: "item", level: Math.min(2, Math.floor(m[1].length / 2)), mark: numbered ? m[2].replace(")", ".") : "", text: m[3] });
            } else if (t.startsWith(">")) {
                flush();
                const q = [t.replace(/^>\s?/, "")];
                while (i + 1 < lines.length && lines[i + 1].trim().startsWith(">")) q.push(lines[++i].trim().replace(/^>\s?/, ""));
                push({ kind: "quote", text: q.join("\n") });
            } else if (/^\s{2,}/.test(line) && !para.length && !blank && out.length && out[out.length - 1].kind === "item") out[out.length - 1].text += " " + t;
            else para.push(t);
            blank = false;
        }
        flush();
        return out;
    }
    // What the Run button would run, or "" for a block that is not a finished shell command.
    readonly property var programs: /^(sudo|cd|ls|cat|echo|cp|mv|mkdir|chmod|ln|touch|grep|find|tar|unzip|curl|wget|git|gh|ssh|scp|rsync|docker|make|cmake|cargo|go|python3?|pip3?|pipx|uv|uvx|node|npm|npx|pnpm|bun|bunx|java|ollama|ffmpeg|pacman|yay|paru|flatpak|systemctl|journalctl|qs|qdbus6|gtk-launch|xdg-open|nvidia-smi|btop|htop|claude|codex)$/
    function command(b) {
        if (!b.closed) return "";
        const lang = b.lang.split(/\s/)[0].toLowerCase();
        const tagged = /^((ba|z|fi)?sh|shell|console|terminal|shell-?session)$/.test(lang);
        if (!tagged && lang !== "" && lang !== "code") return "";
        let lines = b.text.split("\n");
        // "$ command" examples: only the commands, not the output shown under them.
        if (lines.some(l => /^\s*\$ /.test(l))) {
            const kept = [];
            let more = false;
            for (const l of lines) { const m = l.match(/^\s*\$ (.*)$/); if (m || more) { kept.push(m ? m[1] : l); more = /\\$/.test(l); } }
            lines = kept;
        }
        const text = lines.join("\n").trim();
        // Something to fill in first, or characters that don't show.
        if (!text || /<[a-z][\w .-]*>/i.test(text) || /[\u0000-\u0008\u000b-\u001f\u007f\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/.test(text)) return "";
        if (tagged) return text;
        // No language given: every line has to look like a command.
        return text.replace(/\\\n/g, " ").split("\n").every(l => {
            const w = l.trim().split(/\s+/).filter(x => !/^[A-Z_][A-Z0-9_]*=/.test(x));
            return !l.trim() || l.trim().startsWith("#") || programs.test(w[0] ?? "") || (/^(~|\.{1,2})?\/\S+$/.test(w[0] ?? "") && (w.length > 1 || /\/bin\/|\.sh$/.test(w[0])));
        }) ? text : "";
    }
    function run(b) {
        const lang = b.lang.split(/\s/)[0].toLowerCase();
        Quickshell.execDetached([Quickshell.shellDir + "/tools/obelisk-run", /^(zsh|fish)$/.test(lang) ? lang : "bash", command(b)]);
    }
    function rich(b) {
        const lh = b.kind === "heading" ? 120 : b.kind === "plain" ? 135 : 142;
        const plain = b.kind === "plain";
        return "<p style=\"line-height:" + lh + "%; margin:0;" + (plain ? " white-space:pre-wrap;" : "") + "\">" + (plain ? esc(b.text) : inline(b.text)).replace(/\n/g, "<br>") + "</p>";
    }

    HoverHandler { id: hover }

    // "Saved to memory", with a way back.
    Rectangle {
        id: saved
        visible: root.line
        readonly property var steps: root.change ? Ai.activity.filter(a => root.ref.split(",").indexOf(a.id) >= 0) : []
        readonly property bool still: root.change ? steps.some(a => a.canUndo) : root.ref !== "" && Ai.memory.some(n => n.id === root.ref)
        width: parent.width
        height: root.line ? Math.max(34, note.implicitHeight + 16) : 0
        radius: Theme.radius.md
        color: Theme.color.surface2
        border.width: 1
        border.color: Theme.color.border
        Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; name: root.change ? "undo" : "bookmark"; size: 14; color: Theme.color.accent }
        StyledText {
            id: note
            x: 34
            width: parent.width - 44 - (undo.visible ? undo.width + 8 : 0)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Theme.font.sm
            color: Theme.color.textDim
            text: root.change ? root.body + (saved.steps.some(a => a.undone) ? "  ·  undone" : "")
                : root.ref === "" ? root.body : saved.still ? "Saved to memory: " + root.body : "Removed from memory: " + root.body
        }
        Chip { id: undo; visible: saved.still; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; height: 26; label: "Undo"; onClicked: root.change ? Ai.undo(root.ref.split(",")) : Ai.noteRemove(root.ref) }
    }

    Rectangle {
        id: bubble
        visible: !root.line
        anchors.right: root.mine ? parent.right : undefined
        width: root.mine ? Math.min(root.width - 40, Math.max(root.filesList.length ? 240 : 60, Math.ceil(metrics.implicitWidth) + 34)) : root.width
        height: column.height + (root.boxed ? 22 : 4)
        radius: Theme.radius.lg + 2
        color: root.mine ? Theme.color.accentSoft : root.role === "error" ? Qt.alpha(Theme.color.danger, 0.14) : "transparent"
        Text { id: metrics; visible: false; textFormat: Text.PlainText; text: root.mine ? root.shown : ""; font.family: Theme.font.family; font.pixelSize: root.size; renderType: Text.NativeRendering }

        Column {
            id: column
            x: root.boxed ? 16 : 2
            y: root.boxed ? 11 : 2
            width: parent.width - x * 2

            AiPeeks {
                visible: !root.mine && root.filesList.length > 0
                width: parent.width
                bottomPadding: 8
                files: root.mine ? [] : root.filesList
            }
            Flow {
                visible: root.mine && root.filesList.length > 0
                width: parent.width
                spacing: 6
                bottomPadding: visible && root.shown.trim() ? 8 : 0
                Repeater {
                    model: root.mine ? root.filesList : []
                    ClippingRectangle {
                        required property string modelData
                        width: root.filesList.length === 1 ? Math.min(column.width, 300) : (column.width - 6) / 2
                        height: root.filesList.length === 1 ? 190 : 100
                        radius: Theme.radius.md
                        color: Theme.color.base
                        Image { anchors.fill: parent; source: "file://" + modelData.split("/").map(encodeURIComponent).join("/"); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 640 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ai.lightbox = { file: modelData, caption: "", url: "" } }
                    }
                }
            }
            Repeater {
                // A count, so blocks already on screen stay put while an answer streams in.
                model: root.blocks.length
                Item {
                    id: block
                    required property int index
                    readonly property var b: root.blocks[index] ?? ({ kind: "para", text: "", gap: 0 })
                    readonly property bool texty: b.kind !== "code" && b.kind !== "table" && b.kind !== "rule" && b.kind !== "products" && b.kind !== "rich"
                    readonly property int indent: b.kind === "item" ? 24 + b.level * 20 : b.kind === "quote" ? 14 : 0
                    width: column.width
                    height: b.gap + (texty ? words.contentHeight : b.kind === "rule" ? 1 : b.kind === "rich" ? richLoader.height : extra.height)

                    // list marker
                    Rectangle {
                        visible: block.b.kind === "item" && !block.b.mark
                        x: block.indent - 16
                        y: block.b.gap + Math.round(root.size * 0.68) - 1
                        width: 5
                        height: 5
                        radius: block.b.level ? 0 : 2.5
                        color: Theme.color.accent
                    }
                    Text {
                        visible: block.b.kind === "item" && !!block.b.mark
                        x: block.indent - width - 8
                        y: block.b.gap + words.baselineOffset - baselineOffset
                        text: block.b.mark ?? ""
                        color: Theme.color.accent
                        font.family: Theme.font.family
                        font.pixelSize: root.size
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                        renderType: Text.NativeRendering
                    }
                    Rectangle {
                        visible: block.b.kind === "quote"
                        y: block.b.gap
                        width: 3
                        height: words.contentHeight
                        radius: 1.5
                        color: Theme.color.accent
                    }
                    TextEdit {
                        id: words
                        visible: block.texty
                        x: block.indent
                        y: block.b.gap
                        width: parent.width - x
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.RichText
                        text: block.texty ? root.rich(block.b) : ""
                        color: block.b.kind === "heading" || root.boxed ? Theme.color.text : root.soft
                        selectionColor: Qt.alpha(Theme.color.accent, 0.45)
                        selectedTextColor: Theme.color.text
                        renderType: TextEdit.NativeRendering
                        font.family: Theme.font.family
                        font.pixelSize: block.b.kind === "heading" ? root.size + (block.b.level === 1 ? 5 : block.b.level === 2 ? 3 : 1) : root.size
                        font.weight: block.b.kind === "heading" ? Font.DemiBold : Font.Normal
                        onLinkActivated: link => { if (/^https?:/.test(link)) Qt.openUrlExternally(link); }
                        HoverHandler { cursorShape: words.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                    }
                    Rectangle {
                        visible: block.b.kind === "rule"
                        y: block.b.gap
                        width: parent.width
                        height: 1
                        color: Theme.color.border
                    }
                    Loader {
                        id: richLoader
                        y: block.b.gap
                        width: parent.width
                        readonly property string src: block.b.kind === "rich" ? block.b.src : ""
                        active: block.b.kind === "rich"
                        source: active ? "Ai" + ({ video: "Video", images: "Images", map: "Map", weather: "Weather", links: "Links", files: "Files", timer: "Timer", chart: "Chart", model: "Model", audio: "Audio" })[block.b.what] + ".qml" : ""
                        function feed() { if (item && src) { item.payload = JSON.parse(src); } }
                        onLoaded: { item.width = Qt.binding(() => richLoader.width); feed(); }
                        onSrcChanged: feed()
                    }
                    Loader {
                        id: extra
                        y: block.b.gap
                        width: parent.width
                        active: block.b.kind === "code" || block.b.kind === "table" || block.b.kind === "products"
                        sourceComponent: block.b.kind === "table" ? tableBlock : block.b.kind === "products" ? shopBlock : codeBlock
                    }

                    Component {
                        id: shopBlock
                        AiProducts {
                            width: extra.width
                            items: block.b.items ?? []
                            onAsk: name => root.edit("Tell me more about the " + name + ". Is it a good buy?")
                        }
                    }

                    Component {
                        id: codeBlock
                        Rectangle {
                            width: extra.width
                            height: code.contentHeight + 46
                            radius: Theme.radius.md
                            color: Theme.color.base
                            border.width: 1
                            border.color: Theme.color.border
                            Text { x: 14; y: 8; text: block.b.lang || "code"; color: Theme.color.textFaint; font.family: Theme.font.family; font.pixelSize: Theme.font.xs; renderType: Text.NativeRendering }
                            Chip {
                                visible: root.command(block.b) !== ""
                                anchors.right: copyCode.left
                                anchors.rightMargin: 4
                                y: 5
                                height: 22
                                icon: "play"
                                label: "Run"
                                Tooltip { text: "Run in a terminal window"; show: parent.hovered; pressed: parent.pressed }
                                onClicked: root.run(block.b)
                            }
                            IconButton {
                                id: copyCode
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 4
                                size: 24
                                icon: codeCopied.running ? "check" : "copy"
                                iconSize: 12
                                color: Theme.color.textDim
                                tooltip: "Copy"
                                onClicked: { Quickshell.execDetached(["wl-copy", "--", block.b.text]); codeCopied.restart(); }
                                Timer { id: codeCopied; interval: 1500 }
                            }
                            TextEdit {
                                id: code
                                x: 14
                                y: 32
                                width: parent.width - 28
                                readOnly: true
                                selectByMouse: true
                                wrapMode: TextEdit.WrapAnywhere
                                textFormat: TextEdit.PlainText
                                text: block.b.text ?? ""
                                color: "#e2e2e8"
                                selectionColor: Qt.alpha(Theme.color.accent, 0.45)
                                renderType: TextEdit.NativeRendering
                                font.family: Theme.font.mono
                                font.pixelSize: root.size - 2
                            }
                        }
                    }
                    Component {
                        id: tableBlock
                        Rectangle {
                            id: table
                            readonly property var rows: block.b.rows ?? []
                            readonly property int columns: rows.length ? rows[0].length : 0
                            // Wider columns for wordier ones, none squeezed away.
                            readonly property var shares: {
                                const w = [];
                                for (let c = 0; c < columns; c++) w.push(Math.max(5, Math.min(28, Math.max(...rows.map(r => (r[c] ?? "").length)))));
                                const sum = w.reduce((a, b) => a + b, 0);
                                return w.map(x => x / sum);
                            }
                            width: extra.width
                            height: grid.height + 2
                            radius: Theme.radius.md
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.color.border
                            Column {
                                id: grid
                                x: 1
                                y: 1
                                width: parent.width - 2
                                Repeater {
                                    model: table.rows.length
                                    Rectangle {
                                        id: line
                                        required property int index
                                        width: grid.width
                                        height: row.height + 14
                                        color: index === 0 ? Theme.color.surface2 : "transparent"
                                        Rectangle { visible: line.index > 0; width: parent.width; height: 1; color: Theme.color.border }
                                        Row {
                                            id: row
                                            y: 7
                                            Repeater {
                                                model: table.columns
                                                Text {
                                                    required property int index
                                                    width: grid.width * (table.shares[index] ?? 0)
                                                    leftPadding: 10
                                                    rightPadding: 8
                                                    wrapMode: Text.Wrap
                                                    textFormat: Text.RichText
                                                    text: root.inline(table.rows[line.index]?.[index] ?? "")
                                                    color: line.index === 0 ? Theme.color.text : root.soft
                                                    font.family: Theme.font.family
                                                    font.pixelSize: root.size - 1
                                                    font.weight: line.index === 0 ? Font.DemiBold : Font.Normal
                                                    renderType: Text.NativeRendering
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Row {
        id: actions
        visible: root.role !== "error" && !root.line
        anchors.top: bubble.bottom
        anchors.topMargin: 3
        anchors.right: root.mine ? parent.right : undefined
        spacing: 2
        opacity: hover.hovered || (root.isLast && !root.mine && !Ai.busy) ? 1 : 0
        Behavior on opacity { HoverAnim { entering: hover.hovered } }
        property bool copied: false
        Timer { id: copiedFor; interval: 1500; onTriggered: actions.copied = false }
        IconButton {
            size: 24; iconSize: 13; color: Theme.color.textDim
            icon: actions.copied ? "check" : "copy"
            tooltip: "Copy"
            onClicked: { Quickshell.execDetached(["wl-copy", "--", root.body]); actions.copied = true; copiedFor.restart(); }
        }
        IconButton {
            visible: root.mine
            size: 24; iconSize: 13; color: Theme.color.textDim
            icon: "edit"
            tooltip: "Change and send again"
            onClicked: root.edit(root.body.replace(/^\[[^\]]*\]\n?/, ""))
        }
        IconButton {
            visible: !root.mine
            size: 24; iconSize: 13; color: Theme.color.textDim
            icon: Ai.speaking ? "stopSquare" : "volHigh"
            tooltip: Ai.speaking ? "Stop reading" : "Read aloud"
            onClicked: Ai.speaking ? Ai.hush() : Ai.speak(root.body)
        }
        IconButton {
            visible: !root.mine && root.isLast && !Ai.busy
            size: 24; iconSize: 13; color: Theme.color.textDim
            icon: "refresh"
            tooltip: "Try again"
            onClicked: Ai.retryLast()
        }
        StyledText {
            visible: root.time > 0 && hover.hovered
            height: 24
            leftPadding: 4
            rightPadding: 4
            verticalAlignment: Text.AlignVCenter
            text: Qt.formatTime(new Date(root.time * 1000), Config.settings.clock24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: Theme.font.xs
            color: Theme.color.textFaint
        }
    }
}
