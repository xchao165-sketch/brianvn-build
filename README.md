# PHANTOM Aim (toggle app)

App iOS tự bật/tắt patch aim cho Free Fire VN, không cần 3105.

- Truy cập container: [lostfnm/hotd0g](https://github.com/lostfnm/hotd0g) (GPLv3, `Hotd0gShim.m`)
- Mục tiêu: `com.garena.ffvn` → `Documents/contentcache/Compulsory/ios/gameassetbundles/avatar/assetindexer.dPZCmLmuumo4oaLW5H6oNbHz1EI~3D`
- 6 biến thể nhúng sẵn; chọn 1 rồi bấm Áp dụng (bundle là bảng xương, không cộng dồn)
- Bấm "Khôi phục gốc" để trả lại bundle gốc (đã sao lưu trong Documents lần đầu)

## Build bằng GitHub Actions

1. Push repo này lên GitHub (public hoặc private đều được)
2. Tab **Actions** → chạy workflow `build-ipa`
3. Tải artifact `PHANTOM-Aim-ipa` → được `PHANTOM-Aim.ipa`
4. Ký và cài bằng Sideloadly / AltStore / ESign (Apple ID free cũng được)

## Chạy trên máy

Mở app → cấp quyền → chọn biến thể → **Áp dụng** → tắt hẳn FF → mở lại → Training.

iOS hỗ trợ: 15.0 – 27.3 RC (theo hotd0g). Keychain/TCC không bị đụng.
