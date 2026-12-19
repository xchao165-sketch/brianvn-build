# PHANTOM AIM

App iOS patcher cho Free Fire (VN / TH / MAX) — không jailbreak. Giao diện tiếng Việt, tông tối, số dùng font mono.

Tên app: **PHANTOM** · bundle id `com.phantom.aim` · deployment target **iOS 15.0** · arm64.

---

## 1. App làm được gì

| Tab | Nội dung |
|---|---|
| **Trạng thái** | model / SoC / iOS / build; chọn game trong 3 target; bật chuỗi truy cập container; hiện đường dẫn container đã resolve, file bảng xương + kích thước, patch đang áp |
| **Patch** | 6 gói bundle nhúng sẵn; áp / khôi phục; hiện sha, kích thước, mức rủi ro; luôn giữ bản gốc trước khi ghi |
| **Tệp** | duyệt container (vào thư mục, size, ngày), nhập file từ Files, ghi đè, xoá, nhảy thẳng tới `assetindexer.*` |
| **Nhật ký** | log từng bước, log thô của vendor (kể cả `printf` của kernel exploit và log XPC của hotd0g), xuất ra .txt |
| **Chẩn đoán** | chạy lần lượt từng bước backend, in kết quả thô (JSON) từng bước, xuất báo cáo .txt |

Không mạng, không telemetry, không license, không crash khi chưa resolve được container.

## 2. Kiến trúc

```
PHANTOM/
  App/        PHANTOMAimApp, RootView (thanh tab tự vẽ)
  Core/       Theme, LogStore, AppModel, DeviceInfo, GameTarget,
              ContainerLocator, PatchCatalog, PatchEngine, FileBrowser
  Backend/    BackendTypes, KernelBackend (3105), HotdogBackend (hotd0g),
              BackendCoordinator (thử theo thứ tự, log từng bước)
  Bridge/     PTAppQuery (LSApplicationWorkspace), PTStdoutCapture (hứng printf),
              PTFileOps (pwrite tại chỗ + fsync), PTBridgeHost (callback log C)
  Vendor/     threefive/  ← 3105 của YangJiiii (GPL-3.0), giữ nguyên
              hotd0g/     ← Hotd0gShim của lostfnm (GPLv3), giữ nguyên
  Resources/  Patches/*.dat — 6 bundle 46.192 B
  Support/    Info.plist, PHANTOM-Bridging-Header.h
```

**Nguyên tắc:** code vendor **không sửa một dòng**. Toàn bộ phần mới nằm ngoài: `KernelBackend` / `HotdogBackend` chỉ gọi API vendor, bắt mã trả về, log, rồi quyết định.

### Chuỗi 3105 (đường chính)

```
kexploit_opa334()            → kernel read/write (race socket inpcb)
proc_self()                  → địa chỉ proc của chính app
sandbox_escape(proc)         → gỡ sandbox label
sandbox_access_is_active()   → kiểm chứng
MCMActivateContainerPath(2, bundleID, false, &err)  → container path + lease
bad_query(path, true, nil, false)                   → sandbox extension cho path
FileManager / pwrite         → đọc ghi bình thường
```

### Chuỗi hotd0g (dự phòng)

```
hd_connect()   → NSXPCConnection tới com.apple.siri.VoiceShortcuts.xpc
hd_grant(p)    → bookmark → resolveBookmarkData → FPSandboxingURLWrapper.scope
               → sandbox_extension_consume
hd_grant("/private/var/mobile/Containers/Data/Application")
               → mở cây container, đọc metadata để map bundleID → UUID
```

`hd_photos_grant` (PhotosFileProvider + traversal) và `hd_fid_grant` (LocalStorage `fid=<inode>`) là hai đường thay thế, app thử sau khi `hd_grant` trượt.

### Vì sao không cần entitlement để tìm container

Mỗi data container có `.com.apple.mobile_container_manager.metadata.plist` với khoá
`MCMMetadataIdentifier` = bundle id. `ContainerLocator` quét thư mục
`/private/var/mobile/Containers/Data/Application/*`, đọc plist đó và khớp bundle id —
không cần `dataContainerURL` của LSApplicationWorkspace (API này cần entitlement).

