// BRIAN VN — TRIAL server (Cloudflare Worker, free plan)
//
// "Bản sao" dành cho bản app Free Trial: chỉ có cờ mở/đóng trial + manifest.
// Paste vào Cloudflare dashboard: Workers & Pages -> Create Worker -> paste -> Deploy.
// Tạo D1 database riêng, bind là "DB", set env var ADMIN_TOKEN.
// Xem DEPLOY.md.
//
// Endpoints:
//   GET  /trial/status   công khai: {"open","until","message"}
//   GET  /manifest.json  công khai: game-patch feature manifest
//   GET  /admin          trang quản trị (header X-Admin-Token)
//   GET  /admin/trial    trạng thái hiện tại (auth)
//   POST /admin/trial    {"open": bool, "until": unix giây hoặc 0} (auth)

const SCHEMA = `
CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);
`;

const CLOSED_MESSAGE =
  "Trial hiện đã đóng. Hãy mua key để sử dụng BRIAN VN trọn vẹn, không bị giới hạn bởi khung giờ trial.";

const MANIFEST = {
  revision: 1,
  features: [
    { "id": "Aim.Body.Free.Fire.3105", "file": "aim_body_ff.bin", "title": "Aim vào phần thân", "detail": "Free Fire TH", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Body.Free.Fire.Max.3105", "file": "aim_body_ffm.bin", "title": "Aim vào phần thân", "detail": "Free Fire Max", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Chest.Free.Fire.3105", "file": "aim_chest_ff.bin", "title": "Aim ưu tiên vùng ngực", "detail": "Free Fire TH", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Chest.Free.Fire.Max.3105", "file": "aim_chest_ffm.bin", "title": "Aim ưu tiên vùng ngực", "detail": "Free Fire Max", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Neck.Free.Fire.3105", "file": "aim_neck_ff.bin", "title": "Aim ưu tiên vùng cổ", "detail": "Free Fire TH", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Drag.Free.Fire.3105", "file": "aim_drag_ff.bin", "title": "Aim Drag", "detail": "Free Fire TH", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Drag.Free.Fire.Max.3105", "file": "aim_drag_ffm.bin", "title": "Aim Drag", "detail": "Free Fire Max", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Magic.Free.Fire.3105", "file": "aim_magic_ff.bin", "title": "Proxy Magic", "detail": "Free Fire TH", "icon": "sparkles", "enabled": true },
    { "id": "Aim.Magic.FFMax.3105", "file": "aim_magic_ffm.bin", "title": "Proxy Magic", "detail": "Free Fire Max", "icon": "sparkles", "enabled": true },
    { "id": "Mod.Alock.Free.Fire.3105", "file": "mod_alock_ff.bin", "title": "Mod nhân vật Alock cho Free Fire TH", "detail": "MOD", "icon": "wand.and.stars", "enabled": true },
    { "id": "Mod.Alock.Free.Fire.Max.3105", "file": "mod_alock_ffm.bin", "title": "Mod nhân vật Alock cho Free Fire Max", "detail": "MOD", "icon": "wand.and.stars", "enabled": true },
    { "id": "Mod.Ig.Free.Fire.3105", "file": "mod_ig_ff.bin", "title": "Mod Ignis cho Free Fire TH", "detail": "MOD", "icon": "wand.and.stars", "enabled": true },
    { "id": "Mod.Ig.Free.Fire.Max.3105", "file": "mod_ig_ffm.bin", "title": "Mod Ignis cho Free Fire Max", "detail": "MOD", "icon": "wand.and.stars", "enabled": true },
    { "id": "Mod.Dimitri.Free.Free.Max.3105", "file": "mod_dimitri_ffm.bin", "title": "Mod Dimitri cho Free Fire Max", "detail": "MOD", "icon": "wand.and.stars", "enabled": true },
    { "id": "D.nh.V.D.Free.Fire.3105", "file": "danhdau_ff.bin", "title": "Đánh dấu vị trí", "detail": "Free Fire TH", "icon": "location", "enabled": true },
    { "id": "D.nh.V.D.Free.Fire.Max.3105", "file": "danhdau_ffm.bin", "title": "Đánh dấu vị trí", "detail": "Free Fire Max", "icon": "location", "enabled": true },
    { "id": "D.nh.V.Nhan.V.t.Free.Fire.3105", "file": "nhanvat_ff.bin", "title": "Hiển thị vị trí nhân vật trong trận", "detail": "Free Fire TH", "icon": "person.crop.square", "enabled": true },
    { "id": "Aim.C.Free.Fire.Max.3105", "file": "aim_c_ffm.bin", "title": "Aim C", "detail": "Free Fire Max", "icon": "sparkles", "enabled": true }
  ]
};

async function getMeta(env, key) {
  const row = await env.DB.prepare("SELECT v FROM meta WHERE k=?").bind(key).first();
  return row ? row.v : null;
}

async function setMeta(env, key, value) {
  await env.DB.prepare("INSERT OR REPLACE INTO meta(k,v) VALUES(?,?)").bind(key, String(value)).run();
}

async function trialStatus(env) {
  const now = Math.floor(Date.now() / 1000);
  const open = (await getMeta(env, "trial_open")) === "1";
  const untilRaw = await getMeta(env, "trial_until");
  const until = untilRaw ? parseInt(untilRaw, 10) : null;
  const effective = open && (until === null || now < until);
  if (open && until !== null && now >= until) {
    await setMeta(env, "trial_open", "0");
  }
  return { open: effective, until, message: effective ? null : CLOSED_MESSAGE };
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
      return jsonResponse({ service: "BRIAN VN trial server", time: Math.floor(Date.now() / 1000) });
    }

    if (path === "/trial/status") {
      return jsonResponse(await trialStatus(env));
    }

    if (path === "/manifest.json") {
      return new Response(JSON.stringify(MANIFEST), {
        headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
      });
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

    if (path === "/admin/trial" && request.method === "GET") {
      const state = await trialStatus(env);
      return jsonResponse({ ...state, rawOpen: (await getMeta(env, "trial_open")) === "1" });
    }

    if (path === "/admin/trial" && request.method === "POST") {
      const body = await readBody(request);
      const until = parseInt(body.until, 10) || 0;
      await setMeta(env, "trial_open", body.open ? "1" : "0");
      if (until > 0) await setMeta(env, "trial_until", String(until));
      return jsonResponse(await trialStatus(env));
    }

    return jsonResponse({ error: "not found" }, 404);
  },
};

