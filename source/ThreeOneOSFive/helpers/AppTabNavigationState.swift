import Combine
import Foundation

/// Wallpaper tab availability per iOS generation.
/// STRONGLY_INFERRED: matches upstream 3105 reference; consistent with the
/// binary's wallpaper subsystem strings.
enum WallpaperFeatureSupportPolicy {
    static func isSupported(major: Int) -> Bool {
        switch major {
        case 17, 18, 26, 27:
            return true
        default:
            return false
        }
    }
}

struct FileBrowserDestination: Hashable, Codable {
    let containerPath: String
    let startPath: String
    let title: String
    let bundleID: String?
}

struct FilesTabState: Identifiable, Equatable, Codable {
    let id: UUID
    var customTitle: String?
    var navigationPath: [FileBrowserDestination]

    func displayTitle(defaultTitle: String) -> String {
        customTitle ?? navigationPath.last?.title ?? defaultTitle
    }

    var currentPath: String? {
        navigationPath.last?.startPath
    }
}

struct FilesTabSession: Equatable, Codable {
    private(set) var tabs: [FilesTabState]
    private(set) var selectedTabID: UUID

    init(initialTabID: UUID = UUID()) {
        tabs = [FilesTabState(id: initialTabID, customTitle: nil, navigationPath: [])]
        selectedTabID = initialTabID
    }

    var activeTab: FilesTabState? {
        tabs.first { $0.id == selectedTabID }
    }

    mutating func setActiveNavigationPath(_ path: [FileBrowserDestination]) {
        guard let index = tabs.firstIndex(where: { $0.id == selectedTabID }) else { return }
        tabs[index].navigationPath = path
    }

    mutating func openTab(
        id: UUID = UUID(),
        navigationPath: [FileBrowserDestination] = []
    ) {
        tabs.append(FilesTabState(id: id, customTitle: nil, navigationPath: navigationPath))
        selectedTabID = id
    }

    mutating func selectTab(_ id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        selectedTabID = id
    }

    mutating func renameTab(_ id: UUID, to name: String) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        tabs[index].customTitle = trimmed.isEmpty ? nil : trimmed
    }

    mutating func closeTab(_ id: UUID, replacementID: UUID = UUID()) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        if tabs.count == 1 {
            tabs = [FilesTabState(id: replacementID, customTitle: nil, navigationPath: [])]
            selectedTabID = replacementID
            return
        }

        tabs.remove(at: index)
        if selectedTabID == id {
            selectedTabID = tabs[min(index, tabs.count - 1)].id
        }
    }

    mutating func closeOtherTabs(keeping id: UUID) {
        guard let keptTab = tabs.first(where: { $0.id == id }) else { return }
        tabs = [keptTab]
        selectedTabID = id
    }
}

/// Root navigation state for the bottom tab bar (compact) / sidebar (regular).
///
/// Evidence:
/// - CONFIRMED: `AppTabNavigationState` type name in the original binary.
/// - CONFIRMED: serialization keys recovered from the binary's coding metadata:
///   schemaVersion, selectedTab, filesTabs{tabs[{id, customTitle, navigationPath}], selectedTabID}.
final class AppTabNavigationState: ObservableObject {
    private static let storageKey = "app.tabNavigation.v1"
    private static let currentSchemaVersion = 1

    @Published var selectedTab: Int {
        didSet { persist() }
    }

    @Published var filesTabs: FilesTabSession {
        didSet { persist() }
    }

    private var isRestoring = false

    init(selectedTab: Int = AppSection.home.rawValue) {
        isRestoring = true
        defer { isRestoring = false }
        self.selectedTab = selectedTab
        self.filesTabs = FilesTabSession()
        restore()
    }

    func select(_ tab: Int) {
        guard AppSection(rawValue: tab) != nil else { return }
        selectedTab = tab
    }

    func setFilesTabs(_ session: FilesTabSession) {
        filesTabs = session
    }

    /// Keeps the selection valid when feature toggles remove tabs.
    func reconcileSelection(with visibility: FeatureVisibility) {
        if let section = AppSection(rawValue: selectedTab), visibility.isVisible(section) {
            return
        }
        selectedTab = AppSection.home.rawValue
    }

    // MARK: - Persistence (shape matches the original binary's coding keys)

    private struct Snapshot: Codable {
        let schemaVersion: Int
        let selectedTab: Int
        let filesTabs: FilesTabSession?
    }

    private func persist() {
        guard !isRestoring else { return }
        let snapshot = Snapshot(
            schemaVersion: Self.currentSchemaVersion,
            selectedTab: selectedTab,
            filesTabs: filesTabs
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
              snapshot.schemaVersion == Self.currentSchemaVersion,
              AppSection(rawValue: snapshot.selectedTab) != nil else {
            return
        }
        selectedTab = snapshot.selectedTab
        if let filesTabs = snapshot.filesTabs {
            self.filesTabs = filesTabs
        }
    }
}
