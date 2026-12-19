//
//  AppModel.swift
//  Trạng thái trung tâm của app.
//

import Foundation
import SwiftUI
import Combine

final class AppModel: ObservableObject {
    let log = LogStore()

    @Published var device: DeviceInfo = DeviceInfo.current()
    @Published var selectedBundleID: String = "com.garena.ffvn"
    @Published var installed: [String: InstalledApp] = [:]

    @Published var busyLabel: String? = nil
    @Published var access: AccessOutcome? = nil
    @Published var containerRoot: String? = nil
    @Published var assetIndexer: AssetIndexerHit? = nil
    @Published var patchStateLabel: String = "—"
    @Published var appliedPatchID: String? = nil

    @Published var steps: [StepRecord] = []
    @Published var diagnosticsRunning = false
    @Published var backendOrder: [BackendKind] = BackendCoordinator.shared.order
    @Published var forceRunExploit: Bool = false

    @Published var banner: String? = nil

    private let queue = DispatchQueue(label: "phantom.work", qos: .userInitiated)
    private var hotdogInstallLogged = false

    var selectedTarget: GameTarget {
        GameTarget.by(id: selectedBundleID) ?? GameTarget.all[0]
    }

    var isBusy: Bool { busyLabel != nil }

    // MARK: - init

    init() {
        log.info("PHANTOM AIM khởi động")
        log.info("thiết bị \(device.machine) · iOS \(device.os) · build \(device.build)")
        refreshInstalled()
        refreshPatchState()
    }

    // MARK: - refresh

    func refreshDevice() {
        device = DeviceInfo.current()
    }

    func refreshInstalled() {
        queue.async {
            var map: [String: InstalledApp] = [:]
            for target in GameTarget.all {
                map[target.id] = InstalledApp.query(target.id)
            }
            DispatchQueue.main.async {
                self.installed = map
                for target in GameTarget.all {
                    let app = map[target.id]
                    if app?.installed == true {
                        self.log.ok("\(target.name): đã cài \(app?.versionLabel ?? "")")
                    } else {
                        self.log.info("\(target.name): chưa cài")
                    }
                }
            }
        }
    }

    func select(bundleID: String) {
        guard bundleID != selectedBundleID else { return }
        selectedBundleID = bundleID
        log.info("chọn game: \(GameTarget.by(id: bundleID)?.name ?? bundleID)")
        // Đổi game thì phải resolve lại container.
        containerRoot = nil
        assetIndexer = nil
        access = nil
        refreshPatchState()
    }

    func refreshPatchState() {
        guard let hit = assetIndexer else {
            appliedPatchID = nil
            patchStateLabel = "chưa resolve"
            return
        }
        DispatchQueue.main.async {
            let state = PatchEngine.shared.state(for: hit)
            self.patchStateLabel = state.label
            if case .applied(let id) = state {
                self.appliedPatchID = id
            } else if case .drift(let id) = state {
                self.appliedPatchID = id
            } else {
                self.appliedPatchID = nil
            }
        }
    }

    // MARK: - activate

    func activateAccess() {
        guard !isBusy else { return }
        refreshDevice()
        let target = selectedBundleID
        let hint = installed[target]?.dataContainer
        let force = forceRunExploit
        busyLabel = "Đang kích hoạt truy cập…"
        steps.removeAll()
        log.info("── kích hoạt truy cập cho \(target) ──")

        queue.async {
            let outcome = BackendCoordinator.shared.activate(
                bundleID: target,
                hint: hint,
                force: force,
                log: { kind, text in
                    if kind == .raw { self.log.raw(text) } else { self.log.add(kind, text) }
                },
                step: { rec in
                    DispatchQueue.main.async { self.steps.append(rec) }
                })

            DispatchQueue.main.async {
                self.access = outcome
                self.busyLabel = nil
                if outcome.ok, let root = outcome.containerRoot {
                    self.containerRoot = root
                    self.log.ok("container: \(root)")
                    let hit = ContainerLocator.findAssetIndexer(
                        root: root, bundleID: target,
                        log: { kind, text in self.log.add(kind, text) })
                    self.assetIndexer = hit
                    self.refreshPatchState()
                    self.banner = hit == nil
                        ? "Đã mở container nhưng chưa thấy bundle bảng xương"
                        : "Sẵn sàng — đã thấy assetindexer.*"
                } else {
                    self.containerRoot = nil
                    self.assetIndexer = nil
                    self.refreshPatchState()
                    self.banner = "Chưa mở được container: \(outcome.note)"
                }
            }
        }
    }

    func resetAccess() {
        access = nil
        containerRoot = nil
        assetIndexer = nil
        patchStateLabel = "—"
        appliedPatchID = nil
        steps.removeAll()
        log.info("đã đặt lại trạng thái truy cập")
    }

    // MARK: - patch

