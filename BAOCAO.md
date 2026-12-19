# BAOCAO — PHANTOM AIM

Máy test giả định theo brief: **iPhone A16 (iPhone14,x) · iOS 27.0.0 · build 24A5390f**.

---

## 0. Tóm tắt

| Đường | Trạng thái trên `24A5390f` | Lý do gốc |
|---|---|---|
| **3105 (kernel)** | ❌ Không chạy | `offsets_init()` chốt cứng `>= 17.0 && < 26.1` → iOS 27 bị loại ngay từ dòng đầu. Không phải "race thua", mà là **chưa có bảng offset**. |
| **hotd0g (XPC)** | ❌ `ok=false` ở bước `hd_connect` | Chưa chốt — cần log từ máy. Có 5 giả thuyết, xếp hạng ở mục 3. |
| **Đường còn sống trên 27** | XPC (hotd0g family) | Không cần kernel: bookmark → `resolveBookmarkData` → sandbox extension. Nhưng phụ thuộc `siriactionsd`/FileProvider của 27, mà hai thứ này vừa đổi mạnh. |

Nói ngắn: **trên iOS 27, 3105 không thể là đường chính** — không phải vì nó yếu, mà vì nó tự từ chối
chạy ngoài khoảng đã có offset. App đã xử lý đúng: phát hiện, bỏ qua, không gọi (tránh longjmp vô ích),
và chuyển sang hotd0g.

---

## 1. Vì sao kernel exploit thất bại trên 24A5390f

### 1.1 Chặn cứng ngay đầu vào

`ThreeOneOSFive/kexploit/offsets.m`:

```c
void offsets_init(void) {
    if (!(SYSTEM_VERSION_GREATER_THAN_OR_EQUAL_TO(@"17.0") && SYSTEM_VERSION_LESS_THAN(@"26.1"))) {
        printf("[-] Only supported offset for iOS/iPadOS 17.0 - 26.0.x\n");
        kexploit_abort(1);
    }
```

