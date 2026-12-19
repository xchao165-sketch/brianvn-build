//
//  FileBrowser.swift
//

import Foundation

struct FileEntry: Identifiable {
    let id = UUID()
    let name: String
    let path: String
    let isDir: Bool
    let size: Int64
    let modified: Date?

    var sizeLabel: String {
        isDir ? "—" : ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var dateLabel: String {
        guard let modified = modified else { return "—" }
        let f = DateFormatter()
        f.dateFormat = "dd/MM HH:mm"
        return f.string(from: modified)
    }
}

enum FileBrowserError: LocalizedError {
    case listFailed(String)
    case deleteFailed(String)
    case importFailed(String)

    var errorDescription: String? {
        switch self {
        case .listFailed(let d): return "không đọc được thư mục: \(d)"
        case .deleteFailed(let d): return "xoá thất bại: \(d)"
        case .importFailed(let d): return "nhập file thất bại: \(d)"
        }
    }
}

enum FileBrowser {
    static func list(_ dir: String) throws -> [FileEntry] {
        let fm = FileManager.default
        let names: [String]
        do {
            names = try fm.contentsOfDirectory(atPath: dir)
        } catch {
            throw FileBrowserError.listFailed(error.localizedDescription)
        }
        var out: [FileEntry] = []
        out.reserveCapacity(names.count)
        for name in names where !name.hasPrefix(".com.apple") || name.hasSuffix(".plist") {
            let full = (dir as NSString).appendingPathComponent(name)
            let attrs = try? fm.attributesOfItem(atPath: full)
            let type = attrs?[.type] as? FileAttributeType
            let isDir = (type == .typeDirectory)
            let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let modified = attrs?[.modificationDate] as? Date
            out.append(FileEntry(name: name, path: full, isDir: isDir, size: size, modified: modified))
        }
        out.sort { a, b in
            if a.isDir != b.isDir { return a.isDir && !b.isDir }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        return out
    }

    static func delete(_ path: String) throws {
        do {
            try FileManager.default.removeItem(atPath: path)
        } catch {
            throw FileBrowserError.deleteFailed(error.localizedDescription)
        }
    }

    @discardableResult
    static func importFile(from url: URL, into dir: String, overwrite: Bool = true) throws -> String {
        let fm = FileManager.default
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let dest = (dir as NSString).appendingPathComponent(url.lastPathComponent)
        if fm.fileExists(atPath: dest) && !overwrite {
            throw FileBrowserError.importFailed("file đã tồn tại")
        }
        do {
            if fm.fileExists(atPath: dest) {
                // Ghi đè tại chỗ nếu cùng kích thước (giữ inode), ngược lại thay file.
                let srcAttrs = try? fm.attributesOfItem(atPath: url.path)
                let dstAttrs = try? fm.attributesOfItem(atPath: dest)
                let srcSize = (srcAttrs?[.size] as? NSNumber)?.intValue
                let dstSize = (dstAttrs?[.size] as? NSNumber)?.intValue
                if let s = srcSize, let d = dstSize, s == d, let data = try? Data(contentsOf: url) {
                    var err: NSError?
                    if PTWriteInPlace(dest, data, &err) { return dest }
                    _ = err
                }
                try fm.removeItem(atPath: dest)
            }
            try fm.copyItem(at: url, to: URL(fileURLWithPath: dest))
            return dest
        } catch {
            throw FileBrowserError.importFailed(error.localizedDescription)
        }
    }

    static func freeSpaceLabel(for path: String) -> String {
        let url = URL(fileURLWithPath: path)
        guard let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let free = values.volumeAvailableCapacityForImportantUsage else {
            return "—"
        }
        return ByteCountFormatter.string(fromByteCount: free, countStyle: .file)
    }
}
