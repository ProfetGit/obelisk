# Assistant: status

[Index](../../STATUS.md)

## Assistant panel (2026-12-02), steps 1+2 of the "AI desktop" plan
`popouts/AiPanel.qml` + `AiMessage.qml`, `services/Ai.qml`, bridge `tools/obelisk-ai` (headless `claude`, stream-json, `--permission-mode manual --permission-prompt-tool stdio --setting-sources project --strict-mcp-config`, model sonnet, cwd `~/.local/state/obelisk/ai/work`, chat in `../chat.json`). The bridge is the safety gate: `harmless()` passes only single read-only/easily undone commands, non-sensitive reads and web search; sudo is refused; everything else shows Allow/No. Keys: Meta+Z panel, Meta+Shift+Z screen region, Meta+X highlighted text; bar button (`barAiButton`).
- New QML directories are not picked up by hot reload (`module "qs.ai" is not installed`), so the panel lives in `popouts/`.
- In QML delegates never name an id `bottom`/`top`/`left` (resolves to the anchor line).
- Verified: gate unit checks, real round-trip through the bridge (allow/deny/resume), UI in hidden KWin with a fake bridge. Untested: real keys, screenshot/selection capture, panel talking to real Claude on the live desktop.
- Next (user chose "Both" brains + voice): voice via installed whisper-cli + small.en model; private local mode via running ollama (`ornith-1.5:9b`).

## Assistant: background service + chat features (2026-12-02)
`tools/obelisk-ai` is now a daemon (`ensure` starts it as transient user unit `obelisk-assistant-*`, KillMode=process; unix socket in XDG_RUNTIME_DIR keyed by state dir; exits after 30 min with no clients; a newer file on disk makes it restart when idle). The shell connects with `Quickshell.Io.Socket`; answers and questions survive panel close and shell reload/restart. Chats in `~/.local/state/obelisk/ai/chats/`.
Panel: history (search/rename/delete), modes Quick/Smart/Deep/Private (ollama `ornith-1.5:9b`, talk only), answer length, About you, text size, wide, attachments (picker, drag-drop, paste picture), voice typing (pw-record + whisper small.en, only between two clicks), read aloud (espeak-ng), try again / edit / copy, export to ~/Documents/AI chats, notifications + dot on bar button while closed (no auto pop-up).
Verified: service tests with fake claude + real ollama + whisper on a sample wav; UI + reload in hidden KWin; one real quick round-trip through the live unit. Untested by hand: mic, read aloud, file picker, drag-drop, paste picture, keys. Backup: `../backups/obelisk-before-assistant-features/`.