const ADMIN_PAGE = `<!doctype html>
<html lang="vi"><head><meta charset="utf-8">
<title>BRIAN VN — Quản trị TRIAL</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
 body{font-family:-apple-system,'Segoe UI',Roboto,sans-serif;margin:24px auto;max-width:640px;color:#1c1c1e;padding:0 16px}
 h1{font-size:20px}
 fieldset{border:1px solid #ddd;border-radius:10px;margin-bottom:16px;padding:12px}
 input,button{font-size:14px;padding:8px;border-radius:8px;border:1px solid #ccc}
 button{background:#0a84ff;color:#fff;border:0;cursor:pointer;margin-right:6px;font-size:16px}
 button.open{background:#34c759} button.close{background:#ff3b30}
 .state{font-size:18px;font-weight:700;padding:10px 14px;border-radius:10px;margin-bottom:10px}
 .state.on{background:#d8f5e0;color:#1a6b2e} .state.off{background:#ffe0de;color:#8f1c12}
 #out{white-space:pre-wrap;font-family:monospace;font-size:13px;background:#f6f6f6;padding:10px;border-radius:8px}
</style></head><body>
<h1>BRIAN VN — Quản trị TRIAL (MỞ / ĐÓNG)</h1>
<fieldset><legend>Admin token</legend>
 <input id="tok" size="44" placeholder="dán ADMIN_TOKEN">
 <button onclick="saveTok()">Lưu</button> <span id="tokState"></span>
</fieldset>
<div id="state" class="state off">Đang tải...</div>
<fieldset>
 <button class="open" onclick="setTrial(true)">MỞ TRIAL NGAY</button>
 <button class="close" onclick="setTrial(false)">ĐÓNG TRIAL NGAY</button>
</fieldset>
<fieldset><legend>Tự động đóng lúc</legend>
 <label>Tự đóng sau (giờ) <input id="hours" type="number" value="2" size="3" min="0"></label>
 <button class="sec" onclick="openWithTimeout()">MỞ và tự đóng sau N giờ</button>
 <p id="untilText" style="font-size:13px;color:#555"></p>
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
function refresh(){
  api('/admin/trial','GET',null, r => {
    const st = document.getElementById('state');
    st.className = 'state ' + (r.open ? 'on' : 'off');
    st.textContent = r.open ? 'TRIAL DANG MO — nguoi dung dang dung free' : 'TRIAL DANG DONG';
    document.getElementById('untilText').textContent =
      r.until ? 'Tu dong dong luc: ' + new Date(r.until*1000).toLocaleString('vi') : 'Khong co gio tu dong dong';
  });
}
function setTrial(open){
  api('/admin/trial','POST',{open: open, until: 0}, refresh);
}
function openWithTimeout(){
  const h = Math.max(0, +document.getElementById('hours').value || 0);
  const until = Math.floor(Date.now()/1000) + h*3600;
  api('/admin/trial','POST',{open: true, until: until}, refresh);
}
saveTok();
refresh();
</script></body></html>`;