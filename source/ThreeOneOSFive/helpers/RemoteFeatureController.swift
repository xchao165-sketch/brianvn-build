import Foundation
import Combine

/// A remotely-served patch feature entry.
///
/// Evidence:
/// - CONFIRMED: `FeatureDefinition` type name in the original binary.
/// - CONFIRMED: manifest cache key "remote.patch.featureManifest.v1" and
///   per-feature package storage prefix "remote.feature.packageIDs.".
/// - CONFIRMED fields (binary strings): id, title, detail, icon, file, enabled, url.
/// - INFERRED: exact JSON schema / optionality.
struct FeatureDefinition: Decodable, Identifiable {
    let id: String
    let title: String?
    let detail: String?
    let icon: String?
    let file: String?
    let url: URL?
    let enabled: Bool
}

/// Remote feature manifest served over HTTPS (ATS arbitrary loads enabled
/// in the original Info.plist).
///
/// Evidence:
/// - CONFIRMED fields: revision, features, packages/packageIDs, requiredVersion.
/// - INFERRED: exact optionality and updateURL field name.
struct RemoteFeatureManifest: Decodable {
    let revision: Int
    let requiredVersion: String?
    let updateURL: URL?
    let features: [FeatureDefinition]?
}

/// Authorization decision for a remote feature.
///
/// Evidence:
/// - CONFIRMED: `AuthorizationResponse` type name in the original binary.
/// - INFERRED: response shape.
struct AuthorizationResponse: Decodable {
    let allowed: Bool
    let reason: String?
}

/// Verification result for a downloaded remote package signature.
///
/// Evidence:
/// - CONFIRMED: `VerificationResponse` type name in the original binary.
/// - INFERRED: response shape.
struct VerificationResponse: Decodable {
    let ok: Bool
    let message: String?
}

/// Downloads a remote `.3105` patch package to a temporary location so it can
/// flow through the normal import pipeline.
///
/// Evidence:
/// - CONFIRMED: `RemotePatchPackageLoader` type name in the original binary;
///   document type/UTType for `.3105` packages; placeholder endpoint
///   https://example.com/file.bin.
/// - INFERRED: download mechanics.
final class RemotePatchPackageLoader {
    enum LoaderError: LocalizedError {
        case badURL
        case httpStatus(Int)

        var errorDescription: String? {
            switch self {
            case .badURL: return "remote: invalid package URL"
            case .httpStatus(let code): return "remote: package download failed — HTTP \(code)"
            }
        }
    }

    func download(packageAt url: URL, featureID: String) async throws -> URL {
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LoaderError.httpStatus(http.statusCode)
        }
        let safeID = featureID.replacingOccurrences(of: "/", with: "_")
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(safeID)-\(UUID().uuidString).3105")
        try data.write(to: destination, options: .atomic)
        log("remote: downloaded package \(featureID) (\(data.count) bytes)")
        return destination
    }
}

/// Loads and owns the remote feature manifest (the PROXY build's remote layer).
///
/// Evidence:
/// - CONFIRMED: `RemoteFeatureController` class name (ObjC-visible).
/// - CONFIRMED state properties: `_busyID`, `_remoteManifestRevision`.
final class RemoteFeatureController: ObservableObject {
    static let shared = RemoteFeatureController()

    @Published private(set) var manifestRevision = 0
    @Published private(set) var isLoaded = false
    @Published private(set) var features: [FeatureDefinition] = []
    @Published private(set) var busyID: String?
    @Published private(set) var requiresUpdate = false
    @Published private(set) var requiredVersion: String?
    @Published private(set) var updateURL: URL?

    private var session = URLSession.shared
    private let loader = RemotePatchPackageLoader()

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
            await MainActor.run { apply(manifest) }
        } catch {
            log("remote: feature manifest unavailable — \(error.localizedDescription)")
        }
    }

    /// Requests an authorization decision for a feature (INFERRED endpoint:
    /// GET <manifest-dir>/authorize?id=...).
    func authorization(for featureID: String) async -> AuthorizationResponse {
        var request = URLRequest(url: GamePatchConfig.manifestURL
            .deletingLastPathComponent()
            .appendingPathComponent("authorize")
            .appending(queryItems: [URLQueryItem(name: "id", value: featureID)]))
        request.timeoutInterval = GamePatchConfig.manifestTimeout
        guard busyID == nil else {
            return AuthorizationResponse(allowed: false, reason: "busy")
        }
        do {
            busyID = featureID
            defer { busyID = nil }
            let (data, _) = try await session.data(for: request)
            return try JSONDecoder().decode(AuthorizationResponse.self, from: data)
        } catch {
            // UNKNOWN: the original app's failure policy is not recoverable.
            // A conservative deny is safer than a permissive allow.
            log("remote: authorization denied for \(featureID) (\(error.localizedDescription))")
            return AuthorizationResponse(allowed: false, reason: "unavailable")
        }
    }

    /// Downloads a remote package and hands it to the normal import pipeline.
    func loadPackage(_ feature: FeatureDefinition) async throws -> URL {
        guard let url = feature.url else {
            throw RemotePatchPackageLoader.LoaderError.badURL
        }
        busyID = feature.id
        defer { busyID = nil }
        return try await loader.download(packageAt: url, featureID: feature.id)
    }

    // MARK: - Private

    private func apply(_ manifest: RemoteFeatureManifest) {
        manifestRevision = manifest.revision
        features = manifest.features ?? []
        isLoaded = true
        requiredVersion = manifest.requiredVersion
        updateURL = manifest.updateURL
        requiresUpdate = Self.isVersion(
            AppInfo.displayVersion,
            olderThan: manifest.requiredVersion
        )
        UserDefaults.standard.set(manifest.revision, forKey: GamePatchConfig.featureManifestKey)
        if requiresUpdate {
            log("remote: app version \(AppInfo.displayVersion) is below required \(manifest.requiredVersion ?? "?")")
        } else {
            log("remote: loaded \((manifest.features ?? []).count) features (rev \(manifest.revision))")
        }
    }

    /// Dotted version comparison ("1.2.10" > "1.2.9").
    private static func isVersion(_ current: String, olderThan required: String?) -> Bool {
        guard let required, !required.isEmpty else { return false }
        let currentParts = current.split(separator: ".").map { Int($0) ?? 0 }
        let requiredParts = required.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(currentParts.count, requiredParts.count)
        for index in 0..<count {
            let c = index < currentParts.count ? currentParts[index] : 0
            let r = index < requiredParts.count ? requiredParts[index] : 0
            if c != r { return c < r }
        }
        return false
    }
}