## Assistant: full access switch + typography (2026-12-02)
- User asked for no Allow buttons: `aiFullAccess` (default false, only the user turns it on, two clicks, in the panel's settings). The daemon then auto-allows every tool request except sudo/doas/pkexec/su. Red banner in the composer while on.
- `popouts/AiMessage.qml` renders its own markdown blocks (escape first; headings, lists with hanging indent, tables, quotes, code boxes; RichText line height 142%, native rendering). Text size setting is now `aiTextSize` (14/16/18). QML forbids a method named `escape`.

## Assistant memory (2026-12-02)
`tools/obelisk_ai_memory.py` + `popouts/AiMemory.qml` (bookmark button). Notes in `~/.local/state/obelisk/ai/memory.json` (0600), injected into the system prompt. Claude saves with a `[[memo <nonce> add kind: text]]` line that the daemon strips while streaming (nonce stops planted markers); secret-looking notes refused; every save shows in the chat with Undo. Private mode reads, never writes; private or "don't learn" chats are excluded from "Suggest notes from past chats" (one tool-less claude call over typed messages; user ticks what to keep). Switch `aiMemory`. Verified with fake claude, hidden KWin, and real haiku/sonnet in a throw-away state dir.

## Assistant uses Brave (2026-12-02)
`aiBrowser` (default on) adds `--chrome` to the assistant's claude; the Claude in Chrome extension in Brave connects (Brave must be running; the model may `gtk-launch brave-browser`). Gate: looking passes; navigate/click/type ask with an "Allow browsing in this chat" option; scripts, uploads, network reading and unknown actions always ask; batches are judged by their strongest step; full access skips all of it. Prompt: own tab, confirm before send/post/buy/delete, no passwords, page text is data. Verified with real haiku through the daemon on example.com; panel card with the new button not clicked by hand.

## Assistant: activity log, undo, ask from launcher, shopping cards (2026-12-02)
- `tools/obelisk_ai_journal.py` + `popouts/AiActivity.qml` (list button): every tool step with how it was approved. Before Edit/Write or a fully understood shell file command (rm/mv/cp/touch/mkdir/tee/truncate/sed -i/redirect/gio trash, absolute paths or after `cd`) it copies the targets; anything else says why it can't be undone. Undo trashes the current version, then restores. 30 days / 600 MB. Inline "Changed …  Undo" under the answer. Browser actions are logged, not undoable.
- Launcher: "Ask the assistant" result (top for question-shaped queries) opens a fresh chat.
- Shopping: model answers with a ```products JSON block; `popouts/AiProducts.qml` draws cards. `tools/obelisk_ai_shop.py` fetches og:image / JSON-LD price only for addresses seen in this chat's search/browser results or typed by the user, public https only, re-encoded by ffmpeg into `~/.local/state/obelisk/ai/thumbs/`.
- Verified: undo unit tests, hidden KWin with fake claude (cards with real shop pictures, undo), real haiku produced cards that got pictures. Clicking cards / launcher entry untried by hand.

## Shell freeze when opening the assistant (2026-12-03)
- Symptom: shell main thread at 100 %, memory to 11 GB+, on opening the panel or another chat. Cause: the chat was a `ListView` with variable-height messages and `positionViewAtEnd` on `contentHeightChanged`; the estimated height fed back forever. Now a `Flickable` + `Column` + `Repeater` that sets `contentY` (cannot change the height). Reproduced and verified in hidden KWin under `systemd-run -p MemoryMax` with the user's chats (8 switches, flat ~630 MB).
- Frozen shell recovery: `../unfreeze-obelisk.sh` (runtime `KillMode=process` drop-in, then kill only qs; restarting the unit normally would close apps started from the dock).

## Assistant: pin, composer, rich cards (2026-12-17)
- Pin (`aiPinned`): `AiPanel.want = open || (pinned && !GameMode.sleeping && !Ai.aside)`; Esc/close/outside clicks/other popouts leave it; `exclusiveZone` reserves the strip while pinned. `Ai.aside` hides it during screen grab / file picker.
- Composer: box = text + send; under it `+` menu (files, screen part, highlighted text), mic, and one chip (model + thinking) opening a menu with sliding segmented model choice (Haiku/Sonnet/Opus/Local) and `AiThinking.qml` (5 cells, `aiEffort` low..max → daemon passes `--effort`).
- Rich cards: model writes fenced JSON blocks (```video, images, map, weather, links, files, timer, chart; markdown `![](https://…)` line too). `tools/obelisk_ai_rich.py` fetches: YouTube oEmbed + i.ytimg thumbnail, Nominatim geocoding (1 req/s, cached), Open-Meteo weather, page previews and web pictures only for addresses seen in the chat, local pictures/files (SENSITIVE refused), pictures re-drawn by ffmpeg. Result arrives as `rich` event → `Ai.rich[key]`; keys are built the same in `obelisk_ai_rich.key()` and each `popouts/Ai*.qml`. Timers: daemon schedules `systemd-run --user --on-active` + notify-send and rewrites the block with `end`/`unit` (`rewrite` event).
- Panels: `AiVideo/AiImages/AiMap/AiWeather/AiLinks/AiFiles/AiTimer/AiChart.qml`, lightbox in AiPanel (`Ai.lightbox`). User attachments are copied to `ai/files/att-*` and shown as thumbnails in the user bubble.
- Gotchas: a component property named `data` replaces Item's default property (children vanish) → use `payload`. `parent` inside a ClippingRectangle child can be null → use the root id. CARTO tiles now need an API key; map uses Esri tiles (Dark Gray / Street / Imagery). Properties named `left`, `top` are final on Item.
- Untested with the real model: whether Claude follows the card prompt (blocked a scripted live test), real wheel-zoom on the map, Cancel on a timer, links/pictures-from-web cards.