Với iOS 27.0.0 điều kiện sai → `kexploit_abort(1)` → vì đang trong exploit phase (`setjmp` đã đặt),
vendor `longjmp` trở lại `kexploit_opa334()` và **return -1**. App không chết — đây là bản vá
của chính vendor (comment trong file nói rõ: "continuing with a broken krw primitive could corrupt
kernel memory").

→ Triệu chứng bạn sẽ thấy: `kexploit_opa334() = -1`, log thô có đúng dòng
`[-] Only supported offset for iOS/iPadOS 17.0 - 26.0.x`.

### 1.2 Bỏ guard ra thì vẫn thiếu offset — không phải sửa 1 dòng là xong

Bảng hiện có: 17.0 → 18.6.x, và **26.0.x**. Không có 26.1+, không có 27.x.

Trong block 26.0.x có ~75 biến. Chia làm 3 nhóm:

| Nhóm | Ví dụ | Nguồn |
|---|---|---|
| **Ổn định theo iOS** (đọc từ KDK là ra) | `off_proc_p_pid = 0x60`, `off_proc_p_fd = 0xd0`, `off_vnode_v_name = 0xb8`, `off_task_map = 0x28`, `off_ucred_cr_label = 0x78` | `offsetof()` trên struct của xnu tương ứng |
| **Phụ thuộc SoC** (không lấy được từ KDK, phải tìm bằng hex signature) | `off_thread_t_tro`, `off_thread_ctid`, `off_thread_mutex_lck_mtx_data`, `off_thread_machine_upcb`, `off_thread_machine_jop_pid`, `off_thread_mach_exc_info_code`, `off_thread_ast`, `off_thread_task_threads_next`, `off_task_task_exc_guard`, `off_thread_options`, `off_thread_machine_kstackptr` | dò trong kernelcache |
| **Suy ra từ nhóm trên** | `off_thread_machine_rop_pid = jop_pid - 8`, `off_thread_machine_contextdata = upcb - 8`, `off_thread_mach_exc_info_os_reason = code - 8`, `exception_type = code - 4` | công thức trong file |

**Điểm quan trọng về A16:** trong toàn bộ `offsets.m` **không có nhánh `isA16`**. Các nhánh là
`isA10`, `isA13Above`, `isA15Above`, `isA17Above`, `gIsA18Above` (+ iPad M-series). A16 rơi vào
`isA15Above`. Với iOS 26.0.x thì A16 lấy: `t_tro 0x398`, `ctid 0x450`, `lck_mtx_data 0x3C0+8`,
`jop_pid 0x170`, `mach_exc_info_code 0x348`, `ast 0x3BC`, `task_threads_next 0x388`,
`task_exc_guard 0x5fc`, `upcb 0xb8`.

Cách gom nhóm này chỉ đúng nếu layout `thread` của A16 giống A15 ở xnu đó. Trên xnu 26.1/27,
Apple đã đổi `guard_exc_info` → `mach_exc_info` (vendor đã xử lý ở block 26.0) — nên
**giả định "A16 = A15" phải kiểm chứng lại**, không được bê nguyên.

### 1.3 Ba chỗ dễ chết sau khi đã có bảng offset mới

1. **Nhận kernel base** — block 26.x chỉ chấp nhận:
   ```c
   if (SYSTEM_VERSION_GREATER_THAN_OR_EQUAL_TO(@"26.0") && early_kread64(g_kernel_base + 0x8) == 0xCC0000002)
   ```
   Nếu header `mach_header_64` của 27 đổi giá trị `flags`/`cputype` ở `+0x8` thì vòng `while(true)`
   không bao giờ `break` → **treo cứng ở 100% CPU**, không panic nhưng app đứng.
   → Sửa: thêm nhánh đọc `+0x0 == 0x100000cfeedfacf` và chấp nhận cả biến thể của 27, hoặc so
   `cputype` thay vì hard-code.

2. **`off_thread_machine_upcb` / `contextData`** — dùng để `machine_thread_get_kernstate`; sai 8 byte
   là panic ngay khi `sandbox_escape` đi qua thread.

3. **Race socket (`off_inpcb_*`)** — primitive gốc dựng trên `inpcb` list. xnu 27 đổi `inpcb` là
   chuyện bình thường (`inp_depend6` đã đổi ở 17.1, 26.0). Sai → `pe_init` không lấy được
   arbitrary read → return âm, không panic.

### 1.4 Quy trình bổ sung offset cho 24A5390f (việc thật, ước 3–6 giờ)

1. Lấy **kernelcache** của 24A5390f (IPSW cùng build) — `ipsw download ipsw --device iPhone14,2`
   hoặc tải trực tiếp từ Apple; giải nén `kernelcache.release.*`.
2. Với mỗi biến nhóm "phụ thuộc SoC", dùng đúng **hex signature mà tác giả 3105 đã ghi trong
   comment** của `offsets.h`/`offsets.m`. Ví dụ:
   - `off_thread_t_tro`: `E1 00 00 54 28 00 40 F9 1F 01 00 EB C1 00 00 54` → lấy từ prologue `+0xc`/`+0x10`
   - `off_thread_ctid` (18.4–26.x): `?? ?? FF B5 ... 02 00 80 52 03 00 80 52 04 00 80 12` → `+0x64` (LDR)
   - `off_thread_ast` (26.x): `09 01 80 52 9F 02 00 71` → prologue `+0xa0` (ADD) hoặc `+0xac` (LDR)
   - `off_proc_p_fd` (26.x): `?? ?? FF 34 E9 03 0A AA 4B 05 00 11 ...` → `+0x48`
3. Nhóm đọc từ KDK: tải KDK của macOS cùng thế hệ xnu → `p/x offsetof(proc, p_fd)` … (KDK không
   khớp 100% nhưng là điểm khởi đầu; comment trong file ghi rõ điều này).
4. **Kiểm chứng tại chỗ, không tin mù**: sau khi có primitive, đọc `proc_self() + off_proc_p_pid`,
   so với `getpid()`; sai → dừng ngay, không đi tiếp sang `sandbox_escape`.
5. Chỉ khi `pid` khớp mới bật race và sandbox escape.

> Lưu ý: đây là việc phải làm **trên máy thật**. Sai một offset = panic/treo, và mỗi lần thử là
> một lần reboot. Không có cách "đoán rồi build thử" từ xa.

---

## 2. Vì sao hotd0g trả `ok=false`

### 2.1 Chuỗi phụ thuộc — một điểm chết là chết cả ba đường

```
hd_connect()
   └─ NSXPCConnection("com.apple.siri.VoiceShortcuts.xpc")
        └─ control: getVoiceShortcutsWithCompletion:      ← nếu không reply trong 8s → ok=false
hd_grant(path)
   └─ bookmarkDataWithOptions:  (cần lstat được path)
        └─ resolveBookmarkData:completion:  → FPSandboxingURLWrapper
             └─ KVC "scope" → sandbox_extension_consume
hd_photos_grant()  ← gọi FPCarrier() → gọi hd_grant() (phụ thuộc ngược!)
hd_fid_grant()     ← cũng qua FPCarrier()
```

Nghĩa là: **nếu `hd_connect` fail thì cả ba đường đều fail**, và nếu `hd_grant` fail thì
`photos`/`fid` cũng fail theo — dù bản thân hai đường đó không liên quan tới `hd_grant`.
Đây là lý do app ghi log **từng bước một** thay vì một kết quả gộp: để biết chết ở đâu.

### 2.2 Năm giả thuyết, xếp theo khả năng

| # | Giả thuyết | Dấu hiệu phân biệt trong log | Cách xác minh |
|---|---|---|---|
| **H1** | Service `com.apple.siri.VoiceShortcuts.xpc` đổi tên/gộp trên 27 (Shortcuts bị refactor) | `!! INVALIDATED` gần như ngay sau `resumed`, rồi `proxy error: NSCocoaErrorDomain 4097`; `CONTROL ... NO REPLY` | Log `dlopen VoiceShortcuts -> ok` (framework còn) nhưng XPC không trả lời → service chết, không phải framework chết |
| **H2** | Thiếu entitlement mach-lookup (`com.apple.security.exception.mach-lookup.global-name`) — bản sideload free không có | `proxy error: ... 4097` + `INTERRUPTED` | `codesign -d --entitlements :- PHANTOM.app` trên bản build: không thấy key mach-lookup → chỉ cần ký có entitlement mới thử được |
| **H3** | `NSXPCInterface` dựng từ protocol **thật** nhưng reply block chứa class 27 không whitelist → daemon cắt | `interface built from REAL VCVoiceShortcutManagerXPCInterface` + `INVALIDATED` ngay sau control | Đổi sang interface khai báo cục bộ (`HDVoiceShortcuts`) + `setClasses:` cho reply → nếu qua được là do H3 |
| **H4** | Layout bookmark / khoá `0x2070` (FileProvider item id) đổi trên 27 | `hd_grant` fail ở `stage=bookmark` hoặc `no-token`, `resolvedPath` rỗng, `scope=0B` | `hd_grant("/private/var/mobile/Media")` — path chắc chắn tồn tại; nếu vẫn no-token thì là bookmark, không phải quyền |
| **H5** | `PhotosFileProvider` / `FileProvider.LocalStorage` đổi domain id trên 27 | `hd_photos_grant` `state != wrapper`, `hd_fid_grant` `stage=no-inode` | So `fp:/<blob>/...` trong log với domain thật trên máy |

Thứ tự khả năng: **H1/H2 > H3 > H4 > H5**. Lý do: brief ghi `ok=false` **ở bước connect** —
nghĩa là chưa đi tới bookmark. Mọi giả thuyết về bookmark/FileProvider (H4/H5) chỉ có thể đúng
nếu `hd_connect` đã qua. Vậy điểm chết nằm ở **kết nối XPC**, không phải ở exploit.

### 2.3 Cách chốt (cần log từ máy)

Trong app: **Chẩn đoán → Chạy toàn bộ → Xuất báo cáo chẩn đoán**. File .txt sẽ có:

- `dlopen VoiceShortcuts -> ok | <dlerror>` — framework còn sống không
- `interface built from REAL ... | WARNING: real protocol absent` — protocol còn không
- `xpc_connect ... -> resumed` — connection tạo được không
- `!! INTERRUPTED` / `!! INVALIDATED` — bị cắt ở đâu
- `proxy error: <domain> <code>` — mã lỗi thật (4097 = không nói chuyện được với helper)
- `CONTROL getVoiceShortcuts -> NO REPLY within 8s` — không có phản hồi
- `grant <path>` + `BEFORE/AFTER readable/writable/listable` — quyền trước/sau

Ba dòng cuối quyết định:
- **Có `INVALIDATED` + 4097** → H1/H2 → đường XPC chết với sideload free; cần entitlement
  hoặc chuyển sang hướng khác.
- **Không `INVALIDATED`, chỉ `NO REPLY`** → H3 → sửa interface là được (không cần đụng vendor:
  ta có thể tự dựng `NSXPCConnection` trong lớp bọc riêng, giữ nguyên `Hotd0gShim.m`).
- **`grant ... stage=no-token`, `scope=0B`** → H4 → bookmark 27 đổi; phải fork vendor
  (brief cấm sửa vendor, nên đây là quyết định của bạn, không phải việc tự ý làm).

---

## 3. Học được gì từ backend 3105

| Hàm | File | Làm gì | Ghi chú cho 26/27 |
|---|---|---|---|
| `kexploit_opa334()` | `kexploit/kexploit_opa334.m` (1028 dòng) | Race trên socket `inpcb` để lấy arbitrary R/W; dựng physical r/w qua `IOSurface` (`create_surface_with_address` + `IOSurfacePrefetchPages`); cấp `early_kread64/kwrite64` | Phụ thuộc layout `inpcb` + `thread` → phải có offset mới mỗi major |
| `proc_self()` | `kexploit/kutils.m` | Đi từ `kernproc` theo `p_list`, so `p_pid` với `getpid()` | Ổn định nếu `off_proc_p_list_*`/`off_proc_p_pid` đúng |
| `sandbox_escape(proc)` | `kexploit/sandbox_escape.m` | Trèo `proc → p_proc_ro → p_ucred → cr_label → l_perpolicy[sandbox]`, gỡ hạn chế; đụng cả `ext_set` | Sống trên 17–26; trên 27 cần offset của `ucred`/`label` mới |
| `sandbox_access_is_active()` | `sandbox_escape.m` | Probe mở một path ngoài sandbox → 1/0 | Dùng làm **cổng kiểm chứng** trước khi tin "đã escape" |
| `MCMActivateContainerPath(cls, id, group, &err)` | `exploit/mcm_bridge.m` (332 dòng) | Dùng `libsystem_containermanager` (dlsym): `container_query_create` → `set_class(2)` → `set_identifiers` / `set_group_identifiers` → `operation_set_flags` / `set_part` → `get_single_result` → `object_activate` + giữ **lease** (`MCMRetainedLease`) → trả path | API ổn định qua nhiều năm; chỉ dùng được **sau khi** đã có quyền |
| `bad_query(path, create, group_id, is_group)` | `exploit/bad_query.c` | Query container theo path → `container_copy_sandbox_token` → `sandbox_extension_consume` → trả handle | Đường "xin quyền ghi" rẻ nhất; không cần kernel nếu process đã ngoài sandbox |
| `MCMEnumerateIdentifiersForClass` | `mcm_bridge.m` | Liệt kê container theo class | Dùng để tìm container khi không biết UUID |
| `wallpaper_zip.c` | `exploit/` | Hạ tầng cài wallpaper (không dùng trong bản này) | Bỏ khỏi build |

**Bài học kiến trúc (đã áp vào PHANTOM):**

1. **Tách "lấy quyền" khỏi "dùng quyền".** `MCMActivateContainerPath` + `bad_query` là lớp *dùng*,
   không phụ thuộc kernel. 3105 thành công vì nó tách hai lớp này rõ ràng. PHANTOM theo đúng mô hình:
   backend chỉ lo mở cửa, `PatchEngine`/`FileBrowser` chạy trên `FileManager` bình thường.
2. **Kiểm chứng trước khi tin.** 3105 có `sandbox_access_is_active()`; hotd0g có `hd_status`
   before/after. PHANTOM lặp lại cấu trúc đó: sau mỗi backend luôn thử `O_RDWR` trên chính
   `assetindexer.*` rồi mới báo "ok".
3. **Lease phải giữ.** `MCMActivateContainerPath` giữ object trong dictionary toàn cục — nếu thả ra,
   path trả về vẫn còn nhưng quyền mất. PHANTOM không đụng vào phần này (vendor tự giữ), nhưng
   `KernelBackend` được thiết kế **một lần activate cho cả phiên**, không activate lại mỗi thao tác file.
4. **Fail mềm.** `kexploit_abort` gốc là `exit()`; vendor đã bọc `setjmp` để trả mã lỗi. Nhờ vậy
   PHANTOM đọc được "-1" thay vì app tự chết — đây là điều kiện để tab Chẩn đoán tồn tại.

**Đường nào sống trên 26/27:**

- **26.0.x**: 3105 sống (bảng offset đầy đủ, có nhánh A18). Trên A16 rơi vào nhánh A15 — cần
  xác minh, nhưng ít nhất không bị guard chặn.
- **26.1 – 26.x**: guard chặn → 3105 chết. `MCM*`/`bad_query` vẫn dùng tốt **nếu** có đường
  escape khác cấp quyền trước.
- **27.x**: chỉ còn đường XPC (hotd0g family). Không có kernel primitive → mọi thứ phải đi qua
  sandbox extension của FileProvider/siriactionsd.

---

## 4. Đối chiếu với yêu cầu nghiệm thu (brief §5)

| Yêu cầu | Trạng thái |
|---|---|
| Build ra `PHANTOM-Aim.ipa` unsigned, cài iOS 27 (A16), mở không crash | ⚠️ Có project + workflow + script build, **chưa build thử ở đây** (không có macOS/Xcode trong môi trường soạn code) |
| Chọn FF VN → resolve `assetindexer.dPZC…~3D` → áp `AIM DRAG` → đổi trạng thái → khôi phục được | ✅ Logic đầy đủ (resolve theo metadata + scan 4 đường dẫn + quét sâu; áp/khôi phục có sha + backup) — chờ máy thật |
| Duyệt file: vào container, không crash khi chưa resolve | ✅ Có; chưa resolve thì tự chuyển sang container của chính app và hiện cảnh báo |
| Chẩn đoán in từng bước + xuất text | ✅ Có, kèm log thô của vendor (stdout printf + XPC log) |
| Báo cáo: vì sao hotd0g fail / kernel thành bại trên 24A5390f / học được gì từ 3105 | ✅ Mục 1–3 |

---

## 5. Giới hạn — nói thẳng

1. **Chưa compile.** Môi trường soạn code không có macOS/Xcode/clang+SDK iOS. Code được rà kiểu
   thủ công, chỉ dùng API ≤ iOS 15, project sinh bằng script có kiểm tra ID. Lần build đầu trên
   runner macOS là lần kiểm chứng thật. Nếu lỗi, log sẽ chỉ rõ file/dòng.
2. **Không có bundle gốc FF TH / FF MAX** → hai target đó hiện danh sách patch rỗng, đúng như brief.
3. **3105 trên 27 là bất khả thi** cho tới khi có bảng offset mới; không có "mẹo" nào bỏ qua điều đó.
4. **hotd0g**: nếu là H1/H2 thì đường XPC cũng chết với Apple ID free (không có entitlement
   mach-lookup). Khi đó lựa chọn thật là: chứng chỉ dev trả phí + entitlement, hoặc TrollStore.
5. Ký free = 7 ngày/lần, 3 app.

## 6. Thứ tự việc nên làm tiếp

1. Build trên Actions → cài → mở app. Xác nhận không crash + UI đúng.
2. Chạy **Chẩn đoán → Xuất báo cáo** → gửi file .txt.
3. Theo log, chốt H1…H5 cho hotd0g.
4. Nếu hotd0g sống: chạy `CONTROL` trước (chứng minh đường ghi), rồi `AIM DRAG`.
5. Nếu cần 3105: lấy kernelcache 24A5390f → bổ sung bảng offset theo mục 1.4 → thử trên máy thật.
