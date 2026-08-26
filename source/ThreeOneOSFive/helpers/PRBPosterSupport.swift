import Foundation

//
//  PRBPosterSupport.swift
//  BRIANVN
//
//  PosterBoard wallpaper-store support.
//
//  Evidence:
//  - CONFIRMED: `PRBPosterExtensionDataStore` and `PhotosPosterProvider` type
//    names exist in the original binary; the store lives under
//    "Library/Application Support/PRBPosterExtensionDataStore" inside the
//    PosterBoard container; the Photos extension identifier is
//    "com.apple.PhotosUIPrivate.PhotosPosterProvider".
//  - INFERRED: exact API surface; behavior mirrors the scanner logic already
//    reconstructed from the wallpaper.* localization keys.
//

/// One generation of the PosterBoard extension data store inside a
/// PosterBoard container.
final class PRBPosterExtensionDataStore {
    let storeURL: URL
    let generation: String

    init(storeURL: URL, generation: String) {
        self.storeURL = storeURL
        self.generation = generation
    }

    /// Locates the newest valid generation store in a container, if present.
    static func locate(
        in containerURL: URL,
        fileManager: FileManager = .default
    ) -> PRBPosterExtensionDataStore? {
        let storeRoot = containerURL
            .appendingPathComponent(WallpaperLayoutScanner.storeRelativePath, isDirectory: true)
        guard fileManager.fileExists(atPath: storeRoot.path) else { return nil }
        guard let generations = try? fileManager.contentsOfDirectory(
            at: storeRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        let candidates = generations
            .filter { url in
                guard Int(url.lastPathComponent) != nil else { return false }
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                return values?.isDirectory == true && values?.isSymbolicLink != true
            }
            .sorted {
                (Int($0.lastPathComponent) ?? -1) > (Int($1.lastPathComponent) ?? -1)
            }
        guard let newest = candidates.first else { return nil }
        return PRBPosterExtensionDataStore(storeURL: newest, generation: newest.lastPathComponent)
    }

    /// Lists the extension descriptor directories inside this store,
    /// keyed by extension identifier (e.g. Collections / Photos / Mercury).
    func extensionDescriptorDirectories(
        fileManager: FileManager = .default
    ) throws -> [String: URL] {
        try WallpaperLayoutScanner.validateDirectory(storeURL, fileManager: fileManager)
        var result: [String: URL] = [:]
        let urls = try fileManager.contentsOfDirectory(
            at: storeURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        for url in urls {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
            guard values?.isDirectory == true else { continue }
            if let identifier = WallpaperPosterLayout.knownExtensionIdentifiers[url.lastPathComponent] {
                result[identifier] = url.appendingPathComponent(url.lastPathComponent, isDirectory: true)
            }
        }
        return result
    }
}

/// Photos-library-backed poster provider (video-capable wallpapers).
struct PhotosPosterProvider {
    static let extensionIdentifier = "com.apple.PhotosUIPrivate.PhotosPosterProvider"

    let store: PRBPosterExtensionDataStore

    /// Whether this store carries Photos provider descriptors (video support).
    var isAvailable: Bool {
        (try? store.extensionDescriptorDirectories()[Self.extensionIdentifier]) != nil
    }
}

private extension WallpaperPosterLayout {
    /// Maps on-disk directory names to their extension identifiers.
    /// Directory names are the reverse-DNS identifiers themselves.
    static var knownExtensionIdentifiers: [String: String] {
        [
            "com.apple.WallpaperKit.CollectionsPoster": "com.apple.WallpaperKit.CollectionsPoster",
            "com.apple.PhotosUIPrivate.PhotosPosterProvider": "com.apple.PhotosUIPrivate.PhotosPosterProvider",
            "com.apple.MercuryPoster": "com.apple.MercuryPoster",
        ]
    }
}
