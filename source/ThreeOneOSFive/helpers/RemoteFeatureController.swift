import Foundation
import Combine

final class RemoteFeatureController: ObservableObject {
    static let shared = RemoteFeatureController()

    @Published private(set) var manifestRevision = 0
    @Published private(set) var isLoaded = false
    @Published private(set) var features: [FeatureDefinition] = []

    private var session = URLSession.shared

    private init() {}

    var availablePackageIDs: [String] {
        features.filter(\.enabled).map(\.id)
    }

    func load() async {
        guard !isLoaded else { return }
        do {
            var request = URLRequest(url: GamePatchConfig.manifestURL)
            request.timeoutInterval = GamePatchConfig.manifestTimeout
            let (data, _) = try await session.data(for: request)
            let manifest = try JSONDecoder().decode(RemoteFeatureManifest.self, from: data)
            await MainActor.run {
                manifestRevision = manifest.revision
                features = manifest.features
                isLoaded = true
                UserDefaults.standard.set(manifest.revision, forKey: GamePatchConfig.featureManifestKey)
                log("remote: loaded \(manifest.features.count) features (rev \(manifest.revision))")
            }
        } catch {
            log("remote: feature manifest unavailable — \(error.localizedDescription)")
        }
    }

    func mergeIntoLocal(for game: SupportedGame, controller: some ObservableObject) {
        let merged = Set(UserDefaults.standard.stringArray(forKey: game.bundledPatchIDsKey) ?? [])
            .union(availablePackageIDs)
        UserDefaults.standard.set(Array(merged), forKey: game.bundledPatchIDsKey)
    }
}
