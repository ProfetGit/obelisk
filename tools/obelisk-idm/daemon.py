#!/usr/bin/env python3
import http.client
import json
import os
import signal
import socket
import socketserver
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from dataclasses import dataclass, field, asdict
from datetime import datetime, timezone

STATE_DIR = os.path.expanduser("~/.local/state/obelisk-idm")
STATE_FILE = os.path.join(STATE_DIR, "state.json")
DOWNLOADS_DIR = os.path.expanduser("~/Downloads")
CHUNK_SIZE = 64 * 1024
MAX_CONNECTIONS = 8
BOOST_CONNECTIONS = 16
BOOST_MIN_SLICE = 2 * 1024 * 1024
SEGMENT_RETRY_DELAYS = (1, 3, 6)
USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"
PROGRESS_INTERVAL = 0.25
SAVE_DEBOUNCE = 0.5


def now_iso():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")


def socket_path():
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    if runtime_dir:
        return os.path.join(runtime_dir, "obelisk-idm.sock")
    return f"/tmp/obelisk-idm-{os.getuid()}.sock"


@dataclass
class Segment:
    start: int
    end: int
    received: int = 0
    # end < 0 means "unknown length, read until EOF" (no Content-Length).
    # The received>=size formula degenerates to "0 >= 0" for those before a
    # single byte has even been read, which made a paused/crashed download
    # of unknown size silently report itself finished without the rest ever
    # being fetched. Only a real EOF from the server marks it done.
    eof: bool = False

    def remaining_start(self):
        return self.start + self.received

    def done(self):
        if self.end < 0:
            return self.eof
        return self.received >= (self.end - self.start + 1)


@dataclass
class Download:
    id: str
    url: str
    filename: str
    path: str
    state: str = "queued"
    total_bytes: int = None
    received_bytes: int = 0
    speed_bps: float = 0.0
    connections: int = 0
    boosted: bool = False
    ranged: bool = False
    error: str = None
    created_at: str = field(default_factory=now_iso)
    updated_at: str = field(default_factory=now_iso)
    completed_at: str = None
    referrer: str = None
    cookie: str = None
    user_agent: str = None
    segments: list = field(default_factory=list)

    def to_public(self):
        d = asdict(self)
        d.pop("segments", None)
        d.pop("referrer", None)
        d.pop("cookie", None)
        d.pop("user_agent", None)
        return d

    def to_state(self):
        d = asdict(self)
        d["segments"] = [asdict(s) if not isinstance(s, dict) else s for s in self.segments]
        return d


