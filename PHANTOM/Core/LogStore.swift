//
//  LogStore.swift
//

import Foundation

enum LogKind: String {
    case info, ok, warn, err, raw

    var tag: String {
        switch self {
        case .info: return "·"
        case .ok: return "✓"
        case .warn: return "!"
        case .err: return "×"
        case .raw: return "›"
        }
    }
}

struct LogLine: Identifiable {
    let id = UUID()
    let at: Date
    let kind: LogKind
    let text: String
}

final class LogStore: ObservableObject {
    @Published private(set) var lines: [LogLine] = []
    private let limit = 5000
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    func add(_ kind: LogKind, _ text: String) {
        let line = LogLine(at: Date(), kind: kind, text: text)
        if Thread.isMainThread {
            append(line)
        } else {
            DispatchQueue.main.async { self.append(line) }
        }
    }

    func info(_ text: String) { add(.info, text) }
    func ok(_ text: String) { add(.ok, text) }
    func warn(_ text: String) { add(.warn, text) }
    func err(_ text: String) { add(.err, text) }

    /// Tách nhiều dòng raw (stdout của vendor) thành từng dòng log.
    func raw(_ block: String) {
        for line in block.split(separator: "\n", omittingEmptySubsequences: true) {
            add(.raw, String(line))
        }
    }

    private func append(_ line: LogLine) {
        lines.append(line)
        if lines.count > limit {
            lines.removeFirst(lines.count - limit)
        }
    }

    func clear() {
        if Thread.isMainThread {
            lines.removeAll()
        } else {
            DispatchQueue.main.async { self.lines.removeAll() }
        }
    }

    func snapshotText() -> String {
        lines.map { "\(formatter.string(from: $0.at))  [\($0.kind.rawValue.uppercased())]  \($0.text)" }
            .joined(separator: "\n")
    }

    @discardableResult
    func exportToDocuments() -> URL? {
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let stamp = Int(Date().timeIntervalSince1970)
        let url = docs.appendingPathComponent("phantom-log-\(stamp).txt")
        let header = "PHANTOM AIM — nhật ký\n\(Date())\n\n"
        do {
            try (header + snapshotText()).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
