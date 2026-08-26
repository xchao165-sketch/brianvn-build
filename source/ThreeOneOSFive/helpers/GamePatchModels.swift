import Foundation

// MARK: - GamePatchControllerProtocol (type-erased interface)

protocol GamePatchControllerProtocol: ObservableObject, Identifiable {
    var game: SupportedGame { get }
    var isInstalled: Bool { get }
    var isBusy: Bool { get }
    var busyPreset: String? { get }
    var activeReceipts: [String] { get }
    /// Hardcoded per-game status copy recovered from the binary
    /// (e.g. "FFTH đã sẵn sàng").
    var readyMessage: String { get }
    func apply(presetID: String)
    func openGame()
    func refreshManifest() async
}

extension FFTHPatchController: GamePatchControllerProtocol {}
extension FFMPatchController: GamePatchControllerProtocol {}

// MARK: - SupportedGame (replaces PatchGame)

enum SupportedGame: String, CaseIterable, Identifiable {
    case ffth
    case ffm

    var id: String { rawValue }

    var bundleIdentifier: String {
        switch self {
        case .ffth: return "com.dts.freefireth"
        case .ffm: return "com.dts.freefiremax"
        }
    }

    var displayName: String {
        switch self {
        case .ffth: return "Free Fire TH"
        case .ffm: return "Free Fire Max"
        }
    }

    var bundledPatchIDsKey: String {
        switch self {
        case .ffth: return "ffth.bundledPatchIDs.v1"
        case .ffm: return "ffm.bundledPatchIDs.v1"
        }
    }

    var bundledPatchIDs: [String] {
        switch self {
        case .ffth:
            return [
                "Aim.Body.Free.Fire.3105",
                "Aim.Chest.Free.Fire.3105",
                "Aim.Drag.Free.Fire.3105",
                "Aim.Magic.Free.Fire.3105",
                "Aim.Neck.Free.Fire.3105",
                "D.nh.V.D.Free.Fire.3105",
                "D.nh.V.Nhan.V.t.Free.Fire.3105",
                "Mod.Alock.Free.Fire.3105",
                "Mod.Ig.Free.Fire.3105",
                "Mod.M590.Free.Fire.3105",
            ]
        case .ffm:
            return [
                "Aim.Body.Free.Fire.Max.3105",
                "Aim.C.Free.Fire.Max.3105",
                "Aim.Chest.Free.Fire.Max.3105",
                "Aim.Drag.Free.Fire.Max.3105",
                "Aim.Magic.FFMax.3105",
                "D.nh.V.D.Free.Fire.Max.3105",
                "Mod.Alock.Free.Fire.Max.3105",
                "Mod.Dimitri.Free.Free.Max.3105",
                "Mod.Ig.Free.Fire.Max.3105",
                "Mod.M590.Free.Fire.Max.3105",
            ]
        }
    }

    var localizedStatus: String {
        LSAppIsInstalled(bundleIdentifier)
            ? "\(displayName) - ready"
            : "\(displayName) - waiting"
    }
}

// MARK: - Patch presets (per-game feature IDs — extracted from Brian binary)

enum FFTHPatchPreset: String, CaseIterable, Identifiable {
    case aimBody = "Aim.Body.Free.Fire.3105"
    case aimChest = "Aim.Chest.Free.Fire.3105"
    case aimDrag = "Aim.Drag.Free.Fire.3105"
    case aimMagic = "Aim.Magic.Free.Fire.3105"
    case aimNeck = "Aim.Neck.Free.Fire.3105"
    case modIgnis = "Mod.Ig.Free.Fire.3105"
    case modAlock = "Mod.Alock.Free.Fire.3105"
    case proxyMagic = "D.nh.V.D.Free.Fire.3105"
    case modM590 = "Mod.M590.Free.Fire.3105"

    var id: String { rawValue }

    var vietnameseTitle: String {
        switch self {
        case .aimBody:    return "Aim vào phần thân"
        case .aimChest:   return "Aim ưu tiên vùng ngực"
        case .aimDrag:    return "Aim Drag"
        case .aimMagic:   return "Proxy Magic"
        case .aimNeck:    return "Aim ưu tiên vùng cổ"
        case .modIgnis:   return "Mod Ignis cho Free Fire TH"
        case .modAlock:   return "Mod nhân vật Alock cho Free Fire TH"
        case .proxyMagic: return "Hiển thị vị trí vật phẩm trong trận"
        case .modM590:    return "Mod M590/Shot cho Free Fire TH"
        }
    }
}

enum FFMPatchPreset: String, CaseIterable, Identifiable {
    case aimBody = "Aim.Body.Free.Fire.Max.3105"
    case aimC = "Aim.C.Free.Fire.Max.3105"
    case aimChest = "Aim.Chest.Free.Fire.Max.3105"
    case aimDrag = "Aim.Drag.Free.Fire.Max.3105"
    case aimMagic = "Aim.Magic.FFMax.3105"
    case modIgnis = "Mod.Ig.Free.Fire.Max.3105"
    case modAlock = "Mod.Alock.Free.Fire.Max.3105"
    case modDimitri = "Mod.Dimitri.Free.Free.Max.3105"
    case proxyMagic = "D.nh.V.D.Free.Fire.Max.3105"
    case modM590 = "Mod.M590.Free.Fire.Max.3105"

