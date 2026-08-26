# BRIAN VN — Source Reconstruction Workspace

Reconstruction of the "BRIAN VN" iOS app (bundle `com.apple.mobile.brian.vn`,
v1.1.1 build 7) recovered from
`C:\Users\WELCOME\Desktop\app\IPA_BRIAN_V1.3.ipa`.

## Layout

```
BRIANVN-recovery/
├── source/                 # RECONSTRUCTED PROJECT — the deliverable
│   ├── ThreeOneOSFive.xcodeproj
│   ├── ThreeOneOSFive/     # app sources (upstream 1.1.1 + fork modules)
│   ├── .github/workflows/build-ipa.yml
│   └── (README, LICENSE, THIRD_PARTY_NOTICES from upstream, GPL-3.0)
├── upstream/               # pristine clone of YangJiiii/3105 @ f1b8104 (reference)
├── ipa/                    # extracted IPA (Payload/BRIANVN.app)
├── artifacts/              # all forensic outputs (strings diff, inventories, icons)
├── tools/                  # Python toolchain (tests in test_tools.py)
├── research-findings.md    # evidence report (every claim cited)
└── README-reconstruction.md  # this file
```

## Provenance

The IPA is a **branded fork of the GPL-3.0 project
[YangJiiii/3105](https://github.com/YangJiiii/3105)** at commit `f1b8104`
("fix: 1.1.1 hotfix", v1.1.1 build 7 — the same version as the IPA). This
workspace re-applies the fork's changes on top of that exact commit.

| Piece | Source | Fidelity |
|---|---|---|
| Entire 3105 feature set (browser, patches, cleaner, wallpapers, exploit, kexploit) | upstream commit f1b8104 | verbatim |
| Localizations (en/vi/zh-Hans, 500 keys) | decoded from the IPA | verbatim |
| Branding (bundle id, display name, welcome copy, icon, log lines, keychain services) | recovered from the IPA | verbatim |
| License gate (`LicenseManager`, `LicenseGateView`) | reconstructed from binary metadata + strings | approximate |
| Game patch layer (`FFM/FFTH` controllers, `GamePatchView`, `GameSelectionView`) | reconstructed from binary metadata + strings | approximate |
| Assets.car internal images (918 renditions) | not extracted | missing (needs macOS tooling) |

## Recovered facts (evidence in artifacts/)

- **License gate**: keychain service `com.apple.mobile.brian.vn.license`,
  key format `BRIAN-XXXX-XXXX-XXXX`, verification enum `code/ok/error`,
  fields `deviceID/token/isLicensed/isVerifying/message`, server states
  invalid/rejected/locked/expired/device-limit with the exact Vietnamese
  messages from the binary.
- **Game patches**: bundle IDs `com.dts.freefireth` / `com.dts.freefiremax`,
  all bundled patch package IDs (`Aim.Body.Free.Fire.3105`, `Mod.Alock...`,
  `D.nh.V.D...`, `Mod.Ig...`, `Mod.Dimitri...`, …), UserDefaults keys
  (`ffm/ffth.bundledPatchIDs.v1`, `remote.patch.featureManifest.v1`), the
  feature enum, and hardcoded UI strings.
- **Branding**: bundle id `com.apple.mobile.brian.vn`, display name
  `BRIAN VN`, `host bundle identifier is not com.apple.mobile.brian.vn`
  (mcm_bridge check), keychain `com.apple.mobile.brian.vn.patch-keys`,
  launch log `app: BRIAN VN launching`, community name `Cộng Đồng BRIAN`,
  `NSAllowsArbitraryLoads`, and the 4 localized string changes (About /
  Welcome / developer credit) + added `patch.remote_file_hint`.

## Known gaps

1. **Assets.car internal images** — the fork's catalog holds 918 renditions
   in Apple's proprietary CoreUI format; no Windows tool parses it. On macOS
   use AssetCatalogTinkerer / acextract. App icons were recovered from the
   loose bundle PNGs (`artifacts/AppIcon*_decoded.png`).
2. **License server URL** — not stored in the binary. Set
   `LicenseConfig.serverBaseURL` (source/ThreeOneOSFive/helpers/LicenseManager.swift).
3. **Remote feature manifest URL** — not stored in the binary. Set
   `GamePatchConfig.manifestURL` (source/ThreeOneOSFive/helpers/GamePatchModels.swift).
4. Original patch payloads are delivered by the remote manifest at runtime —
   they were never in the IPA.

## Building (Windows → IPA via GitHub Actions)

1. Push **the contents of `source/`** as the repository root (the workflow lives
   at `source/.github/workflows/build-ipa.yml`, and GitHub only scans
   `.github/workflows` at the repo root).
2. Run the **Build IPA** workflow (macOS runner).
3. Artifacts (2 bản, chạy song song):
   - `BRIANVN-signed` / `BRIANVN-unsigned` — bản **trả phí** (cổng LicenseGate)
   - `BRIANVN-trial-signed` / `BRIANVN-trial-unsigned` — bản **Free Trial**
     (compile flag `TRIAL`, cổng TrialGate — không cần key)
4. Add secrets `ENTERPRISE_CERT_P12_BASE64`, `ENTERPRISE_CERT_PASSWORD`,
   `ENTERPRISE_PROVISIONING_PROFILE_BASE64` to get signed IPAs (device
   features require enterprise signing — SideStore/AltStore/3uTools are
   unsupported per the app itself).

## Free Trial (2 chế độ, marketing)

- **Bản trả phí** (PAID): người dùng phải có key, xác thực qua
  `LicenseConfig.serverBaseURL` (server paid) — không phụ thuộc trial.
- **Bản Trial** (TRIAL): không cần key; mỗi lần mở app hỏi
  `TrialConfig.serverBaseURL` (server trial) xem cờ mở/đóng.
  - Server mở → dùng free đầy đủ tính năng (như paid).
  - Server đóng → màn hình "Trial đã đóng — mua key để dùng trọn vẹn"
    kèm Telegram/Zalo.
- Cả 2 server triển khai **miễn phí trên Cloudflare Workers + D1** (2 Worker
  riêng = 2 URL, không cần VPS/card/PC). Chi tiết: `server/DEPLOY.md`.
- Vận hành: mở `/admin` của trial server → "MỞ TRIAL NGAY" / "ĐÓNG TRIAL NGAY"
  hoặc "MỞ và tự đóng sau N giờ". Bản paid không bị ảnh hưởng.
- Lưu ý: 2 bản dùng chung bundle id (bắt buộc cho exploit MHA-C2) → không cài
  song song trên cùng máy; cài bản này sẽ thay bản kia.

## Test build (NOKEY) — cài lên điện thoại của bạn để kiểm tra

Bản test riêng cho chủ nhân app: **không có cổng key, không gọi server trial,
vào thẳng app**. Chỉ bỏ lớp gate — **không đụng gì đến 10 chức năng gốc**
(cùng `ContentView`/helpers/exploit với bản paid, chọn bằng cờ build `NOKEY`).

- Build: workflow **Build IPA** → artifact `BRIANVN-nokey-signed.ipa`
  (hoặc `-unsigned`).
- Cài lên máy: cần ký enterprise (secrets) — hoặc máy jailbreak thì cài bản
  unsigned trực tiếp (bundle id `com.apple.mobile.brian.vn` giữ nguyên; không
  đổi được id vì exploit MHA-C2 đòi đúng id này).

### Checklist 10 chức năng (test trên điện thoại)

| # | Chức năng | Cách kiểm tra | Kết quả mong đợi |
|---|---|---|---|
| 1 | Kernel exploit | Home → Chạy Kernel Exploit | "Đã hoạt động" / "sandbox access verified" |
| 2 | App Data Browser | Tab Tệp → Apps | Danh sách app + container liệt kê được |
| 3 | File operations | Mở 1 container → copy/move/rename/ZIP | Thao tác thành công, báo đúng |
| 4 | Tạo patch | Tab Patch → Tạo patch → chọn bundle/file | Tạo được dự án |
| 5 | Áp/khôi phục patch | Áp dụng → ghi file → Restore | Backup + ghi + rollback đúng |
| 6 | Cleaner | Tab Dọn dẹp → Quét | Liệt kê cache, xóa được |
| 7 | Wallpaper Lab | Tab Hình nền → nhập .tendies | Access PosterBoard "Sẵn sàng" |
| 8 | Settings | Cài đặt → đổi ngôn ngữ | Đổi ngay được 3 ngôn ngữ |
| 9 | Session Logs | Home → biểu tượng terminal | Log exploit/patch hiển thị |
| 10 | Onboarding + update | Cài mới → màn hình chào | Onboarding hiện, check update chạy |

Lưu ý: kernel exploit chỉ chạy trên iOS 17.0–17.7.x / 18.0–18.7.1 (bảng
compatibility trong app). Nếu máy không thuộc dải này, chức năng 1 báo
"Chưa hỗ trợ" — các chức năng còn lại vẫn kiểm tra được phần giao diện.

## Toolchain

```
cd tools
python -m py_compile *.py          # typecheck
python -m unittest test_tools -v   # unit tests
python recover_strings.py "..\ipa" "..\artifacts\strings"
python diff_strings.py
python symbols.py
python macho.py
python reflstr.py
python cgbi2png.py <src> <dst>
python bom_car.py / car_extract.py
python patch_pbxproj.py
```

## License

GPL-3.0 (see `source/LICENSE`). No certificates, provisioning profiles, or
private data are distributed; everything here derives from the user's own IPA
and the public upstream repository.