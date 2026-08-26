// BRIAN VN — PAID license server (Cloudflare Worker, free plan)
//
// Paste into Cloudflare dashboard: Workers & Pages -> Create Worker -> paste -> Deploy.
// Then create a D1 database, bind it as "DB", and set env var ADMIN_TOKEN.
// See DEPLOY.md for the step-by-step.
//
// Endpoints:
//   GET  /                       status
//   POST /verify                 {"key","device_id"}  (also GET /verify?key=&device_id=)
//   GET  /admin                  admin page (header X-Admin-Token)
//   POST /admin/keys             {"count","max_devices","expires_days","note"}
//   GET  /admin/keys             list keys with device counts
//   POST /admin/keys/status      {"key","status":"active"|"locked"}
//   POST /admin/keys/expire      {"key","expires_at": unix seconds, 0 = never}
//   GET  /admin/devices?key=...  devices bound to a key

const KEY_GROUPS = 3;
const KEY_GROUP_LEN = 4;
const KEY_PREFIX = "BRIAN";
const KEY_CHARSET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
const KEY_FULL_RE = /^BRIAN-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/;

const SCHEMA = `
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
`;

function pick(charset) {
  const i = Math.floor(Math.random() * charset.length);
  return charset[i];
}

function generateKey() {
  const groups = [];
  for (let g = 0; g < KEY_GROUPS; g++) {
    let s = "";
    for (let i = 0; i < KEY_GROUP_LEN; i++) s += pick(KEY_CHARSET);
    groups.push(s);
  }
  return KEY_PREFIX + "-" + groups.join("-");
}

async function serverSecret(env) {
  const row = await env.DB.prepare("SELECT v FROM meta WHERE k='secret'").first();
  if (row) return row.v;
  const secret = crypto.randomUUID().replace(/-/g, "") + crypto.randomUUID().replace(/-/g, "");
  await env.DB.prepare("INSERT OR IGNORE INTO meta(k,v) VALUES('secret',?)").bind(secret).run();
  return secret;
}

async function issueToken(env, key, deviceId) {
  const day = Math.floor(Date.now() / 86400000);
  const secret = await serverSecret(env);
  const mac = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(key + "|" + deviceId + "|" + day + "|" + secret));
  return Array.from(new Uint8Array(mac)).map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 40);
}

async function verifyKey(env, key, deviceId) {
  key = String(key || "").trim().toUpperCase();
  deviceId = String(deviceId || "").trim();
  if (!KEY_FULL_RE.test(key) || !deviceId) {
    return { status: "invalid", reason: "bad request", token: null };
  }
  const now = Math.floor(Date.now() / 1000);
  const row = await env.DB.prepare("SELECT * FROM keys WHERE key=?").bind(key).first();
  if (!row) return { status: "invalid", reason: "unknown key", token: null };
  if (row.status === "locked") return { status: "locked", reason: "key locked", token: null };
  if (row.expires_at && row.expires_at < now) return { status: "expired", reason: "key expired", token: null };
  const known = await env.DB.prepare("SELECT 1 AS one FROM devices WHERE key=? AND device_id=?").bind(key, deviceId).first();
  if (!known) {
    const cnt = await env.DB.prepare("SELECT COUNT(*) AS c FROM devices WHERE key=?").bind(key).first();
    if (cnt.c >= row.max_devices) return { status: "limit", reason: "device limit reached", token: null };
    await env.DB.prepare("INSERT INTO devices(key, device_id, first_seen, last_seen) VALUES(?,?,?,?)")
      .bind(key, deviceId, now, now).run();
  } else {
    await env.DB.prepare("UPDATE devices SET last_seen=? WHERE key=? AND device_id=?").bind(now, key, deviceId).run();
  }
  return { status: "ok", reason: null, token: await issueToken(env, key, deviceId) };
}

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });
}