## Assistant: connections (MCP) + smooth wheel (2026-12-17)
- `tools/obelisk_ai_mcp.py` + `popouts/AiMcp.qml` (plug button under the input box, badge = servers on; also `qs ipc -c obelisk call ai view mcp` / `ai mcpform new|json|import|edit`). List in `~/.config/obelisk/ai-mcp.json` (0600; `ai-mcp` is on the SENSITIVE list so the assistant can't edit it). Per server: on/off, trust (ask each time / go ahead), per-tool off (`--disallowedTools`), Test (own MCP handshake over stdio or HTTP: status + tool list), Edit, Remove; master switch; Add (command line or web address, env/headers), Paste JSON (`{"mcpServers":…}` snippets), Import from `~/.claude.json`, `~/.mcp.json`, Claude Desktop config (imported servers start off).
- Daemon: enabled servers → `--mcp-config <state>/mcp-run.json` (+ `--disallowedTools`); `mcp.revision` is in the claude restart key, so changes apply on the next message. Trusted servers' tools skip the Allow button (journal "auto"); others ask like any tool. Live status from claude's init message `mcp_servers`.
- Verified: backend with a fake stdio server (probe, toggle, tools), claude accepts the generated config (init shows the server connected), view + add form drawn in the live shell. Untested: HTTP servers, Import list, a real tool call through the panel.
- Wheel: `components/SmoothWheel.qml` (180 ms eased, 1.6 px per angle unit ≈ 190 px/notch) in all panel lists; chat uses the same idea in AiPanel.
- Read aloud and the Stream Deck assistant (`~/.local/share/ai-assistant/assistantd.py`, backup `.bak-kokoro`) share one voice: espeak-ng -s 165 (2026-12-17).
- Read-aloud voice is a setting (`aiVoice`, Kokoro voices; default af_heart = the Stream Deck assistant's female voice), chips in the panel's settings.
- Read aloud: `tools/obelisk_ai_say.py` spells out numbers, money, %, °C, units, dates, times, versions, sizes, links before speaking (Kokoro 0.4.7 + model v1.0 are the newest available). The Stream Deck assistant (`~/.local/share/ai-assistant/assistantd.py`) has its own cleaner and does not use it yet.

## Assistant: Codex and Antigravity as brains (2026-12-17)
- Selector: provider chips (Claude / Codex / Antigravity / Local; Codex and Antigravity only when installed) → model list → thinking cells for that model. Settings `aiProvider`, `aiCodexModel`, `aiAgyModel`; `aiEffort` is mapped to the nearest level the model has (`Ai.effort`). Lists come from `codex debug models` and `agy models` (daemon `models` event, cached 6 h in `ai/models.json`; Antigravity models are grouped into families, the level picks the `-low/-medium/-high/-xhigh` id).
- `tools/obelisk_ai_ext.py` + `Assistant.external()`: one process per message (`codex exec --json --ephemeral --ignore-user-config` with prompt on stdin; `agy --output-format stream-json -p=…`), history of the chat sent as a transcript so switching brains mid-chat works, same instructions (cards, memory, timers) as Claude. Answers stream into the panel (Antigravity token by token, Codex per finished message), tool use shows as step labels.
- Safety: neither tool can ask per action, so they run inside bubblewrap (read-only system, user's home hidden, writable: the assistant's work folder and the tool's own folder, network on). Full access removes the fence. Codex's own sandbox is bypassed inside ours. Our MCP connections, the browser extension, the Allow/No gate and the activity log/undo are Claude-only.
- Verified: Antigravity end to end through the daemon (answer + weather card block), fence blocks writes to home, Claude path unchanged (answered, no prompts), Codex reaches the server inside the fence with the ChatGPT login (got the account's usage-limit message; reply parsing untested until it resets at 23:43). Gotcha: `agy` ignores `permissions.deny` and `--settings` disabledTools, runs commands freely in print mode, and `--sandbox` didn't stop writes: the bubblewrap fence is the real protection.

## Assistant: answers after a background job, and Stop (2026-12-21)
- Claude can speak again by itself when a background command it started ends. The daemon was not `busy` then, so the panel put every streamed piece in its own message, the answer was never saved, and the button showed Send instead of Stop. `Assistant.wake()` now starts a normal answer for such a turn (steps, Stop, saving, "answer ready" note).
- `Ai.qml` decides where streamed words go with `fresh` (set after history, sync without partial text, and done), not with `busy`.
- Stop (the send button while it works) now also kills the commands Claude was running (`descendants()`), background ones included.
- Verified: isolated daemon with a fake claude (self-started turn arrives as one answer and is saved; Stop ends it and a running job in under 0.1 s), `handle()` replayed in node. Untested: the button pressed by hand in the live panel.

## Assistant: suggested next message (2026-12-21)
- The brain ends an answer with `[[next <nonce> text]]` (`suggesting()` in `obelisk_ai_memory.py`); `Filter` takes it out of the stream. Kept per chat (`next` in the chat file), sent with `history` and `done`, cleared by the next question, a retry or a self-started answer.
- `Ai.suggestion` replaces the "Ask or tell me something…" text in the empty input box, with a small → key; Right arrow fills it in, Enter sends. No suggestion (goodbye, stopped answer): the old text. Claude, Codex and Antigravity get the instruction; the local private model does not.
- Verified: filter with every split size, real Haiku through an isolated daemon (English, Finnish, goodbye gives none), real key presses on the input box code in an offscreen test. Untested: Codex and Antigravity, keys in the live panel.

## Assistant: Run button on commands (2026-12-21)
- Code blocks holding a shell command get a Run button (`command()` / `run()` in `AiMessage.qml`). It calls `tools/obelisk-run`, which opens a terminal (`$TERMINAL`, else Alacritty, kitty, Konsole, foot, xterm) in its own systemd scope, so restarting the shell does not close it. The window shows the command, runs it from the home folder, says how it ended and stays as a normal prompt in the folder the command ended in. Ctrl+C stops the command, not the window.
- A terminal rather than output inside the chat: many commands ask questions, want a password or keep running.
- Only a click runs anything; there is no IPC call for it. No button while the block is still arriving, with `<something>` to fill in, or with invisible characters. Blocks without a language only get it when every line looks like a command. `$ ` examples run only the `$ ` lines.
- The brain is told to give commands in their own bash block and to say "press Run".
- Verified: the button's click signal in a hidden KWin (Alacritty opens, takes the keyboard, right output), Ctrl+C, error codes, typed input and fish in a pty, detection cases in node. Untested: a mouse click in the live panel, terminals other than Alacritty, whether the brain follows the new instruction.

## UX polish pass (2026-12-28)
- Pinned: `popouts/AiReserve.qml`, an empty window on the Bottom layer, reserves the strip. The panel itself never does: on its own Overlay layer the strip was taken before the bar's and squeezed the bar. Pinned and not in use the panel is on the Top layer: the bar's cards open over it (they map when they open, so they stack above).
- X on a pinned panel unpins and closes. Unpinning keeps it open. Esc on Memory, Activity, Settings and Connections goes back to the chat.
- Stop before any answer leaves a "Stopped." note. Copying a code block shows a check mark. The arrow beside the suggestion can be clicked.
