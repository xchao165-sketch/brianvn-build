# STATUS

## v1.0 — bản đầu (giao từ handoff PHANTOM)

**Đã có**
- App PHANTOM (SwiftUI, iOS 15, tiếng Việt, tối, mono) — 5 tab: Trạng thái / Patch / Tệp / Nhật ký / Chẩn đoán
- Lớp bọc 3 backend: 3105 (kernel), hotd0g (XPC), không-backend (container của chính app)
- Resolve container qua metadata plist (không cần entitlement) + fallback LSApplicationWorkspace
- Tìm `assetindexer.*` theo 4 đường dẫn chuẩn + quét sâu Documents
- Áp/khôi phục patch: ghi tại chỗ (pwrite+fsync), backup 1 lần, verify sha, chặn khi lệch kích thước
- Hứng stdout của vendor + log XPC của hotd0g vào tab Nhật ký
- Chẩn đoán từng bước + xuất .txt
- Sinh project bằng `tools/gen_pbxproj.py` (không phụ thuộc xcodegen)
- Workflow GitHub Actions build .ipa unsigned trên runner macOS
- 6 bundle patch nhúng trong Resources/Patches

**Chưa kiểm chứng**
- Chưa build (môi trường soạn không có macOS/Xcode). Lần build đầu = lần kiểm chứng thật.
- Chưa chạy trên máy thật → mọi kết quả backend vẫn là "chưa biết".

**Kết luận kỹ thuật đã chốt**
- 3105 bị `offsets_init()` chặn cứng ngoài `17.0 – 26.0.x` → iOS 27 không chạy được, không phải race thua.
- hotd0g fail ở `hd_connect` (chưa rõ nguyên nhân) — cần log máy thật, 5 giả thuyết trong BAOCAO.md mục 2.

**Đã loại trừ (đừng thử lại)**
- (chưa có)

**Bước tiếp**
1. Build trên Actions → cài → mở
2. Chẩn đoán → xuất log → gửi về
3. Chốt nguyên nhân hotd0g
4. Nếu cần 3105: kernelcache 24A5390f → bảng offset mới
