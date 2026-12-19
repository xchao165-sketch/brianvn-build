//
//  DeviceInfo.swift
//

import Foundation

struct DeviceInfo {
    let machine: String
    let os: String
    let build: String
    let deviceName: String

    var osMajor: Int {
        Int(os.split(separator: ".").first ?? "0") ?? 0
    }

    var osMinor: Int {
        let parts = os.split(separator: ".")
        return parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
    }

    static func current() -> DeviceInfo {
        let facts = PTDeviceFacts()
        return DeviceInfo(
            machine: facts["machine"] ?? "?",
            os: facts["os"] ?? "?",
            build: facts["build"] ?? "?",
            deviceName: facts["deviceName"] ?? facts["model"] ?? "iPhone"
        )
    }

    var socFamily: String {
        // iPhone17,x ~ A19; iPhone16,x ~ A18; iPhone15,x ~ A17 Pro; iPhone14,x ~ A16
        if machine.hasPrefix("iPhone17") { return "A19" }
        if machine.hasPrefix("iPhone16") { return "A18" }
        if machine.hasPrefix("iPhone15") { return "A17 Pro" }
        if machine.hasPrefix("iPhone14") { return "A16" }
        if machine.hasPrefix("iPhone13") { return "A15" }
        if machine.hasPrefix("iPhone12") { return "A14" }
        if machine.hasPrefix("iPhone11") { return "A13" }
        return "A-series"
    }
}

enum ExploitPolicy {
    /// Bảng offset của 3105 hiện chỉ có 17.0 – 26.0.x (hàm offsets_init tự huỷ ngoài khoảng này).
    static let vendorMinMajor = 17
    static let vendorMaxMajor = 26
    static let vendorMaxMinorFor26 = 0

    static func isVendorSupported(_ device: DeviceInfo) -> Bool {
        if device.osMajor < vendorMinMajor { return false }
        if device.osMajor > vendorMaxMajor { return false }
        if device.osMajor == vendorMaxMajor && device.osMinor > vendorMaxMinorFor26 { return false }
        return true
    }

    static func reason(_ device: DeviceInfo) -> String {
        if isVendorSupported(device) { return "trong khoảng offset của 3105" }
        if device.osMajor >= 27 {
            return "iOS \(device.os) (build \(device.build)) nằm ngoài bảng offset: vendor chốt 17.0–26.0.x"
        }
        return "iOS \(device.os) nằm ngoài khoảng 17.0–26.0.x"
    }
}