    func apply(patch: PatchDef) {
        guard !isBusy else { return }
        guard let hit = assetIndexer else {
            banner = "Chưa resolve được file game"
            return
        }
        busyLabel = "Đang áp \(patch.title)…"
        queue.async {
            do {
                try PatchEngine.shared.apply(patch: patch, hit: hit,
                                             log: { k, t in self.log.add(k, t) })
                DispatchQueue.main.async {
                    self.banner = "Đã áp \(patch.title)"
                    self.busyLabel = nil
                    self.refreshPatchState()
                }
            } catch {
                DispatchQueue.main.async {
                    self.log.err(error.localizedDescription)
                    self.banner = error.localizedDescription
                    self.busyLabel = nil
                    self.refreshPatchState()
                }
            }
        }
    }

    func restore() {
        guard !isBusy, let hit = assetIndexer else { return }
        busyLabel = "Đang khôi phục…"
        queue.async {
            do {
                try PatchEngine.shared.restore(hit: hit, log: { k, t in self.log.add(k, t) })
                DispatchQueue.main.async {
                    self.banner = "Đã khôi phục bản gốc"
                    self.busyLabel = nil
                    self.refreshPatchState()
                }
            } catch {
                DispatchQueue.main.async {
                    self.log.err(error.localizedDescription)
                    self.banner = error.localizedDescription
                    self.busyLabel = nil
                    self.refreshPatchState()
                }
            }
        }
    }

    // MARK: - diagnostics

    func runDiagnostics() {
        guard !diagnosticsRunning else { return }
        diagnosticsRunning = true
        steps.removeAll()
        refreshDevice()
        log.info("── chẩn đoán toàn chuỗi ──")

        let target = selectedBundleID
        let hint = installed[target]?.dataContainer
        let force = forceRunExploit

        queue.async {
            let device = DeviceInfo.current()
            let facts: [String: Any] = [
                "machine": device.machine,
                "os": device.os,
                "build": device.build,
                "soc": device.socFamily
            ]
            self.recordStep(title: "thiết bị",
                            ok: true,
                            detail: "\(device.machine) · iOS \(device.os) · \(device.build)",
                            raw: self.json(facts))

            // app đã cài
            for t in GameTarget.all {
                let app = InstalledApp.query(t.id)
                self.recordStep(title: "LSApplicationWorkspace · \(t.badge)",
                                ok: app.installed,
                                detail: app.installed ? "\(app.name ?? "") \(app.versionLabel)" : "chưa cài",
                                raw: app.dataContainer ?? app.error ?? "")
            }

            // 3105
            let kernel = BackendCoordinator.shared.kernel
            if ExploitPolicy.isVendorSupported(device) || force {
                _ = kernel.activate(bundleID: target, hint: hint, force: force,
                                    log: { k, t in self.log.add(k, t) },
                                    step: { rec in self.recordStep(rec) })
            } else {
                self.recordStep(title: "3105 · bỏ qua",
                                ok: false,
                                detail: ExploitPolicy.reason(device),
                                raw: "Không gọi để tránh longjmp vô ích. Bật \"ép chạy\" nếu muốn thử.")
            }

            // hotd0g
            _ = BackendCoordinator.shared.hotdog.activate(
                bundleID: target, hint: hint, force: force,
                log: { k, t in self.log.add(k, t) },
                step: { rec in self.recordStep(rec) })

            // container hiện tại
            if let root = self.containerRoot {
                self.recordStep(title: "container", ok: true, detail: root, raw: "")
            }

            DispatchQueue.main.async {
                self.diagnosticsRunning = false
            }
        }
    }

    private func recordStep(_ rec: StepRecord) {
        DispatchQueue.main.async { self.steps.append(rec) }
    }

    private func recordStep(title: String, ok: Bool, detail: String, raw: String) {
        recordStep(StepRecord(title: title, ok: ok, detail: detail, raw: raw))
    }

    private func json(_ object: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object,
                                                     options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "\(object)" }
        return text
    }

    // MARK: - logs

    func exportLog() {
        if let url = log.exportToDocuments() {
            banner = "Đã xuất nhật ký: \(url.lastPathComponent)"
            log.ok("xuất nhật ký → \(url.lastPathComponent)")
        } else {
            banner = "Xuất nhật ký thất bại"
        }
    }

    func exportDiagnostics() {
        let header = "PHANTOM AIM — chẩn đoán\n\(Date())\n\n"
        let body = steps.map { step -> String in
            let status = step.ok ? "OK  " : "FAIL"
            var text = "[\(status)] \(step.title)\n        \(step.detail)"
            if !step.raw.isEmpty {
                text += "\n" + step.raw.split(separator: "\n").map { "        | \($0)" }.joined(separator: "\n")
            }
            return text
        }.joined(separator: "\n\n")

        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = docs.appendingPathComponent("phantom-diagnostic-\(Int(Date().timeIntervalSince1970)).txt")
        do {
            try (header + body + "\n\n--- log ---\n" + log.snapshotText())
                .write(to: url, atomically: true, encoding: .utf8)
            banner = "Đã xuất chẩn đoán: \(url.lastPathComponent)"
        } catch {
            banner = "Xuất chẩn đoán thất bại"
        }
    }
}
