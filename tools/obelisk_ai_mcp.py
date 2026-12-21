"""MCP servers for the assistant: a list the user manages from the panel.

Stored in ~/.config/obelisk/ai-mcp.json (0600). Only servers the user adds or
imports (a click in the panel) ever exist here; the assistant itself cannot
change the list (the file is on its sensitive-path list). Each server can be
switched off, trusted (no Allow button) or asked about every time, and single
tools can be switched off.
"""
import json
import os
import re
import shlex
import subprocess
import threading
import time
import urllib.request

HOME = os.path.expanduser("~")
PATH = os.path.join(os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config", "obelisk", "ai-mcp.json")
NAME = re.compile(r"^[A-Za-z0-9_-]{1,40}$")


def clean_name(s):
    return re.sub(r"[^A-Za-z0-9_-]+", "-", str(s or "").strip()).strip("-")[:40]


class Mcp:
    def __init__(self):
        self.lock = threading.RLock()
        self.data = {"enabled": True, "servers": {}}
        self.revision = 0
        self.live = {}   # name -> status reported by claude itself
        self.load()

    # ---- storage -------------------------------------------------------
    def load(self):
        try:
            with open(PATH) as f:
                d = json.load(f)
            if isinstance(d, dict) and isinstance(d.get("servers"), dict):
                self.data = {"enabled": d.get("enabled") is not False, "servers": {k: v for k, v in d["servers"].items() if NAME.match(k) and isinstance(v, dict)}}
        except (OSError, ValueError):
            pass

    def save(self):
        os.makedirs(os.path.dirname(PATH), exist_ok=True)
        tmp = PATH + ".tmp"
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w") as f:
            json.dump(self.data, f, indent=2)
        os.replace(tmp, PATH)
        self.revision += 1

    # ---- what the panel sees --------------------------------------------
    def listing(self):
        out = []
        for name, s in self.data["servers"].items():
            out.append({
                "name": name,
                "type": s.get("type", "stdio"),
                "command": s.get("command", ""),
                "args": s.get("args", []),
                "url": s.get("url", ""),
                "env": s.get("env", {}),
                "headers": s.get("headers", {}),
                "enabled": s.get("enabled") is True,
                "trust": s.get("trust", "ask"),
                "disabledTools": s.get("disabledTools", []),
                "tools": s.get("tools", []),
                "checked": s.get("checked", 0),
                "status": s.get("status", "unchecked"),
                "error": s.get("error", ""),
                "live": self.live.get(name, ""),
                "summary": s.get("url") if s.get("type") in ("http", "sse") else " ".join([s.get("command", "")] + [str(a) for a in s.get("args", [])]).strip(),
            })
        return {"enabled": self.data["enabled"], "servers": out}

    # ---- editing ------------------------------------------------------------
    def normalise(self, name, spec):
        """Accepts a Claude-style server object and returns our record, or None."""
        if not isinstance(spec, dict):
            return None
        kind = spec.get("type") or ("http" if spec.get("url") else "stdio")
        if kind not in ("stdio", "http", "sse"):
            return None
        rec = {"type": kind}
        if kind == "stdio":
            cmd = spec.get("command")
            args = spec.get("args") or []
            if isinstance(cmd, str) and not args and " " in cmd.strip():
                parts = shlex.split(cmd)
                cmd, args = parts[0], parts[1:]
            if not isinstance(cmd, str) or not cmd.strip():
                return None
            rec["command"] = cmd.strip()
            rec["args"] = [str(a) for a in args][:60]
            rec["env"] = {str(k): str(v) for k, v in (spec.get("env") or {}).items()} if isinstance(spec.get("env"), dict) else {}
        else:
            url = str(spec.get("url") or "")
            if not url.startswith(("https://", "http://")):
                return None
            rec["url"] = url
            rec["headers"] = {str(k): str(v) for k, v in (spec.get("headers") or {}).items()} if isinstance(spec.get("headers"), dict) else {}
        return rec

    def put(self, name, spec, keep=None):
        name = clean_name(name)
        if not NAME.match(name):
            return "That name won't do. Use letters, numbers and dashes."
        rec = self.normalise(name, spec)
        if not rec:
            return "That doesn't look like a server. Give a command to run, or a web address."
        with self.lock:
            old = self.data["servers"].get(keep or name) or {}
            rec.update(enabled=old.get("enabled", False), trust=old.get("trust", "ask"), disabledTools=old.get("disabledTools", []),
                       tools=old.get("tools", []), status="unchecked", error="")
            if keep and keep != name:
                self.data["servers"].pop(keep, None)
            self.data["servers"][name] = rec
            self.save()
        return ""

    def from_json(self, text):
        """Pasted config: {"mcpServers": {...}}, {name: {...}} or one bare server object. Returns (added, problem)."""
        try:
            d = json.loads(text)
        except ValueError:
            return 0, "That isn't valid JSON."
        if not isinstance(d, dict):
            return 0, "Expected an object."
        servers = d.get("mcpServers") or d.get("servers")
        if not isinstance(servers, dict):
            if "command" in d or "url" in d:
                servers = {"server": d}
            else:
                servers = d
        added = 0
        for name, spec in servers.items():
            if not self.put(name, spec):
                added += 1
        return added, "" if added else "No server found in that."

    def remove(self, name):
        with self.lock:
            if self.data["servers"].pop(name, None) is not None:
                self.save()

    def set_enabled(self, name, on):
        with self.lock:
            if name in self.data["servers"]:
                self.data["servers"][name]["enabled"] = bool(on)
                self.save()

    def set_all(self, on):
        with self.lock:
            self.data["enabled"] = bool(on)
            self.save()

    def set_trust(self, name, trust):
        with self.lock:
            if name in self.data["servers"] and trust in ("ask", "allow"):
                self.data["servers"][name]["trust"] = trust
                self.save()

    def set_tool(self, name, tool, on):
        with self.lock:
            s = self.data["servers"].get(name)
            if not s:
                return
            off = set(s.get("disabledTools", []))
            (off.discard if on else off.add)(tool)
            s["disabledTools"] = sorted(off)
            self.save()

    # ---- what claude is started with ------------------------------------------------
    def active(self):
        if not self.data["enabled"]:
            return {}
        return {n: s for n, s in self.data["servers"].items() if s.get("enabled") is True}

    def claude_config(self):
        servers = {}
        for n, s in self.active().items():
            if s.get("type", "stdio") == "stdio":
                servers[n] = {"type": "stdio", "command": s["command"], "args": s.get("args", []), "env": s.get("env", {})}
            else:
                servers[n] = {"type": s["type"], "url": s["url"], "headers": s.get("headers", {})}
        return {"mcpServers": servers}

    def disallowed(self):
        return ["mcp__%s__%s" % (n, t) for n, s in self.active().items() for t in s.get("disabledTools", [])]

    def trusts(self, tool):
        """True when the tool belongs to a server the user marked 'allow without asking'."""
        m = re.match(r"mcp__([A-Za-z0-9_-]+?)__(.+)$", tool)
        if not m:
            return False
        for n, s in self.active().items():
            if tool.startswith("mcp__%s__" % n):
                return s.get("trust") == "allow"
        return False

    @staticmethod
    def server_of(tool, names):
        best = ""
        for n in names:
            if tool.startswith("mcp__%s__" % n) and len(n) > len(best):
                best = n
        return best

    # ---- import from the user's other Claude tools ---------------------------------------
    def candidates(self):
        found = {}

        def take(source, servers):
            if isinstance(servers, dict):
                for n, spec in servers.items():
                    name = clean_name(n)
                    if name and name not in found and self.normalise(name, spec):
                        found[name] = {"name": name, "source": source, "spec": spec}
        for path, label in ((HOME + "/.claude.json", "Claude Code"), (HOME + "/.mcp.json", "Claude Code"),
                            (HOME + "/.config/Claude/claude_desktop_config.json", "Claude Desktop")):
            try:
                with open(path) as f:
                    d = json.load(f)
            except (OSError, ValueError):
                continue
            take(label, d.get("mcpServers"))
            for proj in (d.get("projects") or {}).values():
                if isinstance(proj, dict):
                    take(label, proj.get("mcpServers"))
        out = []
        for c in found.values():
            rec = self.normalise(c["name"], c["spec"])
            out.append({"name": c["name"], "source": c["source"], "have": c["name"] in self.data["servers"],
                        "summary": rec.get("url") if rec["type"] != "stdio" else " ".join([rec["command"]] + rec["args"])[:120]})
        self._cand = {c["name"]: c["spec"] for c in found.values()}
        return sorted(out, key=lambda c: c["name"])

    def import_named(self, names):
        added = 0
        for n in names:
            spec = getattr(self, "_cand", {}).get(n)
            if spec is not None and n not in self.data["servers"] and not self.put(n, spec):
                added += 1
        return added

    # ---- test a server: connect, list its tools ----------------------------------------
    def probe(self, name):
        with self.lock:
            s = dict(self.data["servers"].get(name) or {})
        if not s:
            return
        t0 = time.time()
        try:
            tools = self._probe_stdio(s) if s.get("type", "stdio") == "stdio" else self._probe_http(s)
            result = {"status": "ok", "error": "", "tools": tools}
        except Exception as e:  # any failure is the answer
            result = {"status": "failed", "error": str(e)[:300], "tools": s.get("tools", [])}
        result["checked"] = int(time.time())
        result["ms"] = int((time.time() - t0) * 1000)
        with self.lock:
            if name in self.data["servers"]:
                self.data["servers"][name].update(result)
                self.save()

    @staticmethod
    def _tools(resp):
        return [{"name": str(t.get("name", ""))[:80], "desc": " ".join(str(t.get("description", "")).split())[:200]}
                for t in ((resp.get("result") or {}).get("tools") or []) if isinstance(t, dict) and t.get("name")]

    def _probe_stdio(self, s):
        env = dict(os.environ)
        env.update(s.get("env", {}))
        p = subprocess.Popen([s["command"]] + s.get("args", []), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             text=True, env=env, cwd=HOME)
        err = []
        threading.Thread(target=lambda: [err.append(l) for l in p.stderr], daemon=True).start()
        lines = []
        cond = threading.Condition()

        def reader():
            for l in p.stdout:
                with cond:
                    lines.append(l)
                    cond.notify_all()
            with cond:
                lines.append(None)
                cond.notify_all()
        threading.Thread(target=reader, daemon=True).start()

        def send(o):
            p.stdin.write(json.dumps(o) + "\n")
            p.stdin.flush()

        def wait(rid, limit):
            end = time.time() + limit
            while True:
                with cond:
                    while not lines and time.time() < end:
                        cond.wait(0.3)
                    if not lines:
                        raise TimeoutError("It didn't answer in time.")
                    l = lines.pop(0)
                if l is None:
                    raise OSError("It stopped. " + (" ".join(err[-3:]).strip()[:200] or "No message."))
                try:
                    d = json.loads(l)
                except ValueError:
                    continue
                if d.get("id") == rid:
                    if d.get("error"):
                        raise OSError(str(d["error"].get("message", d["error"])))
                    return d
        try:
            send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {},
                                                                                 "clientInfo": {"name": "obelisk-assistant", "version": "1"}}})
            wait(1, 40)
            send({"jsonrpc": "2.0", "method": "notifications/initialized"})
            send({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
            return self._tools(wait(2, 20))
        finally:
            try:
                p.stdin.close()
            except OSError:
                pass
            try:
                p.terminate()
                p.wait(3)
            except (OSError, subprocess.SubprocessError):
                p.kill()

    def _probe_http(self, s):
        if s.get("type") == "sse":
            raise OSError("Old-style (SSE) servers can't be tested here. Claude will still try it.")
        headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream", **s.get("headers", {})}

        def post(body, extra=None):
            req = urllib.request.Request(s["url"], data=json.dumps(body).encode(), headers={**headers, **(extra or {})}, method="POST")
            with urllib.request.urlopen(req, timeout=20) as r:
                raw = r.read(2_000_000).decode("utf-8", "replace")
                sid = r.headers.get("Mcp-Session-Id")
                kind = r.headers.get_content_type()
            if kind == "text/event-stream":
                for l in raw.splitlines():
                    if l.startswith("data:"):
                        try:
                            return json.loads(l[5:].strip()), sid
                        except ValueError:
                            continue
                return {}, sid
            try:
                return (json.loads(raw) if raw.strip() else {}), sid
            except ValueError:
                return {}, sid
        d, sid = post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {},
                                                                                     "clientInfo": {"name": "obelisk-assistant", "version": "1"}}})
        if d.get("error"):
            raise OSError(str(d["error"].get("message", d["error"])))
        extra = {"Mcp-Session-Id": sid} if sid else {}
        try:
            post({"jsonrpc": "2.0", "method": "notifications/initialized"}, extra)
        except OSError:
            pass
        d, _ = post({"jsonrpc": "2.0", "id": 2, "method": "tools/list"}, extra)
        return self._tools(d)
