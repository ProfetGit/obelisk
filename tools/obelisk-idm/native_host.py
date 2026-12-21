#!/usr/bin/env python3
"""Native messaging host: relays one browser download message to the
obelisk-idm daemon over its Unix socket and relays the reply back."""

import json
import os
import socket
import struct
import sys
import uuid


def socket_path():
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    if runtime_dir:
        candidate = os.path.join(runtime_dir, "obelisk-idm.sock")
        if os.path.exists(candidate):
            return candidate
    return f"/tmp/obelisk-idm-{os.getuid()}.sock"


def read_message(stream):
    raw_len = stream.read(4)
    if len(raw_len) < 4:
        return None
    (length,) = struct.unpack("<I", raw_len)
    data = stream.read(length)
    return json.loads(data.decode("utf-8"))


def write_message(stream, obj):
    data = json.dumps(obj).encode("utf-8")
    stream.write(struct.pack("<I", len(data)))
    stream.write(data)
    stream.flush()


def forward(msg):
    req_id = str(uuid.uuid4())
    request = {
        "id": req_id,
        "cmd": "add",
        "args": {
            "url": msg.get("url"),
            "filename": msg.get("filename"),
            "referrer": msg.get("referrer"),
            "cookie": msg.get("cookie"),
            "user_agent": msg.get("user_agent"),
        },
    }
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.connect(socket_path())
            sock.sendall((json.dumps(request) + "\n").encode("utf-8"))
            buf = b""
            while b"\n" not in buf:
                chunk = sock.recv(4096)
                if not chunk:
                    break
                buf += chunk
            line = buf.split(b"\n", 1)[0]
            return json.loads(line.decode("utf-8"))
    except OSError:
        return {"ok": False, "error": "daemon not running"}


def main():
    stdin = sys.stdin.buffer
    stdout = sys.stdout.buffer
    while True:
        try:
            msg = read_message(stdin)
        except (json.JSONDecodeError, struct.error):
            break
        if msg is None:
            break
        response = forward(msg)
        write_message(stdout, response)


if __name__ == "__main__":
    main()
