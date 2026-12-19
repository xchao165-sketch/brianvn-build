//
//  PatchEngine.swift
//  Áp / khôi phục patch trên assetindexer.* — ghi tại chỗ, luôn giữ bản sao lưu gốc.
//

import Foundation

enum PatchEngineError: LocalizedError {
    case missingResource(String)
    case sizeMismatch(current: Int, patch: Int)
    case alreadyApplied
    case noBackup
    case writeFailed(String)
    case restoreFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name):
            return "thiếu dữ liệu patch (\(name).dat không có trong app)"
        case .sizeMismatch(let current, let patch):
            return "kích thước lệch: file game \(current) B, patch \(patch) B — bản game khác nên không áp"
        case .alreadyApplied:
            return "patch này đang áp sẵn rồi"
        case .noBackup:
            return "chưa có bản sao lưu gốc để khôi phục"
        case .writeFailed(let detail):
            return "ghi thất bại: \(detail)"
        case .restoreFailed(let detail):
            return "khôi phục thất bại: \(detail)"
        }
    }
}

struct AppliedRecord: Codable, Identifiable {
    var id: String { "\(bundleID)|\(targetPath)" }
    let bundleID: String
    let patchID: String
    let targetPath: String
    let backupPath: String
    let originalSha: String
    let patchSha: String
    let appliedAt: Date
    let originalSize: Int
}

final class PatchEngine {
    static let shared = PatchEngine()

    private let fm = FileManager.default

    var root: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("PHANTOM", isDirectory: true)
    }

    var backupsRoot: URL { root.appendingPathComponent("Backups", isDirectory: true) }
    var manifestURL: URL { root.appendingPathComponent("applied.json") }

    init() {
        try? fm.createDirectory(at: backupsRoot, withIntermediateDirectories: true)
    }

    // MARK: - manifest

    func records() -> [AppliedRecord] {
        guard let data = try? Data(contentsOf: manifestURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([AppliedRecord].self, from: data)) ?? []
    }

    func record(bundleID: String) -> AppliedRecord? {
        records().first { $0.bundleID == bundleID }
    }

    func record(targetPath: String) -> AppliedRecord? {
        records().first { $0.targetPath == targetPath }
    }

    private func save(_ list: [AppliedRecord]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(list)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        try data.write(to: manifestURL, options: .atomic)
    }

    private func upsert(_ record: AppliedRecord) throws {
        var list = records().filter { $0.targetPath != record.targetPath }
        list.append(record)
        try save(list)
    }

    private func remove(targetPath: String) throws {
        let list = records().filter { $0.targetPath != targetPath }
        try save(list)
    }

    // MARK: - state

    /// Trạng thái thực tế của file so với patch đang ghi nhận.
    func state(for hit: AssetIndexerHit) -> PatchState {
        if let rec = record(targetPath: hit.path) {
            if let currentSha = Hashing.sha256File(hit.path), currentSha == rec.patchSha {
                return .applied(rec.patchID)
            } else {
                return .drift(rec.patchID)   // game vừa update, file đã đổi
            }
        }
        if let currentSha = Hashing.sha256File(hit.path),
           let ctrl = PatchDef.by(id: "aim_ctrl"), currentSha == ctrl.sha256 {
            return .clean
        }
        return .unknown
    }

    enum PatchState {
        case clean
        case applied(String)
        case drift(String)
        case unknown

        var label: String {
            switch self {
            case .clean: return "Gốc"
            case .applied(let id): return "Đang áp: \(PatchDef.by(id: id)?.title ?? id)"
            case .drift(let id): return "Lệch (\(PatchDef.by(id: id)?.title ?? id))"
            case .unknown: return "Chưa rõ"
            }
        }
    }

    // MARK: - apply

    @discardableResult
    func apply(patch: PatchDef, hit: AssetIndexerHit,
               log: (LogKind, String) -> Void) throws -> AppliedRecord {
        guard let patchData = patch.data(), !patchData.isEmpty else {
            throw PatchEngineError.missingResource(patch.resource)
        }
        log(.info, "patch \(patch.title): \(patchData.count) B / sha \(patch.shortSha)…")

        guard let fileData = try? Data(contentsOf: URL(fileURLWithPath: hit.path)) else {
            throw PatchEngineError.writeFailed("không đọc được file đích")
        }
        if fileData.count != patchData.count {
            throw PatchEngineError.sizeMismatch(current: fileData.count, patch: patchData.count)
        }
        let fileSha = Hashing.sha256(fileData)
        if fileSha == patch.sha256 {
            throw PatchEngineError.alreadyApplied
        }

        // Sao lưu gốc — chỉ tạo một lần, giữ nguyên bản gốc thật.
        let backupDir = backupsRoot.appendingPathComponent(hit.bundleID, isDirectory: true)
        try fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
        let fileName = (hit.path as NSString).lastPathComponent
        let backupURL = backupDir.appendingPathComponent("\(fileName).\(String(fileSha.prefix(10))).bak")

        if !fm.fileExists(atPath: backupURL.path) {
            try fileData.write(to: backupURL, options: .atomic)
            log(.ok, "đã sao lưu gốc → \(backupURL.lastPathComponent)")
        } else {
            log(.info, "dùng lại bản sao lưu: \(backupURL.lastPathComponent)")
        }

        var error: NSError?
        let wrote = PTWriteInPlace(hit.path, patchData, &error)
        if !wrote {
            throw PatchEngineError.writeFailed(error?.localizedDescription ?? "unknown")
        }

        guard let after = Hashing.sha256File(hit.path), after == patch.sha256 else {
            throw PatchEngineError.writeFailed("ghi xong nhưng sha không khớp")
        }
        log(.ok, "ghi tại chỗ xong, sha khớp \(String(after.prefix(10)))…")

        let record = AppliedRecord(bundleID: hit.bundleID,
                                   patchID: patch.id,
                                   targetPath: hit.path,
                                   backupPath: backupURL.path,
                                   originalSha: fileSha,
                                   patchSha: patch.sha256,
                                   appliedAt: Date(),
                                   originalSize: fileData.count)
        try upsert(record)
        log(.ok, "đã ghi nhận patch \(patch.title) cho \(hit.bundleID)")
        return record
    }

    // MARK: - restore

    func restore(hit: AssetIndexerHit, log: (LogKind, String) -> Void) throws {
        guard let rec = record(targetPath: hit.path) else {
            throw PatchEngineError.noBackup
        }
        guard let backup = try? Data(contentsOf: URL(fileURLWithPath: rec.backupPath)) else {
            throw PatchEngineError.noBackup
        }
        if let currentSize = ContainerLocator.fileSize(hit.path), currentSize != backup.count {
            throw PatchEngineError.restoreFailed(
                "file hiện tại \(currentSize) B không khớp bản sao lưu \(backup.count) B")
        }
        var error: NSError?
        if !PTWriteInPlace(hit.path, backup, &error) {
            throw PatchEngineError.restoreFailed(error?.localizedDescription ?? "unknown")
        }
        if let sha = Hashing.sha256File(hit.path), sha != rec.originalSha {
            throw PatchEngineError.restoreFailed("sha sau khôi phục không khớp bản gốc")
        }
        try remove(targetPath: hit.path)
        log(.ok, "đã khôi phục bản gốc (\(String(rec.originalSha.prefix(10)))…)")
    }

    func forgetAll() {
        try? fm.removeItem(at: manifestURL)
    }
}