    var id: String { rawValue }

    var vietnameseTitle: String {
        switch self {
        case .aimBody:     return "Aim vào phần thân"
        case .aimC:        return "Aim ưu tiên vùng ngực"
        case .aimChest:    return "Aim ưu tiên vùng ngực"
        case .aimDrag:     return "Aim Drag"
        case .aimMagic:    return "Proxy Magic"
        case .modIgnis:    return "Mod Ignis cho Free Fire Max"
        case .modAlock:    return "Mod nhân vật Alock cho Free Fire Max"
        case .modDimitri:  return "Mod Dimitri cho Free Fire Max"
        case .proxyMagic:  return "Hiển thị vị trí vật phẩm trong trận"
        case .modM590:     return "Mod M590/Shot cho Free Fire Max"
        }
    }
}

/// Shared merge of enabled remote features into a game's package list.
/// (Deduplicated from FFTH/FFM patch controllers.)
enum RemoteFeatureMerge {
    static func apply(_ manifest: RemoteFeatureManifest, to packageIDs: inout [String]) {
        for feature in (manifest.features ?? []) where feature.enabled {
            if !packageIDs.contains(feature.id) {
                packageIDs.append(feature.id)
            }
        }
    }
}

// MARK: - FeatureDefinition / RemoteFeatureManifest
//
// Moved to RemoteFeatureController.swift (the PROXY build's remote layer owns
// these types alongside AuthorizationResponse / VerificationResponse).

// MARK: - GameCard model

struct GameCard: Identifiable {
    let id = UUID()
    let game: SupportedGame
    let title: String
    let bundleID: String
    let status: String
    let isReady: Bool
}

// MARK: - GamePatchStatus

enum GamePatchStatus {
    case idle
    case preparing
    case ready
    case failed(String)
}

// MARK: - GamePatchConfig

enum GamePatchConfig {
    static let featureManifestKey = "remote.patch.featureManifest.v1"
    static let remoteFeaturePackageIDsKey = "remote.feature.packageIDs"
    static let manifestURL = URL(string: "https://example.com/patch/manifest.json")!
    static let manifestTimeout: TimeInterval = 15
    static let openDirectlyPrefix = "Mở trực tiếp "
}

// MARK: - GamePatchFooter

enum GamePatchFooter: String {
    case thConfig = "Các cấu hình bên dưới chỉ áp dụng cho Free Fire TH."
    case maxConfig = "Các cấu hình bên dưới chỉ áp dụng cho Free Fire MAX."
    case thLocator = "Các cấu hình định vị chỉ áp dụng cho Free Fire TH."
    case maxLocator = "Chức năng định vị đồ chỉ áp dụng cho Free Fire MAX."
    case thMod = "Các chức năng MOD chỉ áp dụng cho Free Fire TH."
    case maxMod = "Chức năng MOD chỉ áp dụng cho Free Fire MAX."
}

// MARK: - LicenseError (matches Brian binary)

enum LicenseError: LocalizedError {
    case networkUnavailable
    case invalidKey
    case keyLocked
    case keyExpired
    case deviceLimit
    case timeIncorrect
    case serverRejected(String)
    case keychainFailed

    var errorDescription: String? {
        switch self {
        case .networkUnavailable: return "Không thể kết nối máy chủ key. Kiểm tra mạng rồi thử lại."
        case .invalidKey:         return "Key không hợp lệ."
        case .keyLocked:          return "Key đã bị khoá."
        case .keyExpired:         return "Key đã hết hạn."
        case .deviceLimit:        return "Key đã đạt giới hạn số thiết bị."
        case .timeIncorrect:      return "Thời gian thiết bị không chính xác."
        case .serverRejected(let r): return "Key không được chấp nhận (\(r))."
        case .keychainFailed:     return "Phiên key không còn hợp lệ. Vui lòng xác thực lại."
        }
    }
}

// MARK: - GamePatchError

enum GamePatchError: LocalizedError {
    case manifestUnavailable(String)
    case emptySelection
    case invalidSource
    case symbolicLinkUnsupported
    case duplicateEntry
    case archiveTooLarge
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .manifestUnavailable: return "patch: remote feature manifest unavailable —"
        case .emptySelection:       return "emptySelection"
        case .invalidSource:        return "invalidSource"
        case .symbolicLinkUnsupported: return "symbolicLinkUnsupported"
        case .duplicateEntry:       return "duplicateEntry"
        case .archiveTooLarge:      return "archiveTooLarge"
        case .writeFailed:          return "writeFailed"
        }
    }
}
