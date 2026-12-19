//
//  GameTarget.swift
//

import Foundation
import SwiftUI

struct GameTarget: Identifiable, Hashable {
    let id: String
    let name: String
    let badge: String
    let tint: Color

    static let all: [GameTarget] = [
        GameTarget(id: "com.garena.ffvn", name: "Free Fire VN", badge: "VN", tint: PT.accent2),
        GameTarget(id: "com.dts.freefireth", name: "Free Fire TH", badge: "TH", tint: PT.warn),
        GameTarget(id: "com.dts.freefiremax", name: "Free Fire MAX", badge: "MX", tint: PT.accent)
    ]

    static func by(id: String) -> GameTarget? {
        all.first { $0.id == id }
    }
}

struct InstalledApp {
    var bundleID: String
    var installed: Bool = false
    var name: String?
    var version: String?
    var build: String?
    var bundlePath: String?
    var dataContainer: String?
    var error: String?

    static func query(_ bundleID: String) -> InstalledApp {
        let raw = PTQueryApp(bundleID)
        var app = InstalledApp(bundleID: bundleID)
        app.installed = (raw["installed"] as? Bool) ?? false
        app.name = raw["name"] as? String
        app.version = raw["version"] as? String
        app.build = raw["build"] as? String
        app.bundlePath = raw["bundlePath"] as? String
        app.dataContainer = raw["dataContainer"] as? String
        app.error = raw["error"] as? String
        return app
    }

    var versionLabel: String {
        guard let v = version else { return "—" }
        if let b = build, !b.isEmpty { return "\(v) (\(b))" }
        return v
    }
}
