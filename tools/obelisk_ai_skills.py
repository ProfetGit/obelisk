"""Claude skills (~/.claude/skills) for every brain in the panel.

"/name extra words" puts that skill's instructions into the message itself, so it works the same with
Claude, Codex, Antigravity and the local model. The list also goes into the standing instructions, so a
brain that can read files may pick a skill on its own.
"""
import os
import re

ROOT = os.path.expanduser("~/.claude/skills")
COMMAND = re.compile(r"^/([A-Za-z0-9_-]+)(?:\s+(.*))?$", re.S)


def front(text):
    """(fields, body) of a SKILL.md: just enough of the YAML header."""
    m = re.match(r"^---\s*\n(.*?)\n---\s*\n?", text, re.S)
    if not m:
        return {}, text
    fields, key = {}, None
    for line in m.group(1).splitlines():
        k = re.match(r"^([\w-]+):\s*(.*)$", line)
        if k:
            key = k.group(1)
            fields[key] = "" if k.group(2) in (">", "|", ">-", "|-") else k.group(2).strip().strip("\"'")
        elif key and line.startswith((" ", "\t")):
            fields[key] = (fields[key] + " " + line.strip()).strip()
    return fields, text[m.end():]


def skills():
    """{name: record}, own skills before synced ones."""
    found = []
    for folder, dirs, files in os.walk(ROOT, followlinks=True):
        depth = len(os.path.relpath(folder, ROOT).split(os.sep))
        if "SKILL.md" in files:
            found.append((depth, os.path.join(folder, "SKILL.md")))
            dirs[:] = []
        elif depth >= 3:
            dirs[:] = []
    out = {}
    for _, path in sorted(found):
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                fields, _ = front(f.read(8000))
        except OSError:
            continue
        name = re.sub(r"[^A-Za-z0-9_-]+", "-", fields.get("name") or os.path.basename(os.path.dirname(path)))
        out.setdefault(name, {"name": name, "about": " ".join(fields.get("description", "").split())[:200], "path": path,
                              "manual": fields.get("disable-model-invocation") == "true"})
    return dict(sorted(out.items()))


def listing():
    return [{"name": s["name"], "about": s["about"]} for s in skills().values()]


def expand(text):
    """The message to send for "/skill words"; anything else comes back unchanged."""
    m = COMMAND.match(text)
    s = skills().get(m.group(1)) if m else None
    if not s:
        return text
    try:
        with open(s["path"], encoding="utf-8", errors="replace") as f:
            _, body = front(f.read(80000))
    except OSError:
        return text
    words = (m.group(2) or "").strip()
    folder = os.path.dirname(s["path"])
    body = body.replace("$ARGUMENTS", words).replace("${CLAUDE_SKILL_DIR}", folder)
    return ('The user ran the skill "%s". Follow its instructions. Its other files are in %s. If it names a tool you do not have, '
            "do the closest thing you can and say so in a few words.\n<skill>\n%s\n</skill>\n\n%s"
            % (s["name"], folder, body, words or "Apply the skill now."))


def prompt():
    lines = ["- %s: %s (%s)" % (s["name"], s["about"][:90], s["path"]) for s in skills().values() if not s["manual"]]
    if not lines:
        return ""
    return ("\nSkills the user has (the user runs one by typing /name). When a request clearly matches one and you can read files, "
            "read its file and follow it:\n" + "\n".join(lines))[:24000]


def folders():
    """Every real folder the skills live in, for the other brains' fenced room."""
    out = {ROOT}
    for s in skills().values():
        real = os.path.realpath(os.path.dirname(s["path"]))
        if real.startswith(os.path.expanduser("~") + os.sep) and not real.startswith(os.path.realpath(ROOT) + os.sep):
            out.add(real)
    return sorted(p for p in out if os.path.isdir(p))
