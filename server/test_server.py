"""Integration tests for the BRIAN VN license server.

Run from server/: python -m unittest test_server -v
Starts the real HTTP server on an ephemeral port with a temp database and
exercises the exact protocol the iOS app speaks.
"""
import json
import os
import sys
import tempfile
import threading
import time
import unittest
import urllib.request
from pathlib import Path

_TMP_DB = os.path.join(tempfile.gettempdir(), "brianvn_test_%d.db" % os.getpid())
os.environ["BRIANVN_DB"] = _TMP_DB
_TMP_MANIFEST = os.path.join(tempfile.gettempdir(), "brianvn_test_manifest.json")
with open(_TMP_MANIFEST, "w", encoding="utf-8") as _f:
    json.dump({"revision": 7, "features": [
        {"id": "Aim.Body.Free.Fire.3105", "file": "aim_body.bin",
         "title": "Aim vào phần thân", "detail": "", "icon": "sparkles", "enabled": True},
    ]}, _f, ensure_ascii=False)
os.environ["BRIANVN_MANIFEST"] = _TMP_MANIFEST

sys.path.insert(0, str(Path(__file__).resolve().parent))

import server as server_module

KEY_RE = server_module.KEY_FULL_RE


class ServerTestCase(unittest.TestCase):
    def setUp(self):
        for _db in (os.environ.get("BRIANVN_DB", ""),):
            if _db and os.path.exists(_db):
                os.remove(_db)
        self.httpd = server_module.make_server(host="127.0.0.1", port=0)
        self.base = "http://127.0.0.1:%d" % self.httpd.server_address[1]
        self.thread = threading.Thread(target=self.httpd.serve_forever, daemon=True)
        self.thread.start()
        self.admin_headers = {"X-Admin-Token": server_module.admin_token()}

    def tearDown(self):
        self.httpd.shutdown()
        self.httpd.server_close()

    def request(self, path, method="GET", body=None, headers=None):
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(self.base + path, data=data, method=method)
        req.add_header("Content-Type", "application/json")
        for k, v in (headers or {}).items():
            req.add_header(k, v)
        with urllib.request.urlopen(req, timeout=5) as resp:
            return json.loads(resp.read().decode())

    def admin(self, path, method="GET", body=None):
        return self.request(path, method, body, self.admin_headers)

    def gen_keys(self, count=1, max_devices=1, expires_days=0, note=""):
        return self.admin("/admin/keys", "POST", {
            "count": count, "max_devices": max_devices,
            "expires_days": expires_days, "note": note,
        })["keys"]

    def verify(self, key, device_id="device-A"):
        return self.request("/verify", "POST", {"key": key, "device_id": device_id})


class TestKeyGeneration(ServerTestCase):
    def test_key_format(self):
        keys = self.gen_keys(count=5)
        self.assertEqual(len(keys), 5)
        for k in keys:
            self.assertRegex(k, KEY_RE)
        self.assertEqual(len(set(keys)), 5)

    def test_admin_requires_token(self):
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self.request("/admin/keys", "POST", {"count": 1})
        self.assertEqual(ctx.exception.code, 401)


class TestVerifyFlow(ServerTestCase):
    def test_unknown_key_invalid(self):
        r = self.verify("BRIAN-AAAA-BBBB-CCCC")
        self.assertEqual(r["status"], "invalid")

    def test_malformed_key_invalid(self):
        r = self.verify("HELLO-WORLD")
        self.assertEqual(r["status"], "invalid")

    def test_missing_device_invalid(self):
        key = self.gen_keys()[0]
        r = self.verify(key, device_id="")
        self.assertEqual(r["status"], "invalid")

    def test_valid_key_new_device_ok(self):
        key = self.gen_keys()[0]
        r = self.verify(key)
        self.assertEqual(r["status"], "ok")
        self.assertTrue(r.get("token"))

    def test_same_device_repeat_ok(self):
        key = self.gen_keys(max_devices=1)[0]
        self.assertEqual(self.verify(key)["status"], "ok")
        self.assertEqual(self.verify(key)["status"], "ok")
        devices = self.admin("/admin/devices?key=" + key)["devices"]
        self.assertEqual(len(devices), 1)

    def test_device_limit(self):
        key = self.gen_keys(max_devices=2)[0]
        self.assertEqual(self.verify(key, "d1")["status"], "ok")
        self.assertEqual(self.verify(key, "d2")["status"], "ok")
        self.assertEqual(self.verify(key, "d3")["status"], "limit")

    def test_locked_key(self):
        key = self.gen_keys()[0]
        self.admin("/admin/keys/status", "POST", {"key": key, "status": "locked"})
        self.assertEqual(self.verify(key)["status"], "locked")

    def test_expired_key(self):
        key = self.gen_keys()[0]
        past = int(time.time()) - 3600
        self.admin("/admin/keys/expire", "POST", {"key": key, "expires_at": past})
        self.assertEqual(self.verify(key)["status"], "expired")

    def test_expired_key_revive(self):
        key = self.gen_keys()[0]
        self.admin("/admin/keys/expire", "POST", {"key": key, "expires_at": int(time.time()) - 60})
        self.assertEqual(self.verify(key)["status"], "expired")
        self.admin("/admin/keys/expire", "POST", {"key": key, "expires_at": 0})
        self.assertEqual(self.verify(key)["status"], "ok")


class TestManifest(ServerTestCase):
    def test_manifest_served(self):
        r = self.request("/manifest.json")
        self.assertEqual(r["revision"], 7)
        self.assertEqual(r["features"][0]["id"], "Aim.Body.Free.Fire.3105")


class TestRoot(ServerTestCase):
    def test_root_status(self):
        r = self.request("/")
        self.assertEqual(r["service"], "BRIAN VN license server")


if __name__ == "__main__":
    unittest.main()