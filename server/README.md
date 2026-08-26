# BRIAN VN — License & Trial servers

| File | Vai trò |
|---|---|
| `server.py` | Bản tham chiếu Python (chạy local, đã test 13/13). Giao thức: `/verify`, `/admin/*`, `/manifest.json` |
| `worker-paid.js` | **Server PAID** trên Cloudflare Worker (dán vào dashboard) — verify key + admin sinh key |
| `worker-trial.js` | **Server TRIAL** ("bản sao") — cờ mở/đóng trial + manifest + admin MỞ/ĐÓNG |
| `test_server.py` | Test Python cho server.py (`python -m unittest test_server`) |
| `test_workers.mjs` | Test Node cho 2 Worker (`node --test test_workers.mjs`) |
| `admin_page.html` | Trang quản trị của server.py |
| `manifest.json` | Game-patch feature manifest (bản tham chiếu) |
| `DEPLOY.md` | Hướng dẫn deploy Cloudflare miễn phí từng bước + cách vận hành trial |

## Cách dùng nhanh

- **Local thử nghiệm:** `python server.py` → `http://localhost:8080`
- **Production miễn phí:** làm theo `DEPLOY.md` (Cloudflare Workers + D1, 0đ)
- **Sinh key:** mở `/admin` của paid server, dán `ADMIN_TOKEN`, bấm "Sinh key"
- **Mở/đóng trial:** mở `/admin` của trial server → bấm "MỞ TRIAL NGAY" / "ĐÓNG TRIAL NGAY" hoặc "MỞ và tự đóng sau N giờ"

## Giao thức (đã thống nhất với app)

`POST /verify` body `{"key":"BRIAN-XXXX-XXXX-XXXX","device_id":"..."}` →
`{"status":"ok"|"invalid"|"locked"|"expired"|"limit","reason":...,"token":...}`

`GET /trial/status` → `{"open":bool,"until":unix|null,"message":string|null}`

Key format: `BRIAN-XXXX-XXXX-XXXX` (khôi phục từ binary gốc).

## Khóa học

Bản paid chỉ gọi server lúc kích hoạt key mới (key được lưu Keychain sau thành công).
Bản trial gọi `/trial/status` mỗi lần mở app.