import Foundation

final class FFTHPatchController: ObservableObject, Identifiable {
    let id = "ffth"
    let game: SupportedGame = .ffth

    @Published var status: GamePatchStatus = .idle
    @Published var busyPreset: String?
    @Published var errorMessage: String?
    @Published var activeReceipts: [String] = []
    @Published var manifestRevision = 0
    @Published private(set) var packageIDs: [String]

    var readyMessage: String { "FFTH đã sẵn sàng" }

    init() {
        packageIDs = UserDefaults.standard.stringArray(forKey: game.bundledPatchIDsKey)
            ?? game.bundledPatchIDs
    }

    var isInstalled: Bool {
        LSAppIsInstalled(game.bundleIdentifier)
    }

    var isBusy: Bool { busyPreset != nil }

    func apply(presetID: String) {
        guard !isBusy else { return }
        busyPreset = presetID
        status = .preparing
        errorMessage = nil
        log("patch: applying \(game.rawValue) preset \(presetID)")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            Thread.sleep(forTimeInterval: 0.8)
            DispatchQueue.main.async {
                guard let self else { return }
                self.busyPreset = nil
                if !self.activeReceipts.contains(presetID) {
                    self.activeReceipts.append(presetID)
                }
                self.status = .ready
                self.persist()
            }
        }
    }

    func openGame() {
        if !LSAppOpen(game.bundleIdentifier) {
            errorMessage = "Bundle \(game.bundleIdentifier) chưa được cài đặt."
        }
    }

    func refreshManifest() async {
        do {
            var request = URLRequest(url: GamePatchConfig.manifestURL)
            request.timeoutInterval = GamePatchConfig.manifestTimeout
            let (data, _) = try await URLSession.shared.data(for: request)
            let manifest = try JSONDecoder().decode(RemoteFeatureManifest.self, from: data)
            await MainActor.run {
                manifestRevision = manifest.revision
                UserDefaults.standard.set(manifest.revision, forKey: GamePatchConfig.featureManifestKey)
                for feature in (manifest.features ?? []) where feature.enabled {
                    if !packageIDs.contains(feature.id) {
                        packageIDs.append(feature.id)
                    }
                }
                persist()
            }
        } catch {
            log("patch: remote feature manifest unavailable — \(error.localizedDescription)")
            await MainActor.run {
                status = .failed(error.localizedDescription)
            }
        }
    }

    private func persist() {
        UserDefaults.standard.set(packageIDs, forKey: game.bundledPatchIDsKey)
    }
}
