import QtQuick
import qs.theme
import qs.services
import qs.components

// Connections (MCP servers): switch them on and off, test them, trust them, pick tools,
// add your own or import the ones you already use with other Claude tools.
Flickable {
    id: root
    contentHeight: page.implicitHeight + 12
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    SmoothWheel { view: root }

    property string form: ""          // "" | new | edit | json | import
    property string editName: ""
    property string openName: ""
    property string sure: ""
    property string kind: "command"   // command | web
    property var picked: ({})
    readonly property int pickedCount: Object.keys(picked).filter(k => picked[k]).length
    Timer { id: unsure; interval: 3000; onTriggered: root.sure = "" }
    Connections { target: Ai; function onMcpForm(mode) { root.openForm(mode, mode === "edit" ? Ai.mcp.servers[0] : null); } }
    onVisibleChanged: { if (!visible) { form = ""; sure = ""; } }

    function quote(a) { return /[\s"'\\]/.test(a) ? "\"" + a.replace(/(["\\])/g, "\\$1") + "\"" : a; }
    function openForm(mode, server) {
        form = mode;
        editName = server ? server.name : "";
        kind = server && server.type !== "stdio" ? "web" : "command";
        nameField.text = server ? server.name : "";
        cmdField.text = server && server.type === "stdio" ? [server.command].concat(server.args).map(quote).join(" ") : "";
        urlField.text = server && server.type !== "stdio" ? server.url : "";
        const pairs = server ? (server.type === "stdio" ? server.env : server.headers) : {};
        extraField.text = Object.keys(pairs).map(k => k + (server && server.type !== "stdio" ? ": " : "=") + pairs[k]).join("\n");
        jsonField.text = "";
        picked = ({});
        if (mode === "import") Ai.mcpCandidates();
    }
    function save() {
        const spec = {}, pairs = {};
        for (const l of extraField.text.split("\n")) {
            const m = l.match(/^\s*([^=:\s]+)\s*[=:]\s*(.*?)\s*$/);
            if (m) pairs[m[1]] = m[2];
        }
        if (kind === "command") { spec.command = cmdField.text.trim(); spec.env = pairs; }
        else { spec.url = urlField.text.trim(); spec.headers = pairs; }
        Ai.mcpAdd(nameField.text.trim(), spec, root.form === "edit" ? root.editName : "");
        form = "";
    }
    function stateOf(s) {
        if (!s.enabled) return { color: Theme.color.textFaint, text: "Off" };
        if (s.status === "testing") return { color: Theme.color.accent, text: "Testing…" };
        if (s.status === "failed" || s.live === "failed") return { color: Theme.color.danger, text: "Couldn't connect" + (s.error ? ": " + s.error : "") };
        if (s.status === "ok" || s.live === "connected") return { color: "#6fcf8a", text: "Working" + (s.tools.length ? " · " + s.tools.length + (s.tools.length === 1 ? " tool" : " tools") : "") };
        return { color: "#d8b46a", text: "Not tested yet" };
    }

    Column {
        id: page
        width: root.width
        spacing: 14

        // master switch
        Column {
            width: parent.width
            spacing: 10
            Item {
                width: parent.width
                height: 26
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Use connections"; font.weight: Font.DemiBold }
                Switch { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: Ai.mcp.enabled; onToggled: c => Ai.mcpAll(c) }
            }
            StyledText {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.font.sm
                color: Theme.color.textDim
                text: Ai.mcp.enabled ? "Connections give the assistant extra abilities (files, calendars, other apps). Each one is a program or service you add yourself. Switch them on one by one; by default it asks before using any of them. They work with Claude models (not Codex or Antigravity)."
                                     : "All connections are off. Your list is kept for when you switch them back on."
            }
        }

        Flow {
            width: parent.width
            spacing: 8
            Chip { label: "Add"; icon: "plus"; on: root.form === "new"; onClicked: root.form === "new" ? root.form = "" : root.openForm("new", null) }
            Chip { label: "Paste JSON"; icon: "paste"; on: root.form === "json"; onClicked: root.form === "json" ? root.form = "" : root.openForm("json", null) }
            Chip { label: "Import"; icon: "download"; on: root.form === "import"; onClicked: root.form === "import" ? root.form = "" : root.openForm("import", null) }
            Chip { visible: Ai.mcp.servers.some(s => s.enabled); label: "Test all"; icon: "refresh"; onClicked: Ai.mcpProbeAll() }
        }

        StyledText { visible: Ai.mcpError !== ""; width: parent.width; text: Ai.mcpError; wrapMode: Text.WordWrap; color: Theme.color.danger; font.pixelSize: Theme.font.sm }

        // ---- add / edit ----
        Rectangle {
            visible: root.form === "new" || root.form === "edit"
            width: parent.width
            height: formCol.implicitHeight + 28
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Qt.alpha(Theme.color.accent, 0.5)
            Column {
                id: formCol
                x: 14; y: 14
                width: parent.width - 28
                spacing: 12
                StyledText { text: root.form === "edit" ? "Edit connection" : "Add a connection"; font.weight: Font.DemiBold }
                AiField { id: nameField; width: parent.width; label: "NAME"; placeholder: "for example: filesystem" }
                Row {
                    spacing: 8
                    Chip { label: "A program on this computer"; on: root.kind === "command"; onClicked: root.kind = "command" }
                    Chip { label: "A web address"; on: root.kind === "web"; onClicked: root.kind = "web" }
                }
                AiField { id: cmdField; visible: root.kind === "command"; width: parent.width; label: "COMMAND"; mono: true; placeholder: "npx -y @modelcontextprotocol/server-filesystem /home/you/Documents" }
                AiField { id: urlField; visible: root.kind === "web"; width: parent.width; label: "ADDRESS"; mono: true; placeholder: "https://example.com/mcp" }
                AiField {
                    id: extraField
                    width: parent.width
                    multi: true
                    mono: true
                    label: root.kind === "command" ? "SETTINGS (OPTIONAL, ONE PER LINE)" : "HEADERS (OPTIONAL, ONE PER LINE)"
                    placeholder: root.kind === "command" ? "API_KEY=abc123" : "Authorization: Bearer abc123"
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Chip { label: "Cancel"; onClicked: root.form = "" }
                    Chip { label: root.form === "edit" ? "Save" : "Add"; icon: "check"; on: true; onClicked: root.save() }
                }
            }
        }

        // ---- paste json ----
        Rectangle {
            visible: root.form === "json"
            width: parent.width
            height: jsonCol.implicitHeight + 28
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Qt.alpha(Theme.color.accent, 0.5)
            Column {
                id: jsonCol
                x: 14; y: 14
                width: parent.width - 28
                spacing: 12
                StyledText { text: "Paste a configuration"; font.weight: Font.DemiBold }
                StyledText { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.font.sm; color: Theme.color.textDim; text: "Most MCP servers come with a snippet like {\"mcpServers\": {…}} in their instructions. Paste it here." }
                AiField { id: jsonField; width: parent.width; multi: true; mono: true; label: "JSON"; placeholder: "{\"mcpServers\": {\"name\": {\"command\": \"npx\", \"args\": [\"-y\", \"…\"]}}}" }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Chip { label: "Cancel"; onClicked: root.form = "" }
                    Chip { label: "Add"; icon: "check"; on: true; onClicked: { Ai.mcpJson(jsonField.text); root.form = ""; } }
                }
            }
        }

        // ---- import ----
        Rectangle {
            visible: root.form === "import"
            width: parent.width
            height: impCol.implicitHeight + 28
            radius: Theme.radius.lg
            color: Theme.color.surface2
            border.width: 1
            border.color: Qt.alpha(Theme.color.accent, 0.5)
            Column {
                id: impCol
                x: 14; y: 14
                width: parent.width - 28
                spacing: 10
                StyledText { text: "Import from your other Claude tools"; font.weight: Font.DemiBold }
                StyledText { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.font.sm; color: Theme.color.textDim; text: "Connections already set up in Claude Code or Claude Desktop. They come in switched off." }
                StyledText { visible: Ai.mcpCand.length === 0; text: "Looking…"; font.pixelSize: Theme.font.sm; color: Theme.color.textFaint }
                Repeater {
                    model: Ai.mcpCand
                    Rectangle {
                        id: cand
                        required property var modelData
                        readonly property bool on: root.picked[modelData.name] === true
                        width: impCol.width
                        height: 46
                        radius: Theme.radius.md
                        color: candMouse.containsMouse ? Theme.color.hover : "transparent"
                        opacity: modelData.have ? 0.5 : 1
                        Rectangle {
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18; radius: 5
                            color: cand.on ? Theme.color.accent : "transparent"
                            border.width: 1.5
                            border.color: cand.on ? Theme.color.accent : Theme.color.textFaint
                            Icon { visible: cand.on; anchors.centerIn: parent; name: "check"; size: 12; strokeWidth: 3; color: Theme.color.accentText }
                        }
                        Column {
                            x: 36
                            width: parent.width - 44
                            anchors.verticalCenter: parent.verticalCenter
                            StyledText { width: parent.width; text: cand.modelData.name + (cand.modelData.have ? "  ·  already added" : "") + "  ·  " + cand.modelData.source; elide: Text.ElideRight; font.weight: Font.Medium; textFormat: Text.PlainText }
                            StyledText { width: parent.width; text: cand.modelData.summary; elide: Text.ElideRight; font.pixelSize: Theme.font.xs; color: Theme.color.textDim; textFormat: Text.PlainText }
                        }
                        MouseArea {
                            id: candMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !cand.modelData.have
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { const p = Object.assign({}, root.picked); p[cand.modelData.name] = !cand.on; root.picked = p; }
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Chip { label: "Cancel"; onClicked: root.form = "" }
                    Chip { visible: root.pickedCount > 0; label: "Import " + root.pickedCount; icon: "check"; on: true; onClicked: { Ai.mcpImport(Object.keys(root.picked).filter(k => root.picked[k])); root.form = ""; } }
                }
            }
        }

        // ---- the list ----
        StyledText {
            visible: Ai.mcp.servers.length === 0 && root.form === ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "No connections yet. Add one, paste a snippet from its instructions, or import the ones you already use."
            color: Theme.color.textFaint
        }
        Repeater {
            model: Ai.mcp.servers
            Rectangle {
                id: card
                required property var modelData
                readonly property bool open: root.openName === modelData.name
                readonly property var stat: root.stateOf(modelData)
                width: page.width
                height: 56 + (open ? body.implicitHeight + 14 : 0)
                radius: Theme.radius.lg
                color: Theme.color.surface2
                border.width: 1
                border.color: open ? Qt.alpha(Theme.color.accent, 0.4) : Theme.color.border
                clip: true
                opacity: Ai.mcp.enabled ? 1 : 0.55
                Behavior on height { Anim { duration: Theme.anim.med } }
                Behavior on border.color { CAnim {} }

                MouseArea { x: 0; y: 0; width: parent.width - 70; height: 56; cursorShape: Qt.PointingHandCursor; onClicked: root.openName = card.open ? "" : card.modelData.name }
                Rectangle {
                    x: 16; y: 28 - 5
                    width: 10; height: 10; radius: 5
                    color: card.stat.color
                    Behavior on color { CAnim {} }
                    SequentialAnimation on opacity { running: card.modelData.status === "testing" && root.visible; loops: Animation.Infinite; NumberAnimation { to: 0.3; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                }
                Column {
                    x: 38
                    anchors.verticalCenter: undefined
                    y: 9
                    width: parent.width - 38 - 76
                    StyledText { width: parent.width; text: card.modelData.name; textFormat: Text.PlainText; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    StyledText { width: parent.width; text: card.stat.text; textFormat: Text.PlainText; font.pixelSize: Theme.font.xs; color: Theme.color.textDim; elide: Text.ElideRight }
                }
                Switch {
                    x: parent.width - width - 14
                    y: 16
                    checked: card.modelData.enabled
                    onToggled: c => Ai.mcpToggle(card.modelData.name, c)
                }
                Column {
                    id: body
                    x: 14; y: 62
                    width: parent.width - 28
                    spacing: 12
                    StyledText { width: parent.width; text: card.modelData.summary; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; font.family: Theme.font.mono; font.pixelSize: Theme.font.xs; color: Theme.color.textFaint; maximumLineCount: 3; elide: Text.ElideRight }
                    Column {
                        width: parent.width
                        spacing: 6
                        StyledText { text: "WHEN IT WANTS TO USE A TOOL"; font.pixelSize: Theme.font.xs; font.weight: Font.DemiBold; color: Theme.color.textFaint }
                        Row {
                            spacing: 8
                            Chip { label: "Ask me each time"; on: card.modelData.trust !== "allow"; onClicked: Ai.mcpTrust(card.modelData.name, "ask") }
                            Chip { label: "Go ahead without asking"; on: card.modelData.trust === "allow"; onClicked: Ai.mcpTrust(card.modelData.name, "allow") }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 4
                        StyledText { text: card.modelData.tools.length ? "TOOLS" : ""; visible: card.modelData.tools.length > 0; font.pixelSize: Theme.font.xs; font.weight: Font.DemiBold; color: Theme.color.textFaint }
                        StyledText { visible: card.modelData.tools.length === 0; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Theme.font.sm; color: Theme.color.textDim; text: "Press Test to connect and see what it can do." }
                        Repeater {
                            model: card.modelData.tools
                            Item {
                                id: tool
                                required property var modelData
                                readonly property bool on: card.modelData.disabledTools.indexOf(modelData.name) < 0
                                width: body.width
                                height: Math.max(34, trow.implicitHeight + 10)
                                Column {
                                    id: trow
                                    y: 5
                                    width: parent.width - 54
                                    StyledText { width: parent.width; text: tool.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: Theme.font.sm; font.weight: Font.Medium; color: tool.on ? Theme.color.text : Theme.color.textFaint }
                                    StyledText { visible: tool.modelData.desc !== ""; width: parent.width; text: tool.modelData.desc; textFormat: Text.PlainText; maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideRight; font.pixelSize: Theme.font.xs; color: Theme.color.textDim }
                                }
                                Switch { x: parent.width - width; y: 5; scale: 0.8; transformOrigin: Item.TopRight; checked: tool.on; onToggled: c => Ai.mcpTool(card.modelData.name, tool.modelData.name, c) }
                            }
                        }
                    }
                    Row {
                        spacing: 8
                        Chip { label: card.modelData.status === "testing" ? "Testing…" : "Test"; icon: "refresh"; onClicked: Ai.mcpProbe(card.modelData.name) }
                        Chip { label: "Edit"; icon: "edit"; onClicked: root.openForm("edit", card.modelData) }
                        Chip {
                            label: root.sure === card.modelData.name ? "Click again to remove" : "Remove"
                            icon: "trash"
                            on: root.sure === card.modelData.name
                            onClicked: { if (root.sure === card.modelData.name) { Ai.mcpRemove(card.modelData.name); root.sure = ""; } else { root.sure = card.modelData.name; unsure.restart(); } }
                        }
                    }
                }
            }
        }
    }
}
