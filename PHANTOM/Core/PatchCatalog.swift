//
//  PatchCatalog.swift
//  Sáu gói bundle nhúng sẵn (FF VN). Bundle thô 46.192 B — đúng bằng assetindexer gốc.
//

import Foundation
import CryptoKit

struct PatchDef: Identifiable, Hashable {
    let id: String
    let title: String
    let note: String
    let resource: String
    let risk: RiskLevel

    enum RiskLevel: String {
        case control = "đối chứng"
        case medium = "vừa"
        case high = "cao"
    }

    static let all: [PatchDef] = [
        PatchDef(id: "aim_ctrl", title: "CONTROL",
                 note: "Không thay đổi gì — dùng để kiểm tra đường ghi file có sống.",
                 resource: "aim_ctrl", risk: .control),
        PatchDef(id: "aim_drag", title: "AIM DRAG",
                 note: "Phình vùng hút của tâm ngắm thêm 100%.",
                 resource: "aim_drag", risk: .medium),
        PatchDef(id: "aim_head", title: "AIM HEAD",
                 note: "Dời điểm hút lên 0.40 m.",
                 resource: "aim_head", risk: .medium),
        PatchDef(id: "aim_body", title: "AIM BODY",
                 note: "Toàn bộ 48 xương phóng +15%.",
                 resource: "aim_body", risk: .high),
        PatchDef(id: "head_max", title: "HEAD MAX",
                 note: "Riêng xương đầu phóng +60%.",
                 resource: "head_max", risk: .high),
        PatchDef(id: "aim_neck", title: "AIM NECK",
                 note: "Riêng xương cổ phóng +60%.",
                 resource: "aim_neck", risk: .high)
    ]

    static func by(id: String) -> PatchDef? {
        all.first { $0.id == id }
    }

    private static var byteCache: [String: Data] = [:]
    private static var shaCache: [String: String] = [:]

    func data() -> Data? {
        if let cached = PatchDef.byteCache[id] { return cached }
        guard let url = Bundle.main.url(forResource: resource, withExtension: "dat"),
              let loaded = try? Data(contentsOf: url) else { return nil }
        PatchDef.byteCache[id] = loaded
        return loaded
    }

    var sizeBytes: Int {
        data()?.count ?? 0
    }

    var sha256: String {
        if let cached = PatchDef.shaCache[id] { return cached }
        guard let d = data() else { return "—" }
        let digest = SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
        PatchDef.shaCache[id] = digest
        return digest
    }

    var shortSha: String {
        String(sha256.prefix(10))
    }

    var sizeLabel: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }
}

enum Hashing {
    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func sha256File(_ path: String) -> String? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        return sha256(data)
    }
}
