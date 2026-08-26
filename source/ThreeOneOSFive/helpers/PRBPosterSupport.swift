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
//  - INFERRED: exact API surface. Resolution/validation delegates to
//    WallpaperLayoutScanner.scan so there is a single source of truth.
//

/// The PosterBoard extension data store inside a PosterBoard container.
/// Resolving an instance validates the container and produces the active
/// generation layout.
final class PRBPosterExtensionDataStore {
    let containerURL: URL
    let layout: WallpaperPosterLayout

    init?(containerURL: URL, rootValidator: WallpaperLayoutScanner.RootValidator) {
        guard let layout = try? WallpaperLayoutScanner.scan(
            containerURL: containerURL,
            rootValidator: rootValidator
        ) else {
            return nil
        }
        self.containerURL = containerURL.standardizedFileURL
        self.layout = layout
    }

    var storeURL: URL { layout.storeURL }
    var generation: String { layout.generation }
    var descriptorCount: Int { layout.extensionDescriptorDirectories.count }

    /// Photos-library-backed poster provider descriptor directory, if this
    /// store carries one (video-capable wallpapers).
    func photosPosterProvider() -> PhotosPosterProvider? {
        layout.extensionDescriptorDirectories[PhotosPosterProvider.extensionIdentifier].map {
            PhotosPosterProvider(extensionIdentifier: PhotosPosterProvider.extensionIdentifier,
                                 descriptorDirectory: $0)
        }
    }
}

/// Photos-library-backed poster provider (video-capable wallpapers).
struct PhotosPosterProvider: Equatable {
    static let extensionIdentifier = "com.apple.PhotosUIPrivate.PhotosPosterProvider"

    let extensionIdentifier: String
    let descriptorDirectory: URL
}