async function readBody(request) {
  try {
    return await request.json();
  } catch {
    return {};
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const path = url.pathname;
    await env.DB.exec(SCHEMA).catch(() => {});

    if (path === "/") {
      return jsonResponse({ service: "BRIAN VN license server", time: Math.floor(Date.now() / 1000) });
    }

    if (path === "/verify") {
      let key, deviceId;
      if (request.method === "POST") {
        const body = await readBody(request);
        key = body.key;
        deviceId = body.device_id;
      } else {
        key = url.searchParams.get("key");
        deviceId = url.searchParams.get("device_id");
      }
      return jsonResponse(await verifyKey(env, key, deviceId));
    }

    const authorized = request.headers.get("X-Admin-Token") === (env.ADMIN_TOKEN || "");
    if (!authorized) {
      return jsonResponse({ error: "unauthorized" }, 401);
    }

    if (path === "/admin") {
      return new Response(ADMIN_PAGE, {
        headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" },
      });
    }

    if (path === "/admin/keys" && request.method === "GET") {
      const rows = await env.DB.prepare(
        "SELECT k.key, k.created_at, k.expires_at, k.max_devices, k.status, k.note," +
        " (SELECT COUNT(*) FROM devices d WHERE d.key = k.key) AS devices" +
        " FROM keys k ORDER BY k.created_at DESC LIMIT 500"
      ).all();
      return jsonResponse({ keys: rows.results });
    }

    if (path === "/admin/keys" && request.method === "POST") {
      const body = await readBody(request);
      const count = Math.max(1, Math.min(parseInt(body.count, 10) || 1, 500));
      const maxDevices = Math.max(1, Math.min(parseInt(body.max_devices, 10) || 1, 100));
      const expiresDays = Math.max(0, parseInt(body.expires_days, 10) || 0);
      const now = Math.floor(Date.now() / 1000);
      const expiresAt = expiresDays > 0 ? now + expiresDays * 86400 : null;
      const note = String(body.note || "").slice(0, 200);
      const keys = [];
      while (keys.length < count) {
        const key = generateKey();
        const res = await env.DB.prepare(
          "INSERT OR IGNORE INTO keys(key, created_at, expires_at, max_devices, status, note)" +
          " VALUES(?,?,?,?,'active',?)"
        ).bind(key, now, expiresAt, maxDevices, note).run();
        if (res.meta.changes === 1) keys.push(key);
      }
      return jsonResponse({ keys });
    }

    if (path === "/admin/keys/status" && request.method === "POST") {
      const body = await readBody(request);
      const key = String(body.key || "").trim().toUpperCase();
      const status = body.status;
      if (status !== "active" && status !== "locked") {
        return jsonResponse({ error: "status must be active|locked" }, 400);
      }
      const res = await env.DB.prepare("UPDATE keys SET status=? WHERE key=?").bind(status, key).run();
      return jsonResponse({ updated: res.meta.changes });
    }

    if (path === "/admin/keys/expire" && request.method === "POST") {
      const body = await readBody(request);
      const key = String(body.key || "").trim().toUpperCase();
      const expiresAt = parseInt(body.expires_at, 10) || 0;
      const res = await env.DB.prepare("UPDATE keys SET expires_at=? WHERE key=?").bind(expiresAt > 0 ? expiresAt : null, key).run();
      return jsonResponse({ updated: res.meta.changes });
    }

    if (path === "/admin/devices" && request.method === "GET") {
      const key = url.searchParams.get("key") || "";
      const rows = await env.DB.prepare(
        "SELECT device_id, first_seen, last_seen FROM devices WHERE key=? ORDER BY last_seen DESC"
      ).bind(key).all();
      return jsonResponse({ devices: rows.results });
    }

    return jsonResponse({ error: "not found" }, 404);
  },
};