class Manager:
    def __init__(self):
        self.lock = threading.RLock()
        self.downloads = {}
        self.jobs = {}
        self.watchers = []
        self.save_timer = None
        self.save_pending = False
        self.last_progress_emit = {}
        os.makedirs(STATE_DIR, exist_ok=True)
        os.makedirs(DOWNLOADS_DIR, exist_ok=True)
        self._load()

    def _load(self):
        if not os.path.exists(STATE_FILE):
            return
        try:
            with open(STATE_FILE, "r", encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, ValueError) as e:
            sys.stderr.write(f"obelisk-idm: failed to load state: {e}\n")
            return
        for did, d in data.get("downloads", {}).items():
            segs = [Segment(**s) for s in d.pop("segments", [])]
            dl = Download(**{**d, "segments": segs})
            self.downloads[did] = dl

    def resume_pending(self):
        with self.lock:
            to_resume = [d for d in self.downloads.values() if d.state in ("downloading", "queued")]
        for dl in to_resume:
            self._start_job(dl, fresh=False)

    def save_now(self):
        with self.lock:
            data = {"downloads": {did: dl.to_state() for did, dl in self.downloads.items()}}
            # A shared per-process tmp name let two threads calling this at
            # once (easily happens with many segment threads) race: one's
            # os.replace() would consume the tmp file out from under the
            # other, which then failed with ENOENT. Unique per call instead.
            tmp = STATE_FILE + f".tmp.{os.getpid()}.{threading.get_ident()}.{time.monotonic_ns()}"
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(data, f)
            os.replace(tmp, STATE_FILE)

    def save_debounced(self):
        with self.lock:
            if self.save_pending:
                return
            self.save_pending = True
            self.save_timer = threading.Timer(SAVE_DEBOUNCE, self._flush_save)
            self.save_timer.daemon = True
            self.save_timer.start()

    def _flush_save(self):
        with self.lock:
            self.save_pending = False
        self.save_now()

    def add_watcher(self, conn):
        with self.lock:
            self.watchers.append(conn)
            downloads = [dl.to_public() for dl in sorted(self.downloads.values(), key=lambda d: d.created_at, reverse=True)]
        self._send(conn, {"event": "snapshot", "downloads": downloads})

    def remove_watcher(self, conn):
        with self.lock:
            if conn in self.watchers:
                self.watchers.remove(conn)

    def _send(self, conn, obj):
        try:
            conn.sendall((json.dumps(obj) + "\n").encode("utf-8"))
        except OSError:
            pass

    def broadcast(self, dl):
        with self.lock:
            watchers = list(self.watchers)
        payload = {"event": "update", "download": dl.to_public()}
        for w in watchers:
            self._send(w, payload)

    def emit_progress(self, dl, force=False):
        last = self.last_progress_emit.get(dl.id, 0)
        t = time.monotonic()
        if not force and (t - last) < PROGRESS_INTERVAL:
            return
        self.last_progress_emit[dl.id] = t
        dl.updated_at = now_iso()
        self.broadcast(dl)

    def transition(self, dl, state, error=None):
        dl.state = state
        dl.updated_at = now_iso()
        if error is not None:
            dl.error = error
        if state == "completed":
            dl.completed_at = now_iso()
        self.save_now()
        self.broadcast(dl)

    def resolve_filename(self, filename, url):
        # basename() on a caller-supplied name, not just the URL-derived
        # fallback — an extension or a crafted "add" could otherwise pass
        # something like "../../.config/foo" and write outside ~/Downloads.
        if filename:
            filename = os.path.basename(filename)
        if not filename or filename in (".", ".."):
            parsed = urllib.parse.urlparse(url)
            filename = os.path.basename(urllib.parse.unquote(parsed.path)) or "download"
        filename = filename.strip() or "download"
        base, ext = os.path.splitext(filename)
        candidate = filename
        i = 1
        while os.path.exists(os.path.join(DOWNLOADS_DIR, candidate)):
            candidate = f"{base} ({i}){ext}"
            i += 1
        return candidate

    def add(self, args):
        url = args["url"]
        filename = self.resolve_filename(args.get("filename"), url)
        path = os.path.join(DOWNLOADS_DIR, filename)
        dl = Download(
            id=str(uuid.uuid4()),
            url=url,
            filename=filename,
            path=path,
            referrer=args.get("referrer"),
            cookie=args.get("cookie"),
            user_agent=args.get("user_agent") or USER_AGENT,
        )
        with self.lock:
            self.downloads[dl.id] = dl
        self.save_now()
        self.broadcast(dl)
        self._start_job(dl, fresh=True)
        return {"id": dl.id}

    def get(self, did):
        with self.lock:
            return self.downloads.get(did)

    def pause(self, did):
        dl = self.get(did)
        if not dl:
            raise ValueError("no such download")
        job = self.jobs.get(did)
        if job:
            job.pause()
        return {}

    def resume(self, did):
        dl = self.get(did)
        if not dl:
            raise ValueError("no such download")
        if dl.state not in ("paused", "failed"):
            raise ValueError(f"cannot resume from state {dl.state}")
        self._start_job(dl, fresh=False)
        return {}

    def retry(self, did):
        dl = self.get(did)
        if not dl:
            raise ValueError("no such download")
        if dl.state != "failed":
            raise ValueError("retry only valid on failed downloads")
        if not os.path.exists(dl.path):
            dl.received_bytes = 0
            dl.segments = []
        self._start_job(dl, fresh=False)
        return {}

    def cancel(self, did):
        dl = self.get(did)
        if not dl:
            raise ValueError("no such download")
        job = self.jobs.get(did)
        if job:
            job.cancel()
        else:
            try:
                os.remove(dl.path)
            except OSError:
                pass
            self.transition(dl, "cancelled")
        return {}

    def boost(self, did):
        dl = self.get(did)
        if not dl:
            raise ValueError("no such download")
        if dl.state not in ("downloading", "queued"):
            raise ValueError("can only boost an active download")
        if dl.boosted:
            raise ValueError("already boosted")
        threading.Thread(target=self._boost_worker, args=(did,), daemon=True).start()
        return {}

    # Re-splits whatever's left of the file across more connections. Probes
    # range support on the real remaining bytes FIRST, without touching the
    # live download at all — some CDNs ignore a Range header on a 1-byte
    # sanity probe but honor it on a real request, which is why a download
    # can start on a single connection even though the server could serve it
    # in parallel. Only pause the running job once we know there's actually
    # something to gain; otherwise a download that can't be boosted would
    # stall for no reason every time the button is pressed.
    def _boost_worker(self, did):
        dl = self.get(did)
        if not dl:
            return
        # A download started moments ago may not have its segments set yet
        # (the job's own probe does that in the background) — wait briefly
        # rather than silently giving up and leaving the button clickable
        # again with nothing having happened.
        waited = 0.0
        while dl and not dl.segments and waited < 5.0:
            time.sleep(0.1)
            waited += 0.1
            dl = self.get(did)
        if not dl or not dl.segments or dl.boosted:
            return
        probe_job = Job(self, dl, fresh=False)
        try:
            total, ranged = probe_job.probe()
        except (OSError, urllib.error.URLError, ValueError):
            ranged = False
        if not ranged:
            # Nothing to gain — mark it so the button stops offering to
            # retry a probe that will just fail the same way again.
            with self.lock:
                dl.boosted = True
            self.broadcast(dl)
            return

        incomplete = [seg for seg in dl.segments if not seg.done()]
        total_remaining = sum(seg.end - seg.remaining_start() + 1 for seg in incomplete)
        # BOOST_CONNECTIONS is a budget for the WHOLE download, not per
        # segment — splitting each of e.g. 8 existing segments into 16 of
        # its own would open 128 connections at once.
        target = min(BOOST_CONNECTIONS, max(len(incomplete), total_remaining // BOOST_MIN_SLICE if total_remaining else 0))
        if not incomplete or target <= len(incomplete):
            with self.lock:
                dl.boosted = True
            self.broadcast(dl)
            return

        job = self.jobs.get(did)
        if job:
            job.pause()
            # Wait for the real segment threads to actually stop before
            # touching dl.segments or starting a new job — a fixed sleep
            # isn't a guarantee, and a straggler thread still writing would
            # double-count bytes against the same segment (received_bytes
            # overshooting total_bytes).
            for t in job.threads:
                t.join(timeout=10)

        extra = target - len(incomplete)
        new_segments = [seg for seg in dl.segments if seg.done()]
        for seg in incomplete:
            remaining = seg.end - seg.remaining_start() + 1
            share = round(extra * remaining / total_remaining)
            pieces = max(1, min(share + 1, remaining // BOOST_MIN_SLICE or 1))
            if pieces <= 1:
                new_segments.append(seg)
                continue
            base = remaining // pieces
            start = seg.remaining_start()
            for i in range(pieces):
                end = seg.end if i == pieces - 1 else start + base - 1
                new_segments.append(Segment(start=start, end=end, received=0))
                start = end + 1
        with self.lock:
            dl.segments = new_segments
            dl.connections = len(new_segments)
            dl.boosted = True
            dl.ranged = True
        self._start_job(dl, fresh=False)

    def remove(self, did):
        dl = self.get(did)
        if not dl:
            raise ValueError("no such download")
        if dl.state in ("downloading", "queued"):
            raise ValueError("cannot remove an active download")
        # Dropping a paused/failed download from the list is the only way
        # left to get rid of it — without this it'd leave a same-named,
        # garbage-sized leftover file sitting in ~/Downloads forever with
        # nothing tracking it. A completed one's file is the real thing the
        # user downloaded, so that's never touched.
        if dl.state != "completed":
            try:
                os.remove(dl.path)
            except OSError:
                pass
        with self.lock:
            self.downloads.pop(did, None)
        self.save_now()
        return {}

    def list(self):
        with self.lock:
            downloads = [dl.to_public() for dl in sorted(self.downloads.values(), key=lambda d: d.created_at, reverse=True)]
        return {"downloads": downloads}

    def _start_job(self, dl, fresh):
        job = Job(self, dl, fresh=fresh)
        with self.lock:
            self.jobs[dl.id] = job
        job.start()


class Job:
    def __init__(self, manager, dl, fresh):
        self.manager = manager
        self.dl = dl
        self.fresh = fresh
        self.cancelled = False
        self.paused = False
        self.lock = threading.Lock()
        self.threads = []
        self.active_segments = 0
        self.last_speed_sample = (time.monotonic(), dl.received_bytes)
        self.fd = None

    def headers(self):
        h = {"User-Agent": self.dl.user_agent or USER_AGENT}
        if self.dl.referrer:
            h["Referer"] = self.dl.referrer
        if self.dl.cookie:
            h["Cookie"] = self.dl.cookie
        return h

    def probe(self):
        req = urllib.request.Request(self.dl.url, headers={**self.headers(), "Range": "bytes=0-0"})
        try:
            with urllib.request.urlopen(req, timeout=15) as resp:
                status = resp.status
                content_range = resp.headers.get("Content-Range")
                content_length = resp.headers.get("Content-Length")
                accept_ranges = resp.headers.get("Accept-Ranges", "")
                resp.read(1)
        except urllib.error.HTTPError as e:
            if e.code == 416:
                status = 200
                content_range = None
                content_length = e.headers.get("Content-Length")
                accept_ranges = e.headers.get("Accept-Ranges", "")
            else:
                raise
        total = None
        ranged = False
        if content_range and "/" in content_range:
            try:
                total = int(content_range.rsplit("/", 1)[1])
                ranged = True
            except ValueError:
                total = None
        elif status == 206:
            ranged = True
            if content_length:
                total = int(content_length)
        if total is None and content_length:
            try:
                total = int(content_length)
            except ValueError:
                total = None
        if "bytes" not in accept_ranges.lower() and status != 206:
            ranged = False
        return total, ranged

    def connection_count(self, total):
        if total is None:
            return 1
        mb = total / (1024 * 1024)
        if mb < 1:
            return 1
        if mb < 10:
            return 2
        if mb < 50:
            return 4
        return min(8, MAX_CONNECTIONS)

    def start(self):
        threading.Thread(target=self._run, daemon=True).start()

    def _run(self):
        dl = self.dl
        try:
            if self.fresh or not dl.segments:
                total, ranged = self.probe()
                dl.total_bytes = total
                dl.ranged = ranged
                if ranged and total is not None:
                    n = self.connection_count(total)
                    base = total // n
                    segs = []
                    start = 0
                    for i in range(n):
                        end = total - 1 if i == n - 1 else start + base - 1
                        segs.append(Segment(start=start, end=end, received=0))
                        start = end + 1
                    dl.segments = segs
                else:
                    dl.segments = [Segment(start=0, end=(total - 1) if total else -1, received=0)]
                dl.received_bytes = 0
                fd = os.open(dl.path, os.O_WRONLY | os.O_CREAT, 0o644)
                try:
                    if total:
                        os.ftruncate(fd, total)
                finally:
                    os.close(fd)
            else:
                if not dl.ranged:
                    # A server that never confirmed Accept-Ranges can't be
                    # trusted to honor a mid-stream Range request either —
                    # it may just ignore it and hand back the whole file
                    # again from byte 0, which this code would then write
                    # at the wrong file offset and corrupt the download.
                    # Safer to restart this segment from scratch, same as
                    # a browser falling back to a fresh download.
                    for seg in dl.segments:
                        seg.received = 0
                        seg.eof = False
                    try:
                        fd = os.open(dl.path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o644)
                        os.close(fd)
                    except OSError:
                        pass
                dl.received_bytes = sum(s.received for s in dl.segments)

            self.manager.transition(dl, "downloading")
            dl.connections = len(dl.segments)

            self.fd = os.open(dl.path, os.O_WRONLY)
            threads = []
            for seg in dl.segments:
                if seg.done():
                    continue
                t = threading.Thread(target=self._run_segment, args=(seg,), daemon=True)
                threads.append(t)
            self.threads = threads
            with self.lock:
                self.active_segments = len(threads)
            if not threads:
                self._finish()
                return
            for t in threads:
                t.start()
            for t in threads:
                t.join()

            if self.cancelled:
                return
            if self.paused:
                self.manager.transition(dl, "paused")
                return
            if dl.error:
                self.manager.transition(dl, "failed", error=dl.error)
                self._notify(False)
                return
            self._finish()
        except Exception as e:
            dl.error = str(e)
            self.manager.transition(dl, "failed", error=str(e))
            self._notify(False)
        finally:
            if self.fd is not None:
                try:
                    os.close(self.fd)
                except OSError:
                    pass
            with self.manager.lock:
                self.manager.jobs.pop(dl.id, None)

    def _finish(self):
        dl = self.dl
        if dl.total_bytes:
            try:
                os.truncate(dl.path, dl.total_bytes)
            except OSError:
                pass
            # Progress emits are throttled, so the last one seen before this
            # can under-report — snap it to the real total on completion.
            dl.received_bytes = dl.total_bytes
        self.manager.transition(dl, "completed")
        self._notify(True)

    def _run_segment(self, seg):
        dl = self.dl
        attempts = 0
        while True:
            if self.cancelled or self.paused:
                return
            start = seg.remaining_start()
            if seg.end >= 0 and start > seg.end:
                return
            range_header = f"bytes={start}-" if seg.end < 0 else f"bytes={start}-{seg.end}"
            req = urllib.request.Request(dl.url, headers={**self.headers(), "Range": range_header})
            try:
                with urllib.request.urlopen(req, timeout=30) as resp:
                    offset = start
                    while True:
                        if self.cancelled or self.paused:
                            resp.close()
                            return
                        chunk = resp.read(CHUNK_SIZE)
                        if not chunk:
                            seg.eof = True
                            break
                        os.pwrite(self.fd, chunk, offset)
                        offset += len(chunk)
                        seg.received += len(chunk)
                        with self.lock:
                            dl.received_bytes = sum(s.received for s in dl.segments)
                        self._update_speed()
                        self.manager.save_debounced()
                        self.manager.emit_progress(dl)
                return
            except (urllib.error.URLError, http.client.HTTPException, socket.timeout) as e:
                # Network hiccups: worth a few retries with backoff.
                # (urllib.error.URLError is itself an OSError subclass, so
                # this must come before the plain-OSError case below or
                # every network error would be caught there instead and
                # never retried.)
                attempts += 1
                if self.cancelled or self.paused:
                    return
                if attempts > len(SEGMENT_RETRY_DELAYS):
                    dl.error = f"segment failed: {e}"
                    return
                time.sleep(SEGMENT_RETRY_DELAYS[attempts - 1])
            except OSError as e:
                # Disk-full, permission or similar local errors won't fix
                # themselves by waiting and retrying the network request —
                # fail immediately instead of burning ~10s of backoff on
                # something that'll just fail the exact same way each time.
                if self.cancelled or self.paused:
                    return
                dl.error = f"segment failed: {e}"
                return

    def _update_speed(self):
        dl = self.dl
        t = time.monotonic()
        last_t, last_bytes = self.last_speed_sample
        dt = t - last_t
        if dt >= PROGRESS_INTERVAL:
            instant = max(0.0, (dl.received_bytes - last_bytes) / dt)
            # Smoothed (not raw instantaneous) so the UI number doesn't jump
            # around every tick — an exponential moving average over the
            # last few samples rather than just the most recent one.
            dl.speed_bps = instant if dl.speed_bps <= 0 else dl.speed_bps * 0.7 + instant * 0.3
            self.last_speed_sample = (t, dl.received_bytes)

    def pause(self):
        self.paused = True
        self.dl.speed_bps = 0.0

    def cancel(self):
        self.cancelled = True
        dl = self.dl
        for t in self.threads:
            t.join(timeout=2)
        try:
            os.remove(dl.path)
        except OSError:
            pass
        dl.received_bytes = 0
        dl.segments = []
        self.manager.transition(dl, "cancelled")

    def _notify(self, success):
        notify_and_chime(self.dl, success)


def notify_and_chime(dl, success):
    try:
        _notify_dbus(dl, success)
    except Exception as e:
        sys.stderr.write(f"obelisk-idm: notification failed: {e}\n")
    try:
        _play_sound(success)
    except Exception as e:
        sys.stderr.write(f"obelisk-idm: sound cue failed: {e}\n")


def _notify_dbus(dl, success):
    import dbus

    bus = dbus.SessionBus()
    obj = bus.get_object("org.freedesktop.Notifications", "/org/freedesktop/Notifications")
    iface = dbus.Interface(obj, "org.freedesktop.Notifications")
    summary = "Download complete" if success else "Download failed"
    body = dl.filename if success else f"{dl.filename}: {dl.error or 'unknown error'}"
    # We already play our own cue below; tell the notification server not to chime too.
    hints = {"suppress-sound": True}
    iface.Notify("Downloads", 0, "", summary, body, [], hints, -1)


SOUND_VOLUME = 0.35  # the stock freedesktop cues play at full volume otherwise


def _play_sound(success):
    name = "complete.oga" if success else "dialog-error.oga"
    sound = f"/usr/share/sounds/freedesktop/stereo/{name}"
    if os.path.exists("/usr/bin/pw-play"):
        cmd = ["/usr/bin/pw-play", "--volume", str(SOUND_VOLUME), sound]
    else:
        cmd = ["/usr/bin/paplay", f"--volume={round(SOUND_VOLUME * 65536)}", sound]
    subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class Handler(socketserver.BaseRequestHandler):
    def handle(self):
        manager = self.server.manager
        is_watcher = False
        buf = b""
        try:
            while True:
                data = self.request.recv(65536)
                if not data:
                    break
                buf += data
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    if not line.strip():
                        continue
                    self._dispatch(manager, line, is_watcher)
                    if self._last_was_watch:
                        is_watcher = True
        except (ConnectionResetError, BrokenPipeError):
            pass
        finally:
            if is_watcher:
                manager.remove_watcher(self.request)

    _last_was_watch = False

    def _dispatch(self, manager, line, is_watcher):
        self._last_was_watch = False
        try:
            req = json.loads(line.decode("utf-8"))
        except ValueError:
            return
        req_id = req.get("id")
        cmd = req.get("cmd")
        args = req.get("args") or {}
        if cmd == "watch":
            self._last_was_watch = True
            manager.add_watcher(self.request)
            return
        try:
            if cmd == "add":
                result = manager.add(args)
            elif cmd == "pause":
                result = manager.pause(args["id"])
            elif cmd == "resume":
                result = manager.resume(args["id"])
            elif cmd == "cancel":
                result = manager.cancel(args["id"])
            elif cmd == "retry":
                result = manager.retry(args["id"])
            elif cmd == "remove":
                result = manager.remove(args["id"])
            elif cmd == "boost":
                result = manager.boost(args["id"])
            elif cmd == "list":
                result = manager.list()
            else:
                raise ValueError(f"unknown command: {cmd}")
            self._reply(req_id, True, result=result)
        except Exception as e:
            self._reply(req_id, False, error=str(e))

    def _reply(self, req_id, ok, result=None, error=None):
        obj = {"id": req_id, "ok": ok}
        if ok:
            obj["result"] = result
        else:
            obj["error"] = error
        self.request.sendall((json.dumps(obj) + "\n").encode("utf-8"))


class Server(socketserver.ThreadingUnixStreamServer):
    allow_reuse_address = True
    daemon_threads = True


def bind_socket(path):
    if os.path.exists(path):
        probe = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            probe.connect(path)
            probe.close()
            sys.stderr.write(f"obelisk-idm: a live daemon already owns {path}\n")
            sys.exit(1)
        except OSError:
            probe.close()
            os.unlink(path)
    server = Server(path, Handler)
    os.chmod(path, 0o600)
    return server


def main():
    manager = Manager()
    path = socket_path()
    server = bind_socket(path)
    server.manager = manager

    def shutdown(signum, frame):
        manager.save_now()
        try:
            os.unlink(path)
        except OSError:
            pass
        os._exit(0)

    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)

    manager.resume_pending()
    server.serve_forever()


if __name__ == "__main__":
    main()
