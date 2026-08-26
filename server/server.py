"""BRIAN VN license server.

Single-file, standard-library-only (Python 3.8+). Speaks the protocol the
reconstructed app expects:

  POST/GET /verify         {"key","device_id"} -> {"status","reason","token"}
                           status: ok | invalid | locked | expired | limit
  GET      /manifest.json  game-patch feature manifest (manifest.json beside this file)
  GET      /admin          admin UI (header X-Admin-Token)
  POST     /admin/keys     {"count","max_devices","expires_days","note"} -> {"keys":[...]}
  GET      /admin/keys     list keys with device counts
  POST     /admin/keys/status  {"key","status": "active"|"locked"}
  POST     /admin/keys/expire  {"key","expires_at": unix_seconds, 0 = never}
  GET      /admin/devices?key=...  devices bound to a key

Storage: SQLite (brianvn.db). Override paths with env BRIANVN_DB / BRIANVN_MANIFEST.
Admin token: env ADMIN_TOKEN, else auto-generated into admin_token.txt on first run.

Run:  python server.py          (serves on 0.0.0.0:8080, override with PORT)
"""
from contextlib import contextmanager
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.environ.get("BRIANVN_DB", os.path.join(BASE_DIR, "brianvn.db"))
MANIFEST_PATH = os.environ.get("BRIANVN_MANIFEST", os.path.join(BASE_DIR, "manifest.json"))
ADMIN_PAGE_PATH = os.path.join(BASE_DIR, "admin_page.html")
ADMIN_TOKEN_FILE = os.path.join(BASE_DIR, "admin_token.txt")
PORT = int(os.environ.get("PORT", "8080"))

KEY_PREFIX = "BRIAN"
KEY_GROUP_LEN = 4
KEY_GROUPS = 3
KEY_CHARSET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
KEY_FULL_RE = r"^BRIAN-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$"

_SCHEMA = """
CREATE TABLE IF NOT EXISTS keys(
  key TEXT PRIMARY KEY,
  created_at INTEGER NOT NULL,
  expires_at INTEGER,
  max_devices INTEGER NOT NULL DEFAULT 1,
  status TEXT NOT NULL DEFAULT 'active',
  note TEXT NOT NULL DEFAULT ''
);
CREATE TABLE IF NOT EXISTS devices(
  key TEXT NOT NULL,
  device_id TEXT NOT NULL,
  first_seen INTEGER NOT NULL,
  last_seen INTEGER NOT NULL,
  PRIMARY KEY(key, device_id)
);
CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);
"""


@contextmanager
def db():
    conn = sqlite3.connect(DB_PATH, timeout=10)
    conn.row_factory = sqlite3.Row
    conn.executescript(_SCHEMA)
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def admin_token():
    token = os.environ.get("ADMIN_TOKEN")
    if token:
        return token
    if os.path.exists(ADMIN_TOKEN_FILE):
        with open(ADMIN_TOKEN_FILE, "r", encoding="utf-8") as f:
            token = f.read().strip()
        if token:
            return token
    token = secrets.token_urlsafe(24)
    with open(ADMIN_TOKEN_FILE, "w", encoding="utf-8") as f:
        f.write(token)
    return token


_secret_lock = threading.Lock()


def server_secret():
    with _secret_lock:
        with db() as conn:
            row = conn.execute("SELECT v FROM meta WHERE k='secret'").fetchone()
            if row:
                return row["v"]
            secret = secrets.token_hex(32)
            conn.execute("INSERT OR IGNORE INTO meta(k, v) VALUES('secret', ?)", (secret,))
            return secret


def generate_key(rng=secrets.choice):
    groups = [
        "".join(rng(KEY_CHARSET) for _ in range(KEY_GROUP_LEN))
        for _ in range(KEY_GROUPS)
    ]
    return "%s-%s" % (KEY_PREFIX, "-".join(groups))


