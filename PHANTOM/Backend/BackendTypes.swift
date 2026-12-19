//
//  BackendTypes.swift
//

import Foundation

enum BackendKind: String, CaseIterable, Identifiable, Codable {
    case kernel = "kernel3105"
    case hotdog = "hotd0g"
    case none = "none"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .kernel: return "3105 · kernel"
        case .hotdog: return "hotd0g · XPC"
        case .none: return "Không có"
        }
    }

    var subtitle: String {
        switch self {
        case .kernel: return "kexploit_opa334 → sandbox_escape → MCM → bad_query"
        case .hotdog: return "VoiceShortcuts XPC → bookmark → sandbox extension"
        case .none: return "chưa kích hoạt"
        }
    }
}

struct StepRecord: Identifiable {
    let id = UUID()
    let at = Date()
    let title: String
    let ok: Bool
    let detail: String
    let raw: String
}

struct AccessOutcome {
    var ok: Bool = false
    var backend: BackendKind = .none
    var containerRoot: String? = nil
    var source: String = "—"
    var note: String = ""

    static func failure(_ note: String, backend: BackendKind) -> AccessOutcome {
        AccessOutcome(ok: false, backend: backend, containerRoot: nil, source: "—", note: note)
    }
}

protocol ContainerBackend: AnyObject {
    var kind: BackendKind { get }
    /// Chạy toàn bộ chuỗi, trả về kết quả. Phải gọi trên luồng nền.
    func activate(bundleID: String,
                  hint: String?,
                  force: Bool,
                  log: @escaping (LogKind, String) -> Void,
                  step: @escaping (StepRecord) -> Void) -> AccessOutcome
}

/// Chuỗi log nội bộ của hotd0g → hàng đợi chung.
final class HotdogLogBus {
    static let shared = HotdogLogBus()
    var sink: ((String) -> Void)?
    private init() {}
}
