#!/usr/bin/env python3
import json
import os
import socket
import sys
import uuid


def socket_path():
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    if runtime_dir:
        return os.path.join(runtime_dir, "obelisk-idm.sock")
    return f"/tmp/obelisk-idm-{os.getuid()}.sock"


def connect():
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        s.connect(socket_path())
    except OSError as e:
        sys.stderr.write(f"obelisk-idm: cannot connect to daemon: {e}\n")
        sys.exit(1)
    return s


def request(cmd, args):
    s = connect()
    req_id = str(uuid.uuid4())
    s.sendall((json.dumps({"id": req_id, "cmd": cmd, "args": args}) + "\n").encode("utf-8"))
    buf = b""
    while b"\n" not in buf:
        data = s.recv(65536)
        if not data:
            sys.stderr.write("obelisk-idm: connection closed\n")
            sys.exit(1)
        buf += data
    line, _ = buf.split(b"\n", 1)
    s.close()
    reply = json.loads(line.decode("utf-8"))
    if not reply.get("ok"):
        sys.stderr.write(f"obelisk-idm: {reply.get('error')}\n")
        sys.exit(1)
    return reply.get("result")


def cmd_watch():
    s = connect()
    s.sendall((json.dumps({"id": str(uuid.uuid4()), "cmd": "watch", "args": {}}) + "\n").encode("utf-8"))
    buf = b""
    try:
        while True:
            data = s.recv(65536)
            if not data:
                break
            buf += data
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                if line.strip():
                    sys.stdout.write(line.decode("utf-8") + "\n")
                    sys.stdout.flush()
    except KeyboardInterrupt:
        pass
    finally:
        s.close()


def main():
    if len(sys.argv) < 2:
        sys.stderr.write("usage: ctl.py <add|pause|resume|cancel|retry|remove|boost|list|watch> [args]\n")
        sys.exit(1)
    cmd = sys.argv[1]
    rest = sys.argv[2:]

    if cmd == "add":
        if not rest:
            sys.stderr.write("usage: ctl.py add <url> [--filename X] [--referrer Y] [--cookie Z] [--user-agent U]\n")
            sys.exit(1)
        url = rest[0]
        args = {"url": url}
        opts = rest[1:]
        i = 0
        flag_map = {
            "--filename": "filename",
            "--referrer": "referrer",
            "--cookie": "cookie",
            "--user-agent": "user_agent",
        }
        while i < len(opts):
            flag = opts[i]
            if flag in flag_map and i + 1 < len(opts):
                args[flag_map[flag]] = opts[i + 1]
                i += 2
            else:
                sys.stderr.write(f"obelisk-idm: unknown argument {flag}\n")
                sys.exit(1)
        result = request("add", args)
        print(json.dumps(result))
    elif cmd in ("pause", "resume", "cancel", "retry", "remove", "boost"):
        if not rest:
            sys.stderr.write(f"usage: ctl.py {cmd} <id>\n")
            sys.exit(1)
        result = request(cmd, {"id": rest[0]})
        print(json.dumps(result))
    elif cmd == "list":
        result = request("list", {})
        print(json.dumps(result, indent=2))
    elif cmd == "watch":
        cmd_watch()
    else:
        sys.stderr.write(f"obelisk-idm: unknown command {cmd}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