def issue_token(key, device_id):
    mac = hmac.new(
        server_secret().encode(),
        ("%s|%s|%d" % (key, device_id, int(time.time() // 86400))).encode(),
        hashlib.sha256,
    )
    return mac.hexdigest()[:40]


def verify_key(key, device_id):
    key = (key or "").strip().upper()
    device_id = (device_id or "").strip()
    if not re.match(KEY_FULL_RE, key) or not device_id:
        return {"status": "invalid", "reason": "bad request", "token": None}
    now = int(time.time())
    with db() as conn:
        row = conn.execute("SELECT * FROM keys WHERE key=?", (key,)).fetchone()
        if row is None:
            return {"status": "invalid", "reason": "unknown key", "token": None}
        if row["status"] == "locked":
            return {"status": "locked", "reason": "key locked", "token": None}
        if row["expires_at"] and row["expires_at"] < now:
            return {"status": "expired", "reason": "key expired", "token": None}
        known = conn.execute(
            "SELECT 1 FROM devices WHERE key=? AND device_id=?", (key, device_id)
        ).fetchone()
        if known is None:
            count = conn.execute(
                "SELECT COUNT(*) AS c FROM devices WHERE key=?", (key,)
            ).fetchone()["c"]
            if count >= row["max_devices"]:
                return {"status": "limit", "reason": "device limit reached", "token": None}
            conn.execute(
                "INSERT INTO devices(key, device_id, first_seen, last_seen) VALUES(?,?,?,?)",
                (key, device_id, now, now),
            )
        else:
            conn.execute(
                "UPDATE devices SET last_seen=? WHERE key=? AND device_id=?",
                (now, key, device_id),
            )
    return {"status": "ok", "reason": None, "token": issue_token(key, device_id)}


def make_server(host="0.0.0.0", port=PORT):
    class Handler(BaseHTTPRequestHandler):
        server_version = "BrianVNLic/1.0"

        def log_message(self, fmt, *args):
            pass

        def _send(self, code, payload, content_type="application/json"):
            body = payload if isinstance(payload, bytes) else json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "%s; charset=utf-8" % content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def _body(self):
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0:
                return {}
            try:
                return json.loads(self.rfile.read(length).decode("utf-8"))
            except (ValueError, UnicodeDecodeError):
                return {}

        def _authorized(self):
            return self.headers.get("X-Admin-Token", "") == admin_token()

        def do_GET(self):
            url = urlparse(self.path)
            path = url.path
            if path == "/":
                self._send(200, {"service": "BRIAN VN license server", "time": int(time.time())})
            elif path == "/manifest.json":
                try:
                    with open(MANIFEST_PATH, "rb") as f:
                        self._send(200, f.read(), "application/json")
                except OSError:
                    self._send(404, {"error": "manifest not found"})
            elif path == "/verify":
                q = parse_qs(url.query)
                key = (q.get("key") or [""])[0]
                device_id = (q.get("device_id") or [""])[0]
                self._send(200, verify_key(key, device_id))
            elif path == "/admin":
                if not self._authorized():
                    self._send(401, {"error": "unauthorized"})
                    return
                try:
                    with open(ADMIN_PAGE_PATH, "rb") as f:
                        self._send(200, f.read(), "text/html")
                except OSError:
                    self._send(500, {"error": "admin page missing"})
            elif path == "/admin/keys":
                if not self._authorized():
                    self._send(401, {"error": "unauthorized"})
                    return
                with db() as conn:
                    rows = conn.execute(
                        "SELECT k.key, k.created_at, k.expires_at, k.max_devices, k.status, k.note,"
                        " (SELECT COUNT(*) FROM devices d WHERE d.key = k.key) AS devices"
                        " FROM keys k ORDER BY k.created_at DESC LIMIT 500"
                    ).fetchall()
                self._send(200, {"keys": [dict(r) for r in rows]})
            elif path == "/admin/devices":
                if not self._authorized():
                    self._send(401, {"error": "unauthorized"})
                    return
                key = (parse_qs(url.query).get("key") or [""])[0]
                with db() as conn:
                    rows = conn.execute(
                        "SELECT device_id, first_seen, last_seen FROM devices WHERE key=? ORDER BY last_seen DESC",
                        (key,),
                    ).fetchall()
                self._send(200, {"devices": [dict(r) for r in rows]})
            else:
                self._send(404, {"error": "not found"})

        def do_POST(self):
            url = urlparse(self.path)
            path = url.path
            if path == "/verify":
                body = self._body()
                self._send(200, verify_key(body.get("key", ""), body.get("device_id", "")))
                return
            if not self._authorized():
                self._send(401, {"error": "unauthorized"})
                return
            body = self._body()
            if path == "/admin/keys":
                try:
                    count = max(1, min(int(body.get("count", 1)), 500))
                    max_devices = max(1, min(int(body.get("max_devices", 1)), 100))
                    expires_days = max(0, int(body.get("expires_days", 0)))
                except (TypeError, ValueError):
                    self._send(400, {"error": "bad parameters"})
                    return
                now = int(time.time())
                expires_at = (now + expires_days * 86400) if expires_days > 0 else None
                note = str(body.get("note", ""))[:200]
                keys = []
                with db() as conn:
                    while len(keys) < count:
                        key = generate_key()
                        try:
                            conn.execute(
                                "INSERT INTO keys(key, created_at, expires_at, max_devices, status, note)"
                                " VALUES(?,?,?,?,'active',?)",
                                (key, now, expires_at, max_devices, note),
                            )
                            keys.append(key)
                        except sqlite3.IntegrityError:
                            continue
                self._send(200, {"keys": keys})
            elif path == "/admin/keys/status":
                key = str(body.get("key", "")).upper()
                status = body.get("status", "")
                if status not in ("active", "locked"):
                    self._send(400, {"error": "status must be active|locked"})
                    return
                with db() as conn:
                    cur = conn.execute("UPDATE keys SET status=? WHERE key=?", (status, key))
                self._send(200, {"updated": cur.rowcount})
            elif path == "/admin/keys/expire":
                key = str(body.get("key", "")).upper()
                try:
                    expires_at = int(body.get("expires_at", 0))
                except (TypeError, ValueError):
                    self._send(400, {"error": "bad expires_at"})
                    return
                with db() as conn:
                    cur = conn.execute(
                        "UPDATE keys SET expires_at=? WHERE key=?",
                        (expires_at if expires_at > 0 else None, key),
                    )
                self._send(200, {"updated": cur.rowcount})
            else:
                self._send(404, {"error": "not found"})

    return ThreadingHTTPServer((host, port), Handler)


if __name__ == "__main__":
    token = admin_token()
    httpd = make_server()
    print("BRIAN VN license server")
    print("  listening : http://0.0.0.0:%d" % PORT)
    print("  admin     : /admin  (X-Admin-Token header, or paste in the page)")
    print("  admin token: %s" % token)
    print("  db        : %s" % DB_PATH)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass