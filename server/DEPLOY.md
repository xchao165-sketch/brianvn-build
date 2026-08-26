# Deploy BRIAN VN servers lên Cloudflare (MIỄN PHÍ, không cần VPS/card)

Tổng cộng **2 Worker** = 2 "bản sao" tách biệt, mỗi cái 1 database D1:

| Worker | URL | Dùng cho | File code |
|---|---|---|---|
| **paid** | `...-paid.workers.dev` | App BRIAN VN bản trả phí (nhập key) | `worker-paid.js` |
| **trial** | `...-trial.workers.dev` | App BRIAN VN bản Free Trial | `worker-trial.js` |

Sau khi deploy, đổi 2 URL trong source rồi build lại IPA (xem cuối trang).

---

## Lần đầu: tạo tài khoản Cloudflare

1. Vào https://dash.cloudflare.com/sign-up → đăng ký bằng email (không cần thẻ; nếu hệ thống có hỏi thẻ thì tài khoản vẫn dùng được cho Workers miễn phí — hoặc báo tôi để đổi hướng).
2. Đăng nhập dashboard.

## Deploy Worker PAID

3. Menu trái → **Workers & Pages** → **Create** → **Create Worker** → đặt tên `brianvn-paid` → **Deploy** → **Edit code**.
4. Xóa hết code mẫu, **dán toàn bộ nội dung file `worker-paid.js`** vào → **Deploy**.
5. Tạo database: **Workers & Pages** → tab **D1** → **Create database** → tên `brianvn-paid-db` → **Create**.
6. Gắn database: vào Worker `brianvn-paid` → **Settings** → **Bindings** → **Add** → **D1 database** → Variable name gõ đúng `DB` → chọn `brianvn-paid-db` → **Save**.
7. Đặt mật khẩu admin: **Settings** → **Variables** → **Add** → tên `ADMIN_TOKEN`, giá trị = mật khẩu bạn tự đặt (vd `matkhau-bimat-cua-toi`) → **Save** (Deploy).
8. Ghi lại URL: trang Worker hiện URL `https://brianvn-paid.<tên-tài-khoản>.workers.dev`.

## Deploy Worker TRIAL

9. Lặp lại bước 3-8 với tên `brianvn-trial`:
   - Code: file **`worker-trial.js`**
   - D1: tên `brianvn-trial-db` (bind cũng tên `DB`)
   - ADMIN_TOKEN: **đặt mật khẩu khác** hoặc cùng (tùy bạn)
   - URL trial: `https://brianvn-trial.<tên-tài-khoản>.workers.dev`

## Kiểm tra

- Mở `https://brianvn-paid...workers.dev/` → thấy `{"service":"BRIAN VN license server",...}`
- Mở `https://brianvn-trial...workers.dev/trial/status` → thấy `{"open":false,...}` (mặc định ĐÓNG)
- Quản trị: mở `https://brianvn-trial...workers.dev/admin` → dán ADMIN_TOKEN → bấm **MỞ TRIAL NGAY** → reload `/trial/status` thấy `"open":true`

## Cách vận hành trial (đúng chiến lược marketing)

- **Mở trial:** vào `/admin` của trial Worker → bấm **MỞ TRIAL NGAY**, hoặc **MỞ và tự đóng sau N giờ** (vd 2 giờ = khung giờ trải nghiệm).
- **Đóng trial:** bấm **ĐÓNG TRIAL NGAY** → người dùng bản trial thấy "Trial đã đóng — mua key để dùng trọn vẹn" kèm Telegram/Zalo.
- Trial bật/tắt **không ảnh hưởng** bản paid (2 Worker riêng biệt).
- Mỗi khi mở campaign: mở `/admin` → bấm nút. Hết campaign: bấm ĐÓNG. Hết.

## Đổi URL trong app và build lại IPA

1. Mở `source/ThreeOneOSFive/helpers/LicenseManager.swift` → `LicenseConfig.serverBaseURL` → đổi `https://example.com` thành URL **paid**.
2. Mở `source/ThreeOneOSFive/helpers/TrialGate.swift` → `TrialConfig.serverBaseURL` → đổi thành URL **trial**.
3. Push lên GitHub → chạy workflow **Build IPA** → 2 bản: `BRIANVN-signed.ipa` (trả phí) + `BRIANVN-trial-signed.ipa` (trial).

## Máy tính của bạn (tùy chọn)

`server.py` giữ nguyên làm bản chạy thử tại chỗ (không cần internet):
`python server.py` → `http://localhost:8080` (paid). Test: `python -m unittest test_server`.

## Nguồn tham khảo

- Workers free: 100.000 request/ngày — https://developers.cloudflare.com/workers/platform/limits/
- D1 free: 5 triệu đọc + 100.000 ghi/ngày, 5GB — https://developers.cloudflare.com/d1/platform/pricing/