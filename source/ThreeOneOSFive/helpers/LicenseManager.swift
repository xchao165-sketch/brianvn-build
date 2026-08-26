//
//  LicenseManager.swift
//  BRIANVN
//
//  Reconstructed from the IPA binary (Mach-O metadata + reflection fields):
//    - keychain service: com.apple.mobile.brian.vn.license
//    - verification enum: code / ok / error
//    - state: isLicensed, isVerifying, message, deviceID, token
//  The license server base URL is a runtime constant (see LicenseConfig).
//

import Foundation
import Security
import UIKit

enum LicenseVerificationCode: String {
    case code
    case ok
    case error

    var isSuccess: Bool { self == .ok }
}

enum LicenseConfig {
    /// Server endpoint for key verification. The original binary does not
    /// embed a server URL (it is configured at runtime), so the reconstruction
    /// keeps it as a single constant to point at the operator's server.
    static let serverBaseURL = URL(string: "https://example.com")!
    static let keychainService = "com.apple.mobile.brian.vn.license"
    static let keychainAccount = "license.key"
}

final class LicenseManager: ObservableObject {
    static let shared = LicenseManager()

    @Published private(set) var isLicensed = false
    @Published private(set) var isVerifying = false
    @Published private(set) var message: String?

    private var sessionKey: Data?
    private var pendingKey: String?
    private let keychain = LicenseKeychain(service: LicenseConfig.keychainService)

    init() {
        isLicensed = keychain.loadKey() != nil
    }

    var deviceID: String {
        if let vendor = UIDevice.current.identifierForVendor?.uuidString {
            return vendor
        }
        return "unknown-device"
    }

    var token: String? {
        guard let key = sessionKey else { return nil }
        return key.base64EncodedString()
    }

    func verify(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            message = "Vui lòng nhập key."
            return
        }
        guard isKeyFormatValid(trimmed) else {
            message = "Key không hợp lệ."
            return
        }
        guard deviceClockLooksCorrect() else {
            message = "Thời gian thiết bị không chính xác."
            return
        }
        guard !isVerifying else { return }
        pendingKey = trimmed
        isVerifying = true
        message = nil
        log("license: verifying key for device \(deviceID)")

        Task { [weak self] in
            guard let self else { return }
            let result = await self.requestVerification(key: trimmed)
            await MainActor.run {
                self.isVerifying = false
                switch result {
                case .success:
                    self.completeVerification(key: trimmed)
                case .failure(let text):
                    self.message = text
                    log("license: verification failed — \(text)")
                }
            }
        }
    }

    /// Key format recovered from the binary: "BRIAN-XXXX-XXXX-XXXX".
    private func isKeyFormatValid(_ key: String) -> Bool {
        let pattern = "^BRIAN-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return false
        }
        let range = NSRange(key.startIndex..., in: key)
        return regex.firstMatch(in: key, range: range) != nil
    }

    /// License keys are issued after the app's release date; a device clock
    /// before that epoch is rejected ("Thời gian thiết bị không chính xác.").
    private func deviceClockLooksCorrect() -> Bool {
        let epoch = Date(timeIntervalSince1970: 1_772_553_600) // 2026-03-01
        return Date() >= epoch
    }

    /// Outcome of a key verification request against the license server.
    private enum LicenseVerifyOutcome {
        case success
        case failure(String)
    }

    private func requestVerification(key: String) async -> LicenseVerifyOutcome {
        let url = LicenseConfig.serverBaseURL
            .appendingPathComponent("verify")
            .appending(queryItems: [
                URLQueryItem(name: "key", value: key),
                URLQueryItem(name: "device_id", value: deviceID),
            ])
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        do {
            let (data, response) = try await URLSession.shared.data(from: request.url!)
            guard let http = response as? HTTPURLResponse else {
                return .failure("Không thể kết nối máy chủ key. Kiểm tra mạng rồi thử lại.")
            }
            if http.statusCode != 200 {
                log("license: network error — HTTP \(http.statusCode)")
                return .failure("Không thể kết nối máy chủ key. Kiểm tra mạng rồi thử lại.")
            }
            let payload = try JSONDecoder().decode(LicenseResponse.self, from: data)
            switch payload.status {
            case "ok":
                return .success
            case "invalid":
                return .failure("Key không hợp lệ.")
            case "rejected":
                return .failure("Key không được chấp nhận (\(payload.reason ?? "unknown")).")
            case "locked":
                return .failure("Key đã bị khoá.")
            case "expired":
                return .failure("Key đã hết hạn.")
            case "limit":
                return .failure("Key đã đạt giới hạn số thiết bị.")
            case "time":
                return .failure("Thời gian thiết bị không chính xác.")
            default:
                return .failure("Key không được chấp nhận (\(payload.status)).")
            }
        } catch {
            log("license: network error — \(error.localizedDescription)")
            return .failure("Không thể kết nối máy chủ key. Kiểm tra mạng rồi thử lại.")
        }
    }

    private func completeVerification(key: String) {
        do {
            let keyData = Data(key.utf8)
            try keychain.save(keyData)
            sessionKey = keyData
            isLicensed = true
            message = nil
            log("license: verified for device \(deviceID)")
        } catch {
            message = "Phiên key không còn hợp lệ. Vui lòng xác thực lại."
            log("license: verification failed — keychain write error")
        }
    }

    func reset() {
        sessionKey = nil
        keychain.delete()
        isLicensed = false
        message = nil
    }
}

private struct LicenseResponse: Decodable {
    let status: String
    let reason: String?
    let token: String?
}

private struct LicenseKeychain {
    let service: String
    private let account = "license.key"

    func loadKey() -> Data? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    func save(_ data: Data) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(insert as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw LicenseKeychainError.unhandled(addStatus)
            }
        } else if status != errSecSuccess {
            throw LicenseKeychainError.unhandled(status)
        }
    }

    func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

private enum LicenseKeychainError: Error {
    case unhandled(OSStatus)
}