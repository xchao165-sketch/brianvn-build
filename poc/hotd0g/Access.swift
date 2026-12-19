import Foundation

enum AccessLayer: String {
    case none = "NONE"
    case kernel = "KERNEL"
    case hotd0g = "HOTD0G"
}

/// Lớp truy cập container thống nhất.
/// Thử theo thứ tự: kernel exploit (3105 backend) → sandbox_escape → hotd0g.
final class Access {
    static let shared = Access()

    private(set) var layer: AccessLayer = .none
    private(set) var notes: [String] = []
    private(set) var container: String?
    private(set) var kernelRW = false
    private(set) var sandboxActive = false

    func note(_ s: String) { notes.append(s) }

    @discardableResult
    func boot() -> Bool {
        notes.removeAll()
        if layer != .none { return true }

        let ret = kexploit_opa334()
        note("kexploit_opa334 → \(ret)")
        if ret == 0 {
            kernelRW = true
            let selfProc = proc_self()
            note("proc_self → 0x\(String(selfProc, radix: 16))")
            if selfProc != 0 {
                let sbx = sandbox_escape(selfProc)
                sandboxActive = sandbox_access_is_active() == 1
                note("sandbox_escape → \(sbx) · active=\(sandboxActive)")
                if sbx == 0, sandboxActive {
                    layer = .kernel
                    return true
                }
            }
        }

        let conn = hd_connect()
        let ok = (conn?["ok"] as? Bool) ?? false
        note("hd_connect → \(ok) \((conn?["error"] as? String) ?? "")")
        if ok {
            layer = .hotd0g
            return true
        }
        return false
    }

    func resolveContainer(_ bundleID: String) -> String? {
        if let c = container { return c }
        if layer == .kernel {
            var err: NSString?
            if let p = MCMActivateContainerPath(2, bundleID, false, &err) {
                note("MCMActivateContainerPath → \(p)")
                container = p
                return p
            }
            note("MCM err → \(err ?? "-")")
        }
        return nil
    }

    @discardableResult
    func grant(_ path: String) -> Bool {
        if layer == .kernel {
            let handle = path.withCString { ptr in
                bad_query(UnsafeMutablePointer(mutating: ptr), true, nil, false)
            }
            note("bad_query(\(path.suffix(48))) → \(handle)")
            if handle >= 0 { return true }
            if sandboxActive { return true }
        }
        let g = hd_grant(path)
        let ok = (g?["ok"] as? Bool) ?? false
        if !ok { note("hd_grant fail \(path.suffix(48))") }
        return ok
    }

    func entries(_ path: String) -> [[String: Any]] {
        if path.isEmpty { return [] }
        grant(path)
        if let names = try? FileManager.default.contentsOfDirectory(atPath: path) {
            var out: [[String: Any]] = []
            for n in names.sorted() {
                let full = path + "/" + n
                var isDir: ObjCBool = false
                FileManager.default.fileExists(atPath: full, isDirectory: &isDir)
                let attrs = try? FileManager.default.attributesOfItem(atPath: full)
                let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
                out.append(["name": n, "isDirectory": isDir.boolValue, "size": size])
            }
            return out
        }
        return (hd_list(path)?["entries"] as? [[String: Any]]) ?? []
    }

    func read(_ path: String, _ max: Int = 4096) -> Data? {
        grant(path)
        if let d = FileManager.default.contents(atPath: path) { return d.prefix(max) }
        return hd_read(path, 0, UInt64(max))?["data"] as? Data
    }

    func write(_ data: Data, to path: String) throws {
        let dir = (path as NSString).deletingLastPathComponent
        grant(dir)
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    func status(_ path: String) -> Bool {
        grant(path)
        if FileManager.default.fileExists(atPath: path) { return true }
        return (hd_status(path)?["ok"] as? Bool) ?? false
    }
}