const ADMIN_PAGE = `<!doctype html>
<html lang="vi"><head><meta charset="utf-8">
<title>BRIAN VN — Quản trị key</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
 body{font-family:-apple-system,'Segoe UI',Roboto,sans-serif;margin:24px auto;max-width:900px;color:#1c1c1e;padding:0 16px}
 h1{font-size:20px}
 fieldset{border:1px solid #ddd;border-radius:10px;margin-bottom:16px;padding:12px}
 input,button{font-size:14px;padding:8px;border-radius:8px;border:1px solid #ccc}
 button{background:#0a84ff;color:#fff;border:0;cursor:pointer;margin-right:6px}
 button.sec{background:#8e8e93} button.red{background:#ff3b30}
 table{border-collapse:collapse;width:100%}
 td,th{border-bottom:1px solid #eee;padding:6px 8px;text-align:left;font-size:13px}
 #out{white-space:pre-wrap;font-family:monospace;font-size:12px;background:#f6f6f6;padding:10px;border-radius:8px;max-height:300px;overflow:auto}
 label{margin-right:8px}
</style></head><body>
<h1>BRIAN VN — Quản trị key (PAID)</h1>
<fieldset><legend>Admin token</legend>
 <input id="tok" size="44" placeholder="dán ADMIN_TOKEN">
 <button onclick="saveTok()">Lưu</button> <span id="tokState"></span>
</fieldset>
<fieldset><legend>Sinh key mới</legend>
 <label>Số lượng <input id="count" type="number" value="10" size="3" min="1" max="500"></label>
 <label>Thiết bị/key <input id="maxdev" type="number" value="1" size="2" min="1" max="100"></label>
 <label>Hạn ngày (0=vô hạn) <input id="days" type="number" value="0" size="3" min="0"></label>
 <label>Ghi chú <input id="note" size="16"></label>
 <button onclick="gen()">Sinh key</button>
</fieldset>
<fieldset><legend>Khóa / mở khóa</legend>
 <label>Key <input id="lockKey" size="26" placeholder="BRIAN-XXXX-XXXX-XXXX"></label>
 <button onclick="setStatus('locked')">Khóa</button>
 <button class="sec" onclick="setStatus('active')">Mở khóa</button>
 <label>Hạn mới (unix giây, 0=vô hạn) <input id="exp" size="12"></label>
 <button class="sec" onclick="setExp()">Đặt hạn</button>
</fieldset>
<fieldset><legend>Danh sách</legend>
 <button onclick="list()">Tải danh sách key</button>
 <button class="sec" onclick="showDevices()">Xem thiết bị của key</button>
</fieldset>
<pre id="out"></pre>
<script>
function tok(){ return document.getElementById('tok').value.trim(); }
function saveTok(){
  localStorage.setItem('adminTok', tok());
  document.getElementById('tokState').textContent = tok() ? 'OK' : 'trong';
}
function api(path, method, body, cb){
  fetch(path, {
    method: method,
    headers: {'Content-Type':'application/json','X-Admin-Token': tok()},
    body: body ? JSON.stringify(body) : undefined
  }).then(r => r.json()).then(cb).catch(e => {
    document.getElementById('out').textContent = 'Loi: ' + e;
  });
}
function gen(){
  api('/admin/keys','POST',{
    count: +document.getElementById('count').value,
    max_devices: +document.getElementById('maxdev').value,
    expires_days: +document.getElementById('days').value,
    note: document.getElementById('note').value
  }, r => {
    document.getElementById('out').textContent = (r.keys||[]).join('\n');
    list();
  });
}
function list(){
  api('/admin/keys','GET',null, r => {
    const rows = (r.keys||[]).map(k =>
      '<tr><td>'+k.key+'</td><td>'+k.status+'</td><td>'+k.max_devices+'</td><td>'+k.devices+'</td><td>'
      + (k.expires_at ? new Date(k.expires_at*1000).toLocaleDateString('vi') : 'vo han') +'</td><td>'
      + (k.note||'') +'</td></tr>');
    document.getElementById('out').innerHTML =
      '<table><tr><th>Key</th><th>Trang thai</th><th>Max may</th><th>Dang dung</th><th>Han</th><th>Ghi chu</th></tr>'
      + rows.join('') + '</table>';
  });
}
function setStatus(s){
  api('/admin/keys/status','POST',{key: document.getElementById('lockKey').value.trim().toUpperCase(), status: s},
    r => { list(); });
}
function setExp(){
  api('/admin/keys/expire','POST',{key: document.getElementById('lockKey').value.trim().toUpperCase(),
    expires_at: +document.getElementById('exp').value || 0},
    r => { list(); });
}
function showDevices(){
  const k = document.getElementById('lockKey').value.trim().toUpperCase();
  api('/admin/devices?key='+encodeURIComponent(k),'GET',null, r => {
    document.getElementById('out').textContent = (r.devices||[]).map(d =>
      d.device_id + '  lan dau: ' + new Date(d.first_seen*1000).toLocaleString('vi')
      + '  gan nhat: ' + new Date(d.last_seen*1000).toLocaleString('vi')).join('\n') || '(khong co)';
  });
}
(function(){
  const saved = localStorage.getItem('adminTok');
  if (saved) { document.getElementById('tok').value = saved;
    document.getElementById('tokState').textContent = 'OK'; }
})();
</script></body></html>`;