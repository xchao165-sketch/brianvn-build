//
//  QALicenseProvider.swift
//  BRIANVN
//
//  QA/Test entitlement layer (compile flag: QA_NO_KEY).
//
//  Design contract:
//    - Production license architecture stays intact. LicenseManager,
//      LicenseGateView and the production key flow are untouched; this type is
//      a sibling implementation selected only when the QA_NO_KEY build flag is
//      active.
//    - The QA build satisfies the SAME gate flow as production
//      (isLicensed -> mainContent), but the entitlement is provisioned locally
//      in a DEDICATED Keychain item, so no Production License Key entry and no
//      network call are required.
//    - The QA entitlement lives in a separate Keychain service namespace and
//      can never be mistaken for (or upgraded into) a production license.
//

import Foundation
import Security

/// Abstraction over the license gate so QA and production providers are
/// interchangeable at the app-entry boundary.
protocol LicenseProviding: ObservableObject {
    var isLicensed: Bool { get }
    var isVerifying: Bool { get }
    var message: String? { get }
    func verify(_ key: String)
    func reset()
}

extension LicenseManager: LicenseProviding {}

enum QAEntitlementConfig {
    /// Dedicated Keychain service for the QA entitlement. Distinct from the
    /// production service (com.apple.mobile.brian.vn.license).
    static let keychainService = "com.apple.mobile.brian.vn.license.qa"
    static let keychainAccount = "qa.entitlement"
    static let entitlementValue = "QA-ENTITLEMENT-v1"
}

/// Grants a local QA entitlement so internal builds open without a license key.
final class QALicenseProvider: ObservableObject, LicenseProviding {
    static let shared = QALicenseProvider()

    @Published private(set) var isLicensed: Bool
    @Published private(set) var isVerifying = false
    @Published private(set) var message: String?

    private init() {
        // Provision the QA entitlement on first launch; thereafter the
        // Keychain item itself is the source of truth.
        if Self.loadEntitlement() == nil {
            let granted = Self.provisionEntitlement()
            log("license(qa): provisioning local QA entitlement — \(granted ? "granted" : "failed")")
        }
        isLicensed = Self.loadEntitlement() != nil
        if isLicensed {
            log("license(qa): QA entitlement active — production key entry skipped")
        }
    }

    /// Mirrors the production API so the gate flow is identical. QA builds do
    /// not accept keys; any call simply reports the existing state.
    func verify(_ key: String) {
        message = nil
        isLicensed = Self.loadEntitlement() != nil
    }

    func reset() {
        Self.deleteEntitlement()
        isLicensed = false
        log("license(qa): QA entitlement revoked")
    }

    // MARK: - Keychain

    private static func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: QAEntitlementConfig.keychainService,
            kSecAttrAccount as String: QAEntitlementConfig.keychainAccount,
        ]
    }

    private static func loadEntitlement() -> Data? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func provisionEntitlement() -> Bool {
        var insert = baseQuery()
        insert[kSecValueData as String] = Data(QAEntitlementConfig.entitlementValue.utf8)
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(insert as CFDictionary, nil) == errSecSuccess
    }

    private static func deleteEntitlement() {
        SecItemDelete(baseQuery() as CFDictionary)
    }
}
