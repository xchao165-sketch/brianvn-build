# BRIAN VN (IPA_BRIAN_V1.3) — Source Reconstruction Research Findings

**File placement note:** This recovery workspace has no pre-existing repository convention (it is a fresh `BRIANVN-recovery` workspace created for this task), so this findings document is placed at the workspace root, `C:\Users\WELCOME\Desktop\app\BRIANVN-recovery\research-findings.md`, per the task instructions.

**Research date:** 2026-08-25. **Method:** static analysis of the extracted IPA and its on-disk artifacts (all cited by path below), cross-checked against primary web sources (GitHub repo/API pages) for the upstream project and for the `Assets.car` tooling question. Every claim below is cited to an artifact path or URL.

---

## 1. What the IPA is

Identity of the binary under analysis (`C:\Users\WELCOME\Desktop\app\IPA_BRIAN_V1.3.ipa`, unzipped to `...\BRIANVN-recovery\ipa\Payload\BRIANVN.app`), taken from the decoded `Info.plist`:

| Property | Value | Source |
| --- | --- | --- |
| App display name (`CFBundleDisplayName`) | `BRIAN VN` | IPA `Info.plist` (decoded via `plistlib`) |
| Executable (`CFBundleExecutable`) | `BRIANVN` | IPA `Info.plist` |
| Bundle ID (`CFBundleIdentifier`) | `com.apple.mobile.brian.vn` | IPA `Info.plist` |
| Short version (`CFBundleShortVersionString`) | `1.1.1` | IPA `Info.plist` |
| Build (`CFBundleVersion`) / `AppReleaseDisplayVersion` | `7` / `1.1.1` | IPA `Info.plist` |
| Minimum OS (`MinimumOSVersion`) | `16.0` | IPA `Info.plist` |
| Build toolchain | `DTXcode` 1640 (Xcode 16.4), `DTXcodeBuild` 16F6, `DTSDKName` `iphoneos18.5` (iOS 18.5 SDK), `DTPlatformBuild` 22F76 | IPA `Info.plist` |
| Architecture | 64-bit little-endian arm64 Mach-O (`UIRequiredDeviceCapabilities` = `arm64`; header magic `CF FA ED FE` asserted in `tools/macho.py`) | IPA `Info.plist`; `tools/macho.py:26` |
| App Transport Security | `NSAppTransportSecurity` → `NSAllowsArbitraryLoads = true` | IPA `Info.plist` |
| Document type (UTI) | `com.yangjiii.3105.patch-package`, description `3105 Patch Package`, extension `3105`, MIME `application/x-3105-patch` | IPA `Info.plist` |
| URL scheme | `threeoneosfive` (`com.yangjiii.3105.patch-import`) | IPA `Info.plist` |
| Recovered binary surface | 947 string constants, 210 ObjC method selectors, 2 ObjC classnames, 9 `BRIANVN`-prefixed ObjC-visible Swift classes | `artifacts/macho_inventory.json`; `artifacts/symbol_inventory.json` |

The IPA's `Info.plist` retains the upstream's document-type UTI and URL scheme verbatim (`com.yangjiii.3105.patch-package`, `threeoneosfive`) while changing only the identity fields — strong evidence of a branded fork (see §3).

---

## 2. The upstream base (YangJiiii/3105)

