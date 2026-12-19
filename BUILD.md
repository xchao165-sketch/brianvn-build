# Build không cần Mac

Máy bạn là Windows, không có Xcode. Có hai đường.

---

## Đường A — GitHub Actions (khuyến nghị, miễn phí)

Runner `macos-15` của GitHub có Xcode sẵn, build ra `.ipa` unsigned.

### 1. Tạo repo
- github.com → **New repository** → private cũng được
- Đẩy toàn bộ thư mục này lên (không cần `.git` có sẵn)

Bằng GitHub Desktop: *Add local repository* → chọn thư mục → *Publish repository*.

### 2. Chạy build
- Vào repo → tab **Actions** → workflow **build-ipa** → **Run workflow**
- Hoặc chỉ cần push (workflow tự chạy)
- Khoảng 4–8 phút

### 3. Lấy file
- Vào lần chạy đã xong → mục **Artifacts** → tải `PHANTOM-Aim-ipa` (file .zip)
- Giải nén được `PHANTOM-Aim.ipa`

### 4. Nếu build lỗi
- Artifact `build-log` có log đầy đủ
- Lỗi thường gặp:
  - `Multiple commands produce` → trùng tên file resource; báo lại để sửa generator
  - `Cannot find 'xxx' in scope` → thiếu file trong project; chạy `python3 tools/gen_pbxproj.py` rồi commit lại `project.pbxproj`
  - `Signing for "PHANTOM" requires a development team` → workflow đã tắt ký (`CODE_SIGNING_ALLOWED=NO`); nếu vẫn gặp, kiểm tra đã dùng đúng workflow chưa

---

## Đường B — Mac thuê theo giờ

MacinCloud / MacStadium / Scaleway Mac mini. Trên máy Mac đó:

```bash
./build-ipa.sh
```

Xong lấy `PHANTOM-Aim.ipa`. Tốn khoảng 1 giờ thuê cho lần đầu.

---

## Ký & cài lên iPhone

`.ipa` này **chưa ký** — cài thẳng sẽ báo lỗi. Cần ký bằng Apple ID:

### Sideloadly (Windows, dễ nhất)
1. Tải sideloadly.io → cài
2. Cắm iPhone, mở Sideloadly
3. Kéo `PHANTOM-Aim.ipa` vào, nhập Apple ID
4. **Start** → nhập mật khẩu app-specific (tạo tại appleid.apple.com)
5. Trên iPhone: Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị → tin tưởng profile
6. Mở app

### AltStore
Cài AltServer trên Windows → cài AltStore lên iPhone → mở AltStore → My Apps → + → chọn .ipa.

### Lưu ý
- Apple ID free: **7 ngày** hết hạn, tối đa **3 app** cùng lúc
- Apple Developer 99 USD/năm: 1 năm
- TrollStore (nếu máy trong khoảng hỗ trợ): cài vĩnh viễn, không cần ký lại

---

## Khi app chạy rồi

1. Tab **Chẩn đoán** → **Chạy toàn bộ**
2. **Xuất báo cáo chẩn đoán** → gửi file `.txt` về
3. Đọc kết quả:
   - `kexploit_opa334()` âm → kernel không chạy (bình thường trên iOS 27)
   - `hd_connect()` fail + `CONTROL ... NO REPLY` → XPC không trả lời
   - `hd_connect()` fail + `!! INVALIDATED` → bị chặn kết nối (entitlement / service đổi tên)
   - `hd_grant` fail ở `stage=lstat` → chưa có quyền đọc path đó (UNTESTED, không phải bị từ chối)

## Cập nhật app sau này

Sửa code → push → Actions build lại → cài đè. Manifest backup nằm trong
`Documents/PHANTOM/applied.json` của app cũ; cài đè qua Sideloadly thường **giữ** dữ liệu,
nhưng nên **Khôi phục bản gốc** trước khi cài bản mới để tránh kẹt patch cũ.