## 3. Patch

| file | tên | thay đổi |
|---|---|---|
| `aim_ctrl.dat` | CONTROL | không đổi (đối chứng) |
| `aim_drag.dat` | AIM DRAG | vùng hút +100% |
| `aim_head.dat` | AIM HEAD | điểm hút lên 0.40 m |
| `aim_body.dat` | AIM BODY | 48 xương +15% |
| `head_max.dat` | HEAD MAX | xương đầu +60% |
| `aim_neck.dat` | AIM NECK | xương cổ +60% |

Tất cả 46.192 B — đúng bằng `assetindexer.*` của FF VN. Ghi **tại chỗ** (`pwrite` + `fsync`,
giữ inode, không đổi độ dài), nên không phá cache của game.

Trước khi ghi, `PatchEngine` chép bản gốc vào `Documents/PHANTOM/Backups/<bundleID>/`
(khoá theo sha) và ghi manifest `applied.json`. Khôi phục = ghi lại đúng bản gốc + kiểm tra sha.
Kích thước lệch → **từ chối áp** (bản game khác), không đoán.

FF TH / FF MAX: chưa có bundle gốc trong tay → danh sách patch để trống và báo "thiếu dữ liệu",
không nhét bundle của bản khác.

## 4. Build

### Có Mac
```bash
./build-ipa.sh          # -> PHANTOM-Aim.ipa (unsigned)
```

### Không có Mac
Đẩy repo lên GitHub → Actions chạy `build-ipa` trên runner macOS → tải artifact
`PHANTOM-Aim-ipa`. Chi tiết trong `BUILD.md`.

### Cài lên máy
1. Tải `PHANTOM-Aim.ipa`
2. Sideloadly (Windows) / AltStore / TrollStore → ký bằng Apple ID free
3. Trên máy: Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị → tin tưởng chứng chỉ dev
4. Mở app → tab **Trạng thái** → **Kích hoạt truy cập**

Free Apple ID ký được 7 ngày, tối đa 3 app.

## 5. Lần chạy đầu nên làm gì

1. **Trạng thái** → xem model / iOS / build có đúng máy test không
2. **Chẩn đoán** → bật "Ép chạy exploit" nếu muốn thử 3105 ngoài phạm vi offset → **Chạy toàn bộ**
3. **Xuất báo cáo chẩn đoán** → gửi file .txt về (đây là dữ liệu để chốt nguyên nhân)
4. Nếu container mở được → **Patch** → chọn `CONTROL` trước (đối chứng: chứng minh đường ghi sống)
5. `CONTROL` OK → thử `AIM DRAG`

## 6. Trạng thái & giới hạn đã biết

- **Chưa build thử trong môi trường soạn code này** (không có macOS/Xcode). Code đã được rà kiểu,
  API đều ≤ iOS 15, nhưng lần build đầu trên runner macOS mới là lần kiểm chứng thật.
- **3105 không chạy trên iOS 27**: `offsets_init()` trong vendor chốt cứng `>=17.0 && <26.1`,
  không có bảng offset cho 27.x. App phát hiện và bỏ qua (không gọi → không longjmp vô ích).
  Muốn chạy phải bổ sung bảng offset — xem `BAOCAO.md` mục 2.
- **hotd0g trả `ok=false` trên máy test** (24A5390f) — nguyên nhân chưa chốt, cần log từ máy.
  Xem `BAOCAO.md` mục 3 để biết log nào phân biệt giả thuyết nào.
- Chưa có AppIcon (thả `AppIcon-1024.png` vào asset catalog nếu muốn).
- Patch chỉ tác động phía client (bảng xương hiển thị/aim). Damage, vị trí, đạn vẫn do server quyết.
  Dùng patch là vi phạm ToS của game → rủi ro khoá tài khoản là của bạn.

## 7. Giấy phép

Code vendor là **GPL-3.0** (3105 — YangJiiii; hotd0g — Simon Münch/lostfnm). Bản build
phát tán ra ngoài kèm theo GPL-3.0 → phải công khai source tương ứng.
Xem `THIRD_PARTY_NOTICES.md` và hai file LICENSE trong `PHANTOM/Vendor/`.
