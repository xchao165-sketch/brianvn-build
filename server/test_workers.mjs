// Integration tests for the Cloudflare Workers (paid + trial).
// Run: node --test test_workers.mjs
import { test, beforeEach } from "node:test";
import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";

const paid = (await import("./worker-paid.js")).default;
const trial = (await import("./worker-trial.js")).default;

class MockD1 {
  constructor() {
    this.db = new DatabaseSync(":memory:");
  }
  exec(sql) {
    this.db.exec(sql);
    return Promise.resolve();
  }
  prepare(sql) {
    const exec = (args, mode) => {
      const stmt = this.db.prepare(sql);
      if (mode === "first") {
        const rows = args.length ? stmt.all(...args) : stmt.all();
        return rows[0] === undefined ? null : rows[0];
      }
      if (mode === "all") {
        const rows = args.length ? stmt.all(...args) : stmt.all();
        return { results: rows };
      }
      const info = args.length ? stmt.run(...args) : stmt.run();
      return { meta: { changes: info.changes } };
    };
    return {
      bind: (...args) => ({
        first: async () => exec(args, "first"),
        all: async () => exec(args, "all"),
        run: async () => exec(args, "run"),
      }),
      first: async () => exec([], "first"),
      all: async () => exec([], "all"),
      run: async () => exec([], "run"),
    };
  }
}

const KEY_RE = /^BRIAN-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/;

function makeEnv(extra = {}) {
  return { DB: new MockD1(), ADMIN_TOKEN: "test-admin-token", ...extra };
}

async function call(worker, env, url, opts = {}) {
  const req = new Request(url, {
    method: opts.method || "GET",
    headers: opts.headers || {},
    body: opts.body ? JSON.stringify(opts.body) : undefined,
  });
  return worker.fetch(req, env);
}

async function json(worker, env, url, opts) {
  const res = await call(worker, env, url, opts);
  return { status: res.status, body: await res.json() };
}

function authHeaders(token = "test-admin-token") {
  return { "X-Admin-Token": token };
}

const now = () => Math.floor(Date.now() / 1000);

beforeEach(() => {});

test("paid: admin requires token", async () => {
  const env = makeEnv();
  const r = await json(paid, env, "https://paid.workers.dev/admin/keys");
  assert.equal(r.status, 401);
});

test("paid: key generation matches app format", async () => {
  const env = makeEnv();
  const r = await json(paid, env, "https://paid.workers.dev/admin/keys", {
    method: "POST",
    headers: authHeaders(),
    body: { count: 5, max_devices: 1, expires_days: 0, note: "" },
  });
  assert.equal(r.status, 200);
  assert.equal(r.body.keys.length, 5);
  for (const k of r.body.keys) assert.match(k, KEY_RE);
  assert.equal(new Set(r.body.keys).size, 5);
});

test("paid: verify flow (unknown / ok / repeat / limit)", async () => {
  const env = makeEnv();
  const gen = await json(paid, env, "https://paid.workers.dev/admin/keys", {
    method: "POST",
    headers: authHeaders(),
    body: { count: 1, max_devices: 2, expires_days: 0, note: "" },
  });
  const key = gen.body.keys[0];

  const unknown = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key: "BRIAN-AAAA-BBBB-CCCC", device_id: "d1" },
  });
  assert.equal(unknown.body.status, "invalid");

  const malformed = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key: "HELLO-WORLD", device_id: "d1" },
  });
  assert.equal(malformed.body.status, "invalid");

  const ok1 = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key, device_id: "d1" },
  });
  assert.equal(ok1.body.status, "ok");
  assert.ok(ok1.body.token);

  const ok2 = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key, device_id: "d1" },
  });
  assert.equal(ok2.body.status, "ok");

  const ok3 = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key, device_id: "d2" },
  });
  assert.equal(ok3.body.status, "ok");

  const limited = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key, device_id: "d3" },
  });
  assert.equal(limited.body.status, "limit");
});

