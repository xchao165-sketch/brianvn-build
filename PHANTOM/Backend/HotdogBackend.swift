//
//  HotdogBackend.swift
//  Đường dự phòng: hotd0g (lostfnm, GPLv3) — sandbox escape qua XPC VoiceShortcuts.
//

import Foundation
import Darwin

final class HotdogBackend: ContainerBackend {
    let kind: BackendKind = .hotdog

    private(set) var connected = false
    private static var loggerInstalled = false

    private func asDict(_ value: Any?) -> [String: Any] {
        return (value as? [String: Any]) ?? [:]
    }

    private func json(_ dict: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(dict),
              let data = try? JSONSerialization.data(withJSONObject: dict,
                                                     options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "\(dict)"
        }
        return text
    }

    func activate(bundleID: String,
                  hint: String?,
                  force: Bool,
                  log: @escaping (LogKind, String) -> Void,
                  step: @escaping (StepRecord) -> Void) -> AccessOutcome {

        if !HotdogBackend.loggerInstalled {
            HotdogLogBus.shared.sink = { line in log(.raw, line) }
            PTInstallHotdogLogger()
            HotdogBackend.loggerInstalled = true
        }

        // 1. connect
        let connect = asDict(hd_connect())
        let cok = (connect["ok"] as? Bool) ?? false
        connected = cok
        step(StepRecord(title: "hd_connect()",
                        ok: cok,
                        detail: (connect["control"] as? String) ?? (connect["error"] as? String) ?? "—",
                        raw: json(connect)))
        if !cok {
            log(.err, "hotd0g: connect thất bại — \((connect["error"] as? String) ?? "không rõ")")
            return .failure("hd_connect: \((connect["error"] as? String) ?? "fail")", backend: .hotdog)
        }
        log(.ok, "hotd0g: đã nối XPC VoiceShortcuts")

        // 2. grant — thử từ hẹp tới rộng
        let grantTargets = [
            "/private/var/mobile/Containers/Data/Application",
            "/private/var/mobile/Containers/Data",
            "/private/var/mobile/Containers"
        ]
        var granted = false
        var grantedPath = ""
        for target in grantTargets {
            let g = asDict(hd_grant(target))
            let gok = (g["ok"] as? Bool) ?? false
            step(StepRecord(title: "hd_grant(\(target))",
                            ok: gok,
                            detail: "stage=\((g["stage"] as? String) ?? "-") token=\((g["tokenClass"] as? String) ?? "-") handle=\(g["handle"] ?? "-")",
                            raw: json(g)))
            if gok {
                granted = true
                grantedPath = target
                log(.ok, "hotd0g: grant OK trên \(target)")
                break
            } else {
                log(.warn, "hotd0g: grant trượt trên \(target) — \((g["error"] as? String) ?? "-")")
            }
        }

        if !granted {
            // 3. hai đường khác của hotd0g
            let photos = asDict(hd_photos_grant("/private/var/mobile/Containers/Data/Application"))
            step(StepRecord(title: "hd_photos_grant()",
                            ok: (photos["ok"] as? Bool) ?? false,
                            detail: (photos["state"] as? String) ?? "—",
                            raw: json(photos)))
            let fid = asDict(hd_fid_grant("/private/var/mobile/Containers/Data/Application"))
            step(StepRecord(title: "hd_fid_grant()",
                            ok: (fid["ok"] as? Bool) ?? false,
                            detail: (fid["stage"] as? String) ?? "—",
                            raw: json(fid)))
            if !((photos["ok"] as? Bool) ?? false) && !((fid["ok"] as? Bool) ?? false) {
                return .failure("hotd0g không cấp được sandbox extension", backend: .hotdog)
            }
        }

        // 4. resolve container qua metadata trên cây vừa mở
        guard let found = try? ContainerLocator.resolveRoot(bundleID: bundleID, hint: hint, log: log) else {
            return .failure("mở được cây nhưng không thấy container \(bundleID)", backend: .hotdog)
        }
        let root = found.root

        // 5. grant riêng cho container — thu hẹp phạm vi
        let g2 = asDict(hd_grant(root))
        step(StepRecord(title: "hd_grant(container)",
                        ok: (g2["ok"] as? Bool) ?? false,
                        detail: (g2["resolvedPath"] as? String) ?? root,
                        raw: json(g2)))

        // 6. kiểm chứng
        let hit = ContainerLocator.findAssetIndexer(root: root, bundleID: bundleID, log: log)
        let writable: Bool = {
            guard let hit = hit else { return false }
            let fd = open(hit.path, O_RDWR | O_CLOEXEC)
            if fd >= 0 { close(fd); return true }
            return false
        }()
        step(StepRecord(title: "kiểm chứng quyền",
                        ok: hit != nil && writable,
                        detail: "assetindexer=\(hit != nil) rw=\(writable)",
                        raw: hit?.path ?? ""))

        if hit != nil && !writable {
            return .failure("đọc được container nhưng chưa ghi được", backend: .hotdog)
        }
        log(.ok, "hotd0g: truy cập container sống qua \(grantedPath)")
        return AccessOutcome(ok: true,
                             backend: .hotdog,
                             containerRoot: root,
                             source: found.source,
                             note: "sandbox extension qua XPC")
    }
}
