"""Other AI command-line tools as brains for the assistant panel: OpenAI Codex and Google Antigravity.

Both are started once per message, in a sandbox of our own (bubblewrap): they can read the system and write
only to the assistant's own work folder; the user's home folder is hidden. "Full access" in the panel removes
the sandbox. (Claude keeps its own Allow / No gate; these tools can't be asked per action, so they get a
fenced-in room instead.)
"""
import json
import os
import re
import shutil
import subprocess
import time

import obelisk_ai_skills as skills

HOME = os.path.expanduser("~")
LEVEL_ORDER = ["none", "low", "medium", "high", "xhigh", "max", "ultra", "persistent"]
LEVEL_NAME = {"none": "None", "low": "Low", "medium": "Medium", "high": "High", "xhigh": "Extra", "max": "Max", "ultra": "Ultra", "persistent": "Persistent"}
SUFFIX = re.compile(r"^(.*?)-(low|medium|high|xhigh|max)$")


def exe(name):
    return os.path.realpath(shutil.which(name) or os.path.join(HOME, ".local/bin", name))


def available(name):
    return os.path.exists(exe(name))


# ---- what each tool offers ------------------------------------------------------------------
def codex_models():
    out = subprocess.run([exe("codex"), "debug", "models"], capture_output=True, text=True, timeout=40, cwd=HOME).stdout
    data = json.loads(out)
    models = data.get("models", data) if isinstance(data, dict) else data
    res = []
    for m in models:
        if not isinstance(m, dict) or m.get("visibility") not in (None, "list") or not m.get("slug"):
            continue
        levels = []
        for e in m.get("supported_reasoning_levels") or []:
            lv = e.get("effort") if isinstance(e, dict) else e
            if lv in LEVEL_ORDER and lv not in levels:
                levels.append(lv)
        res.append({"id": m["slug"], "name": m.get("display_name") or m["slug"], "levels": levels or ["low", "medium", "high"],
                    "default": m.get("default_reasoning_level") or "medium", "images": "image" in str(m.get("input_modalities"))})
    return res


def agy_models():
    out = subprocess.run([exe("agy"), "models"], capture_output=True, text=True, timeout=60, cwd=HOME).stdout
    families, order = {}, []
    for line in out.splitlines():
        if "\t" not in line:
            continue
        mid, name = [x.strip() for x in line.split("\t", 1)]
        m = SUFFIX.match(mid)
        fam, level = (m.group(1), m.group(2)) if m else (mid, "")
        if fam not in families:
            families[fam] = {"id": fam, "name": re.sub(r"\s*\((Low|Medium|High|XHigh|Max)\)\s*$", "", name), "ids": {}, "levels": []}
            order.append(fam)
        families[fam]["ids"][level or "-"] = mid
        if level and level not in families[fam]["levels"]:
            families[fam]["levels"].append(level)
    res = []
    for f in order:
        d = families[f]
        d["levels"].sort(key=LEVEL_ORDER.index)
        res.append(d)
    return res


def agy_pick(family, effort):
    """Model id for a family at the effort closest to the one asked for."""
    ids = family["ids"]
    if "-" in ids and not family["levels"]:
        return ids["-"]
    if effort in ids:
        return ids[effort]
    want = LEVEL_ORDER.index(effort) if effort in LEVEL_ORDER else 2
    best = min(family["levels"], key=lambda l: abs(LEVEL_ORDER.index(l) - want))
    return ids[best]


# ---- commands --------------------------------------------------------------------------------
def sandbox(cmd, work, writable, full):
    """Wrap a command so it can only write to `work` and the tool's own folders, and can't see the user's home."""
    if full or not shutil.which("bwrap"):
        return cmd if full else None
    box = ["bwrap", "--ro-bind", "/", "/", "--dev", "/dev", "--proc", "/proc", "--tmpfs", "/tmp", "--tmpfs", HOME,
           "--share-net", "--unshare-pid", "--die-with-parent", "--chdir", work, "--bind", work, work]
    # Skills are readable in the room, so /name and their helper files work there too.
    for p in skills.folders():
        box += ["--ro-bind", p, p]
    for p in writable:
        os.makedirs(p, exist_ok=True)
        box += ["--bind", p, p]
    for p in (HOME + "/.config/antigravity", HOME + "/.local/bin"):
        if os.path.exists(p):
            box += ["--ro-bind", p, p]
    return box + cmd


def codex_cmd(model, effort, images):
    cmd = [exe("codex"), "exec", "--json", "--skip-git-repo-check", "--ephemeral", "--ignore-user-config", "--ignore-rules",
           "--dangerously-bypass-approvals-and-sandbox", "-m", model, "-c", 'model_reasoning_effort="%s"' % effort]
    for p in images:
        cmd += ["-i", p]
    return cmd + ["-"]


def agy_cmd(model, prompt):
    return [exe("agy"), "--output-format", "stream-json", "--model", model, "--print-timeout", "900s", "-p=" + prompt]


def agy_step(info):
    """A short plain label for what Antigravity is doing."""
    name = info.get("name", "")
    p = info.get("parameters") or {}
    base = os.path.basename(str(p.get("Path") or p.get("AbsolutePath") or p.get("TargetFile") or ""))
    return {
        "run_command": "Running a command",
        "write_file": "Writing " + base, "view_file": "Reading " + base, "read_file": "Reading " + base,
        "list_dir": "Looking at a folder", "find_by_name": "Looking for files", "grep_search": "Searching in files",
        "search_web": "Searching the web", "read_url_content": "Opening a web page",
    }.get(name, name.replace("_", " ").capitalize() if name else "Working")


def codex_step(item):
    t = item.get("type", "")
    if t == "command_execution":
        return "Running a command"
    if t == "web_search":
        return "Searching the web"
    if t == "file_change":
        return "Changing files"
    if t == "mcp_tool_call":
        return "Using " + str(item.get("tool", "a tool"))
    if t == "reasoning":
        return "Thinking"
    return ""


def codex_text(item):
    """Words the model says, from one finished codex item."""
    if item.get("type") in ("agent_message", "assistant_message", "message"):
        t = item.get("text")
        if isinstance(t, str):
            return t
        parts = item.get("content") or []
        return "".join(p.get("text", "") for p in parts if isinstance(p, dict))
    return ""