test("paid: locked and expired keys", async () => {
  const env = makeEnv();
  const gen = await json(paid, env, "https://paid.workers.dev/admin/keys", {
    method: "POST",
    headers: authHeaders(),
    body: { count: 2, max_devices: 1, expires_days: 0, note: "" },
  });
  const [k1, k2] = gen.body.keys;

  await json(paid, env, "https://paid.workers.dev/admin/keys/status", {
    method: "POST",
    headers: authHeaders(),
    body: { key: k1, status: "locked" },
  });
  const locked = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key: k1, device_id: "d1" },
  });
  assert.equal(locked.body.status, "locked");

  await json(paid, env, "https://paid.workers.dev/admin/keys/expire", {
    method: "POST",
    headers: authHeaders(),
    body: { key: k2, expires_at: now() - 3600 },
  });
  const expired = await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key: k2, device_id: "d1" },
  });
  assert.equal(expired.body.status, "expired");
});

test("paid: GET /verify with query params works", async () => {
  const env = makeEnv();
  const gen = await json(paid, env, "https://paid.workers.dev/admin/keys", {
    method: "POST",
    headers: authHeaders(),
    body: { count: 1, max_devices: 1, expires_days: 0, note: "" },
  });
  const key = gen.body.keys[0];
  const r = await json(
    paid,
    env,
    "https://paid.workers.dev/verify?key=" + encodeURIComponent(key) + "&device_id=d1"
  );
  assert.equal(r.body.status, "ok");
});

test("paid: device list", async () => {
  const env = makeEnv();
  const gen = await json(paid, env, "https://paid.workers.dev/admin/keys", {
    method: "POST",
    headers: authHeaders(),
    body: { count: 1, max_devices: 2, expires_days: 0, note: "" },
  });
  const key = gen.body.keys[0];
  await json(paid, env, "https://paid.workers.dev/verify", {
    method: "POST",
    body: { key, device_id: "dX" },
  });
  const r = await json(paid, env, "https://paid.workers.dev/admin/devices?key=" + key, {
    headers: authHeaders(),
  });
  assert.equal(r.body.devices.length, 1);
  assert.equal(r.body.devices[0].device_id, "dX");
});

test("trial: closed by default, opens and closes via admin", async () => {
  const env = makeEnv();
  const closed = await json(trial, env, "https://trial.workers.dev/trial/status");
  assert.equal(closed.status, 200);
  assert.equal(closed.body.open, false);
  assert.ok(closed.body.message);

  const badAuth = await json(trial, env, "https://trial.workers.dev/admin/trial", {
    method: "POST",
    headers: authHeaders("wrong"),
    body: { open: true, until: 0 },
  });
  assert.equal(badAuth.status, 401);

  await json(trial, env, "https://trial.workers.dev/admin/trial", {
    method: "POST",
    headers: authHeaders(),
    body: { open: true, until: 0 },
  });
  const open = await json(trial, env, "https://trial.workers.dev/trial/status");
  assert.equal(open.body.open, true);

  await json(trial, env, "https://trial.workers.dev/admin/trial", {
    method: "POST",
    headers: authHeaders(),
    body: { open: false, until: 0 },
  });
  const reopened = await json(trial, env, "https://trial.workers.dev/trial/status");
  assert.equal(reopened.body.open, false);
});

test("trial: auto-close at until timestamp", async () => {
  const env = makeEnv();
  await json(trial, env, "https://trial.workers.dev/admin/trial", {
    method: "POST",
    headers: authHeaders(),
    body: { open: true, until: now() - 60 },
  });
  const r = await json(trial, env, "https://trial.workers.dev/trial/status");
  assert.equal(r.body.open, false);

  await json(trial, env, "https://trial.workers.dev/admin/trial", {
    method: "POST",
    headers: authHeaders(),
    body: { open: true, until: now() + 3600 },
  });
  const r2 = await json(trial, env, "https://trial.workers.dev/trial/status");
  assert.equal(r2.body.open, true);
  assert.ok(r2.body.until > now());
});

test("trial: manifest served publicly", async () => {
  const env = makeEnv();
  const r = await json(trial, env, "https://trial.workers.dev/manifest.json");
  assert.equal(r.body.revision, 1);
  assert.ok(r.body.features.length > 0);
});

test("trial: paid endpoints absent", async () => {
  const env = makeEnv();
  const r = await json(trial, env, "https://trial.workers.dev/verify", {
    method: "POST",
    body: { key: "BRIAN-AAAA-BBBB-CCCC", device_id: "d1" },
  });
  assert.equal(r.status, 401);
});

test("paid: trial endpoint absent", async () => {
  const env = makeEnv();
  const r = await json(paid, env, "https://paid.workers.dev/trial/status");
  assert.equal(r.status, 401);
});