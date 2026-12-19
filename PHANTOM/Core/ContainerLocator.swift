//
//  ContainerLocator.swift
//  Dò container dữ liệu của game + tìm file bảng xương assetindexer.*
//

import Foundation

enum ContainerLocateError: LocalizedError {
    case noAccess(String)
    case notFound(String)

    var errorDescription: String? {
        switch self {
        case .noAccess(let detail): return "không đọc được thư mục container (\(detail))"
        case .notFound(let detail): return "không tìm thấy container (\(detail))"
        }
    }
}

struct AssetIndexerHit {
    var path: String
    var size: Int
    var area: String        // Compulsory / Optional / deep-scan
    var bundleID: String
}

enum ContainerLocator {
    static let applicationsRoot = "/private/var/mobile/Containers/Data/Application"
    static let metadataName = ".com.apple.mobile_container_manager.metadata.plist"

    // MARK: - metadata

    static func metadataIdentifier(forContainer path: String) -> String? {
        let p = (path as NSString).appendingPathComponent(metadataName)
        guard let dict = NSDictionary(contentsOfFile: p) else { return nil }
        return dict["MCMMetadataIdentifier"] as? String
    }

    static func containerLooksValid(path: String, bundleID: String) -> Bool {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        if let meta = metadataIdentifier(forContainer: path) {
            return meta == bundleID
        }
        // Không đọc được metadata (chưa có quyền) thì chỉ coi là hợp lệ nếu đường dẫn do
        // LSApplicationWorkspace trả về — nơi gọi tự quyết định.
        return true
    }

    // MARK: - resolve

    static func resolveRoot(bundleID: String,
                            hint: String?,
                            log: (LogKind, String) -> Void) throws -> (root: String, source: String) {
        let fm = FileManager.default

        if let hint = hint, !hint.isEmpty {
            if containerLooksValid(path: hint, bundleID: bundleID) {
                log(.ok, "container theo LSApplicationWorkspace: \(hint)")
                return (hint, "LSApplicationWorkspace")
            } else {
                log(.warn, "đường dẫn gợi ý không dùng được: \(hint)")
            }
        }

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: applicationsRoot, isDirectory: &isDir), isDir.boolValue else {
            let err = errno
            throw ContainerLocateError.noAccess(
                "\(applicationsRoot): \(PTErrnoString(err))")
        }

        let entries: [String]
        do {
            entries = try fm.contentsOfDirectory(atPath: applicationsRoot)
        } catch {
            throw ContainerLocateError.noAccess("\(applicationsRoot): \(error.localizedDescription)")
        }

        log(.info, "quét \(entries.count) container trong \(applicationsRoot)")

        var candidates: [String] = []
        for uuid in entries where !uuid.hasPrefix(".") {
            let full = (applicationsRoot as NSString).appendingPathComponent(uuid)
            if let meta = metadataIdentifier(forContainer: full) {
                if meta == bundleID {
                    log(.ok, "khớp metadata: \(uuid) → \(bundleID)")
                    return (full, "quét metadata (\(uuid))")
                }
            } else {
                candidates.append(full)
            }
        }

        if entries.isEmpty {
            throw ContainerLocateError.noAccess("thư mục rỗng hoặc bị sandbox chặn")
        }
        if !candidates.isEmpty {
            log(.warn, "\(candidates.count) container không đọc được metadata — chưa đủ quyền")
        }
        throw ContainerLocateError.notFound("không container nào mang \(metadataName) = \(bundleID)")
    }

    // MARK: - assetindexer

    static func findAssetIndexer(root: String, bundleID: String,
                                 log: (LogKind, String) -> Void) -> AssetIndexerHit? {
        let fm = FileManager.default
        let docs = (root as NSString).appendingPathComponent("Documents")

        let ordered = [
            "\(docs)/contentcache/Compulsory/ios/gameassetbundles/avatar",
            "\(docs)/contentcache/Compulsory/ios/gameassetbundles",
            "\(docs)/contentcache/Optional/ios/gameassetbundles",
            "\(docs)/contentcache/Optional/ios/gameassetbundles/avatar"
        ]

        for area in ordered {
            if let hit = firstAssetIndexer(in: area, bundleID: bundleID, area: label(for: area), depth: 1) {
                log(.ok, "assetindexer: \(hit.path) (\(hit.size) B)")
                return hit
            }
        }

        log(.info, "không có trong đường dẫn chuẩn — quét sâu Documents")
        if let hit = deepScan(docs, bundleID: bundleID, maxDepth: 7) {
            log(.ok, "assetindexer (quét sâu): \(hit.path) (\(hit.size) B)")
            return hit
        }
        log(.warn, "không thấy bundle bảng xương (assetindexer.*)")
        return nil
    }

    private static func label(for path: String) -> String {
        if path.contains("/Compulsory/") { return "Compulsory" }
        if path.contains("/Optional/") { return "Optional" }
        return "khác"
    }

    private static func firstAssetIndexer(in dir: String, bundleID: String,
                                          area: String, depth: Int) -> AssetIndexerHit? {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { return nil }
        let matches = entries.filter { $0.hasPrefix("assetindexer") }.sorted()
        for name in matches {
            let full = (dir as NSString).appendingPathComponent(name)
            if let size = fileSize(full) {
                return AssetIndexerHit(path: full, size: size, area: area, bundleID: bundleID)
            }
        }
        if depth > 0 {
            for name in entries {
                let full = (dir as NSString).appendingPathComponent(name)
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue {
                    if let hit = firstAssetIndexer(in: full, bundleID: bundleID, area: area, depth: depth - 1) {
                        return hit
                    }
                }
            }
        }
        return nil
    }

    private static func deepScan(_ dir: String, bundleID: String, maxDepth: Int) -> AssetIndexerHit? {
        let fm = FileManager.default
        guard maxDepth >= 0, let entries = try? fm.contentsOfDirectory(atPath: dir) else { return nil }
        for name in entries.sorted() where name.hasPrefix("assetindexer") {
            let full = (dir as NSString).appendingPathComponent(name)
            if let size = fileSize(full) {
                return AssetIndexerHit(path: full, size: size, area: "quét sâu", bundleID: bundleID)
            }
        }
        for name in entries.sorted() {
            let full = (dir as NSString).appendingPathComponent(name)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue {
                if let hit = deepScan(full, bundleID: bundleID, maxDepth: maxDepth - 1) {
                    return hit
                }
            }
        }
        return nil
    }

    static func fileSize(_ path: String) -> Int? {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        guard let type = attrs?[.type] as? FileAttributeType, type == .typeRegular else { return nil }
        return (attrs?[.size] as? NSNumber)?.intValue
    }
}
