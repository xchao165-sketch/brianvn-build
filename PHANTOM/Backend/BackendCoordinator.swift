//
//  BackendCoordinator.swift
//

import Foundation

final class BackendCoordinator {
    static let shared = BackendCoordinator()

    let kernel = KernelBackend()
    let hotdog = HotdogBackend()

    private let orderKey = "phantom.backend.order"

    var order: [BackendKind] {
        get {
            if let raw = UserDefaults.standard.stringArray(forKey: orderKey) {
                let parsed = raw.compactMap { BackendKind(rawValue: $0) }
                if !parsed.isEmpty { return parsed }
            }
            return [.kernel, .hotdog]
        }
        set {
            UserDefaults.standard.set(newValue.map { $0.rawValue }, forKey: orderKey)
        }
    }

    func backend(for kind: BackendKind) -> ContainerBackend? {
        switch kind {
        case .kernel: return kernel
        case .hotdog: return hotdog
        case .none: return nil
        }
    }

    func activate(bundleID: String,
                  hint: String?,
                  force: Bool = false,
                  log: @escaping (LogKind, String) -> Void,
                  step: @escaping (StepRecord) -> Void) -> AccessOutcome {

        var failures: [String] = []
        for kind in order {
            guard let backend = backend(for: kind) else { continue }
            log(.info, "── thử backend \(kind.title) ──")
            let outcome = backend.activate(bundleID: bundleID,
                                           hint: hint,
                                           force: force,
                                           log: log,
                                           step: step)
            if outcome.ok {
                log(.ok, "backend \(kind.title) thành công")
                return outcome
            }
            failures.append("\(kind.title): \(outcome.note)")
            log(.warn, "backend \(kind.title) thất bại — \(outcome.note)")
        }

        let summary = failures.isEmpty ? "không có backend nào chạy" : failures.joined(separator: " | ")
        return AccessOutcome(ok: false, backend: .none, containerRoot: nil,
                             source: "—", note: summary)
    }
}
