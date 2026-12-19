//
//  PHANTOMAimApp.swift
//

import SwiftUI
import UIKit

@main
struct PHANTOMAimApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .onAppear {
                    // Nền tối + thanh trạng thái sáng cho dễ đọc.
                    UITableView.appearance().backgroundColor = .clear
                }
        }
    }
}