- **Repository:** https://github.com/YangJiiii/3105 — "Native iOS app-data browser, portable patch manager, limited cleaner, and PosterBoard wallpaper lab." (repo main page, fetched 2026-08-25)
- **License:** GPL-3.0 — repo page shows "GPL-3.0 license"; GitHub API `license.key = "gpl-3.0"`, `spdx_id = "GPL-3.0"`, `name = "GNU General Public License v3.0"`. (https://api.github.com/repos/YangJiiii/3105; also `LICENSE` file in `upstream/LICENSE` and `source/LICENSE` = GPL v3 text)
- **Creation date:** `created_at = 2026-08-14T02:51:55Z` (GitHub API).
- **Commits:** 33 — repo page header shows "33 Commits" (link `/commits/main/`).
- **Default branch:** `main`; language Swift; 431 stars, 40 forks, 12 open issues (repo page / API, fetched 2026-08-25).
- **Matching commit:** local git checkout at `C:\Users\WELCOME\Desktop\app\BRIANVN-recovery\upstream\` reports `HEAD = f1b81047a01a1817c7fb17e6938929eef108f1aa`, commit message `fix: 1.1.1 hotfix — Files/Patch taps no longer blocked by attribution gesture`, and remote `origin = https://github.com/YangJiiii/3105`. (`git rev-parse HEAD` / `git log` / `git remote -v` in `upstream\.git`)
- **Upstream version at that commit:** `MARKETING_VERSION = 1.1.1`, `CURRENT_PROJECT_VERSION = 7`, `PRODUCT_NAME = 3105`, `PRODUCT_BUNDLE_IDENTIFIER = com.apple.mobile.MobileHouseArrest`, display name `3105`. (`upstream\ThreeOneOSFive.xcodeproj\project.pbxproj` lines 438/454/456/457; `upstream\ThreeOneOSFive\Info.plist` lines 8/12/16/20/22)
- **Source tree on disk:** `source\` is a byte-identical copy of the upstream checkout's tracked files — a `Compare-Object` of the full recursive file listing returned no differences; the only divergence is the upstream `.git` directory. (`source\` vs `upstream\`)

---

## 3. Evidence the IPA is a fork of that upstream

Each bullet cites its artifact or URL.

1. **Exact version/build match.** IPA `Info.plist` = `1.1.1` / `7`; upstream `project.pbxproj` = `MARKETING_VERSION 1.1.1`, `CURRENT_PROJECT_VERSION 7`, and upstream `Info.plist` = `1.1.1` / `7`. This is precisely the commit tagged `fix: 1.1.1 hotfix` (f1b8104). (`ipa\Payload\BRIANVN.app\Info.plist`; `upstream\...\project.pbxproj`; `upstream\ThreeOneOSFive\Info.plist`)
2. **Localization diff is tiny and purely cosmetic.** `artifacts/strings_diff.json` compares the IPA's `Localizable.strings` (en/vi/zh-Hans) against upstream's and finds only **3 distinct keys changed** (`attribution.title`, `onboarding.welcome_title`, `onboarding.welcome_message` — 8 localized values across the 3 locales) plus **1 key added** (`patch.remote_file_hint`). Every other localization key in all three languages is identical to upstream.
3. **Upstream identifiers retained verbatim in the fork.** The IPA keeps the upstream UTType `com.yangjiii.3105.patch-package`, description `3105 Patch Package`, `.3105` file extension, and URL scheme `threeoneosfive` — including the `yangjiii` and `3105` branding inside them. (`ipa\...\Info.plist` == `upstream\ThreeOneOSFive\Info.plist` for these keys)
4. **Upstream internal log/serialization strings retained in the fork's binary.** `artifacts/macho_inventory.json` contains the upstream's own log prefixes and working filenames: `[3105] app: ...`, `[3105] kexploit: ...`, `[3105] browser: ...`, `.3105-displaced-`, `.3105-project.plist`, `.3105-wallpaper-`, `wallpaper.installed_by_3105`, patch key names `Aim.Body.Free.Fire.3105`, `Mod.Alock.Free.Fire.3105`, etc. These are upstream-only strings that a fork would not author.
5. **Module renamed 3105 → BRIANVN, nothing else structurally.** `artifacts/symbol_inventory.json` lists 9 ObjC-visible Swift classes all under the module `BRIANVN` (e.g. `BRIANVN.18FFMPatchController`, `BRIANVN.8AppState`); `artifacts/macho_inventory.json` lists the same classes as mangled symbols `_TtC7BRIANVN*`. The class *shape* (LicenseManager, PatchProjectStore, PatchDraftCoordinator, FileOperationCoordinator, AppState, AppLog, FFMPatchController, FFTHPatchController) mirrors the upstream helper set (`upstream\ThreeOneOSFive\helpers\PatchProjectStore.swift`, `PatchDraftCoordinator.swift`, etc.).
6. **Only the attribution/credit string changes hand.** `strings_diff.json` changes `Developed by YangJiii` → `Developed by Nguyễn Đình Quân` and `About 3105` → `About BRIAN VN`; `macho_inventory.json` adds contact constants `Telegram: nguyen_quan_dz`, `Zalo: 0379957836`, `Cộng Đồng BRIAN`, and `Nguyễn Đình Quân`. These are exactly the surface a rebrander edits.

**Conclusion:** the IPA is a branded fork of YangJiiii/3105 at commit f1b8104 (v1.1.1 build 7), with the module/product renamed and a licensing + game-patch layer added on top (see §4).

---

## 4. Exact fork delta

### 4a. Branding / identity changes

- **Bundle ID:** `com.apple.mobile.MobileHouseArrest` → `com.apple.mobile.brian.vn` (IPA `Info.plist` vs upstream `Info.plist` line 12 / `project.pbxproj` line 456)
- **Display name:** `3105` → `BRIAN VN`; **executable / PRODUCT_NAME / module:** `3105` → `BRIANVN` (IPA `Info.plist` vs upstream `Info.plist` line 8 / `pbxproj` line 457; `_TtC7BRIANVN*` symbols in `macho_inventory.json`)
- **Localized branding strings** (`artifacts/strings_diff.json`; values verified in `artifacts/strings/en.json`):

  | Key | Upstream | IPA (en) |
  | --- | --- | --- |
  | `attribution.title` | About 3105 | About BRIAN VN |
  | `onboarding.welcome_title` | Welcome to 3105 | Welcome to BRIAN VN |
  | `onboarding.welcome_message` | Developed by YangJiii | Developed by Nguyễn Đình Quân |

  (Equivalent changes in `vi` and `zh-Hans`; `attribution.title` is unchanged in `zh-Hans`. The task's "4 branding changes" reconciles as these 3 localization keys plus the app display-name change `3105` → `BRIAN VN`.)

- **New string added (all 3 locales):** `patch.remote_file_hint` = `Optional: download this HTTPS file automatically when applying the patch.` (`strings_diff.json`; `artifacts/strings/en.json`) — feeds the new remote-download patch feature and is consistent with the fork's new `NSAllowsArbitraryLoads` entitlement.
- **New ATS entitlement:** `NSAllowsArbitraryLoads = true` present in IPA `Info.plist`, absent from upstream `Info.plist` — needed for the fork's license-server and remote-patch downloads.

### 4b. Added fork-only modules (from `artifacts/swift_refl.json` reflection strings + `macho_inventory.json` constants)

- **License gate (LicenseManager / LicenseGateView):** reflection fields `_isLicensed`, `_isVerifying`, `_message`, `deviceID`, `token`, `_key`; matching constants in `macho_inventory.json`: key format `BRIAN-XXXX-XXXX-XXXX`, prompts `Nhập key để mở khóa ứng dụng` ("Enter key to unlock the app"), `Nhập key để tiếp tục sử dụng BRIAN VN.`, error strings `Key không hợp lệ.`, `Key không được chấp nhận (`, `Key đã bị khoá.` (locked), `Key đã hết hạn.` (expired), `Key đã đạt giới hạn số thiết bị.` (device-limit), `Thời gian thiết bị không chính xác.` (device-time), `Không thể kết nối máy chủ key...`, `Phiên key không còn hợp lệ...`, `Vui lòng nhập key.`, log strings `license: verified for device `, `license: network error — `, `license: verification failed — `; group/app identifiers `com.apple.mobile.brian.vn.license` and `com.apple.mobile.brian.vn.patch-keys`. This is an online device-key licensing layer with a token/deviceID verification flow — entirely absent from upstream.
- **Game patch screen (GamePatchView) + per-game controllers:** reflection `_openFreeFireTH`, `_openFreeFireMax` (boolean toggles), plus classes `FFMPatchController` / `FFTHPatchController` with fields `fileManager`, `packageIDs`, `activeReceipts`; constants `ffm.bundledPatchIDs.v1`, `ffth.bundledPatchIDs.v1`, `remote.patch.featureManifest.v1`, target bundle IDs `com.dts.freefireth` / `com.dts.freefiremax`, `Mở trực tiếp ` ("Open directly"), and game feature enum members `body, chest, drag, neck, magic, itemLocator, characterLocator, alock, ignis, dimitri`. The Vietnamese UI strings describe Free Fire aim/mod/locator features (`Aim.Body.Free.Fire.3105`, `Mod.Alock.Free.Fire.3105`, `Chức năng MOD chỉ áp dụng cho Free Fire MAX.`, `Hiển thị vị trí vật phẩm trong trận`, etc., in `macho_inventory.json`). This is a Free Fire (TH/MAX) cheat-patch feature set on top of the upstream file-replacement engine.
- The rest of the fork's binary strings match the upstream feature set exactly (app-data browser, portable `.3105` patches, limited cleaner, wallpaper lab, kernel exploit kexploit_opa334 + sandbox escape) — see `macho_inventory.json` constants and `swift_refl.json`.

---

## 5. Recoverability assessment

**Verbatim / byte-exact (full source recovered):**
- The entire upstream Swift / Objective-C / C source tree at commit f1b8104 is present on disk at `source\` and is identical to the verified checkout `upstream\` (compare result: no differences). This covers the app shell (`App.swift`, `ContentView.swift`), all views (`views\`), helpers (`helpers\`), the Objective-C bridges (`exploit\`, `helpers\*.m`), and the kernel exploit + sandbox-escape C/ObjC (`kexploit\`).
- The IPA's recovered strings confirm the binary was built from this exact tree: version 1.1.1/7, identical localization keys, identical log strings, identical MCM/container path constants (`/private/var/mobile/Containers/Data/Application`, `MCMRetainedLease`, etc.), identical exploit log lines (`[+] Running on A18/M4 device`, `kexploit_opa334`, etc.) in `macho_inventory.json`.

**Approximate / partial (fork-only, binary-only, source NOT recoverable verbatim):**
- `LicenseManager` / `LicenseGateView` (device-key licensing with token/deviceID verification against a server),
- `GamePatchView` + `FFMPatchController` / `FFTHPatchController` (Free Fire TH/MAX patch screens, `_openFreeFireTH/_openFreeFireMax`, game-feature enum, remote feature manifest `remote.patch.featureManifest.v1`),
- the new `patch.remote_file_hint` remote-download behavior and the exact server endpoints.
- For these we recovered the class names, property names (from `__swift5_reflstr`), and UI strings, but not executable logic — reconstruction would be approximate and must be re-implemented from the reflection/string surface.

**Assets:**
- The app icon PNGs are present as loose files (`AppIcon60x60@2x.png`, `AppIcon76x76@2x~ipad.png`); `Assets.car` is present and requires the tooling discussed in §6.
- Localization tables for all 3 languages were recovered to `artifacts\strings\` (`.strings` + decoded `.json`), with the fork's delta captured in `strings_diff.json`.

---

## 6. Assets.car extraction tooling findings (Windows, no macOS)

Verified against each project's README/docs on the web (2026-08-25):

**Established CAR extractors are all macOS-only** (they rely on Apple's private CoreUI/CoreGraphics frameworks — the `.car` format is a proprietary Apple binary format, per the canonical StackOverflow analysis of it):
- `bartoszj/acextract` — MIT license; macOS binary from Xcode/Makefile; "Support Mac, iOS and AppleWatch assets" (README). (https://github.com/bartoszj/acextract)
- `insidegui/AssetCatalogTinkerer` — BSD-2-Clause; "an app" (macOS GUI), requires macOS; can export all images. (https://github.com/insidegui/AssetCatalogTinkerer)
- `Timac/QLCARFiles` — macOS QuickLook plugin + `carDump` CLI; build with Xcode. (referenced in https://stackoverflow.com/questions/22630418 and https://h42330789.github.io/posts/assertsCar/)
- `steventroughtonsmith/cartool` — macOS command-line, compiled in Xcode. (https://stackoverflow.com/questions/22630418)
- `Marxon13/iOS-Asset-Extractor` — MIT; macOS. (https://github.com/Marxon13/iOS-Asset-Extractor)
- `devcxm/iOS-Images-Extractor` — MIT; "OS X 10.14 or later"; archived Dec 2021. (https://github.com/devcxm/iOS-Images-Extractor)

**The specific repo suggested in the task does not exist:** `https://github.com/xybp888/Assets.car-Extractor` returns HTTP 404 (fetched directly, 2026-08-25).

**Cross-platform / Windows-capable candidates (README-verified only, no field validation):**
- `xiongnemo/car-unpacker-py` — **pure Python**; README states "No Apple dependencies — works on Windows, macOS, and Linux"; parses the BOMStore container format, decodes deepmap2 (dmp2) and palette-img renditions to PNG, and extracts raw data renditions; output PNG via stdlib only; **MIT license**. Caveats per README: requires an external `lzfse` binary (buildable from `lzfse/lzfse` source with `gcc`), Python 3.8+. This is the most credible Windows-capable option found, but it is very young and unproven in the field (0 stars, 8 commits, created 2026-06-26) — its README claims have not been independently validated here. (https://github.com/xiongnemo/car-unpacker-py)
- `vaguilar/carutil` — Rust; README: "A cross-platform tool to read and extract images from Assets.car files. Also provides a clone of the Mac `assetutil` tool" with an `extract` subcommand (Rust compiles on Windows via `cargo build`); 3 stars; no license confirmed in the fetched README. (https://github.com/vaguilar/carutil)

**Fallback (what this workspace used):** PNG/JPEG carving by magic-byte scan. On Windows without macOS there is no mature, field-verified open-source CAR parser as of this research date, so scanning `Assets.car` for embedded PNG (`\x89PNG`) / JPEG (`\xFF\xD8\xFF`) headers and splicing to the next image boundary is the reliable fallback for icon recovery.

**Note on the referenced tool:** the task mentioned `C:\Users\WELCOME\Desktop\app\BRIANVN-recovery\tools\car_extract.py`; that file does **not** exist in the workspace (`tools\` contains only `debug_classes*.py`, `debug_methlist.py`, `debug_sections.py`, `diff_strings.py`, `macho.py`, `recover_strings.py`, `reflstr.py`, `symbols.py` — verified by glob/directory listing). If PNG/JPEG carving is needed it must be (re)written; no such tool is currently present to document.

---

## 7. Sources

**Web (fetched 2026-08-25):**
1. https://github.com/YangJiiii/3105 — repo main page: name/description, "33 Commits", "GPL-3.0 license", README (enterprise-certificate signing; `com.apple.mobile.MobileHouseArrest` / MHA-C2 warning; source tree contains no certs/IPAs), 431 stars / 40 forks / 12 issues.
2. https://api.github.com/repos/YangJiiii/3105 — `created_at: 2026-08-14T02:51:55Z`, `license.key: gpl-3.0`, `spdx_id: GPL-3.0`, `default_branch: main`, `language: Swift`.
3. https://github.com/xiongnemo/car-unpacker-py — pure-Python cross-platform CAR extractor; MIT; README claims Windows/macOS/Linux, requires `lzfse` binary.
4. https://github.com/bartoszj/acextract — CAR extractor, MIT, macOS-only.
5. https://github.com/insidegui/AssetCatalogTinkerer — macOS CAR viewer/exporter, BSD-2-Clause.
6. https://github.com/Marxon13/iOS-Asset-Extractor — macOS, MIT.
7. https://github.com/devcxm/iOS-Images-Extractor — macOS, MIT, archived.
8. https://github.com/vaguilar/carutil — Rust cross-platform `assetutil` clone with `extract`.
9. https://github.com/xybp888/Assets.car-Extractor — HTTP 404; does not exist on GitHub.
10. https://stackoverflow.com/questions/22630418/analysing-assets-car-file-in-ios — `.car` is proprietary Apple format; tools (acextract, ThemeEngine, cartool, QLCARFiles/carDump) rely on private CoreUI; macOS-only.
11. https://h42330789.github.io/posts/assertsCar/ — corroborates macOS-only tooling (assetutil, QLCARFiles carDump).

**Local primary-source artifacts (all under `C:\Users\WELCOME\Desktop\app\BRIANVN-recovery\`):**
12. `ipa\Payload\BRIANVN.app\Info.plist` (decoded) — fork identity (bundle id, BRIAN VN, 1.1.1/7, Xcode 16.4, iOS 18.5 SDK, ATS, UTI, URL scheme).
13. `artifacts\strings_diff.json` — IPA-vs-upstream localization diff (3 keys changed, `patch.remote_file_hint` added).
14. `artifacts\symbol_inventory.json` — 1255 symbols, 9 `BRIANVN` ObjC-visible classes.
15. `artifacts\macho_inventory.json` — 947 constants, 210 selectors, `_TtC7BRIANVN*` class symbols, license/Free-Fire strings.
16. `artifacts\swift_refl.json` — `__swift5_reflstr` reflection strings (LicenseGateView, GamePatchView, FFMPatchController/FFTHPatchController, game-feature enum).
17. `artifacts\strings\en.json` (and `vi.json`, `zh-Hans.json`, `.strings` variants) — recovered localization tables.
18. `upstream\ThreeOneOSFive\Info.plist` and `upstream\ThreeOneOSFive.xcodeproj\project.pbxproj` — upstream identity (`com.apple.mobile.MobileHouseArrest`, PRODUCT_NAME 3105, 1.1.1/7).
19. `upstream\.git` — `HEAD` = f1b81047a01a1817c7fb17e6938929eef108f1aa, commit message `fix: 1.1.1 hotfix — Files/Patch taps no longer blocked by attribution gesture`, remote `origin https://github.com/YangJiiii/3105`; tags v1.0.0/v1.0.1/v1.1.0/v1.1.1.
20. `upstream\README.md` lines 84–87 — enterprise-certificate signing; `com.apple.mobile.MobileHouseArrest` / MHA-C2 warning; no certs/IPAs in source tree.
21. `source\` vs `upstream\` — identical file tree (Compare-Object), `source` has no `.git`.
22. `tools\macho.py` — pure-Python Mach-O (64-bit LE) parser: walks `LC_SEGMENT_64` load commands, dumps `__objc_classname` / `__objc_methname` / `__TEXT.__cstring`, and walks `__objc_classlist → class_rw_t → class_ro_t → method_list_t` (relative + absolute method lists) to produce `macho_inventory.json`. Method documented in the file's docstring and code (lines 1–11).
23. `tools\` directory listing — confirms `car_extract.py` does **not** exist.
