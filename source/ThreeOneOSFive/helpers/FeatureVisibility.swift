import Foundation

/// Tab visibility policy driven by the Home dashboard "Features" toggles.
///
/// Evidence:
/// - CONFIRMED: `dashboard.features_footer` = "Turn on Cleaner or Wallpapers to
///   show it in the app navigation." — toggles control tab presence.
/// - CONFIRMED: five tabs exist (tab.home/files/patches/cleaner/wallpapers).
/// - INFERRED: raw UserDefaults key strings are not embedded in the original
///   binary; stable keys chosen here.
struct FeatureVisibility {
    static let cleanerStorageKey = "features.cleaner.enabled"
    static let wallpapersStorageKey = "features.wallpapers.enabled"

    let cleanerEnabled: Bool
    let wallpapersEnabled: Bool
    let wallpapersSupported: Bool

    var visibleSections: [AppSection] {
        AppSection.allCases.filter { isVisible($0) }
    }

    func isVisible(_ section: AppSection) -> Bool {
        switch section {
        case .home, .files, .patches:
            return true
        case .cleaner:
            return cleanerEnabled
        case .wallpapers:
            return wallpapersSupported && wallpapersEnabled
        }
    }
}
