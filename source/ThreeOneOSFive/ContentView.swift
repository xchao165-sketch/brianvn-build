import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.appLanguage) private var language
    @StateObject private var ffthController = FFTHPatchController()
    @StateObject private var ffmController = FFMPatchController()

    var body: some View {
        NavigationStack {
            DashboardView(
                ffthController: ffthController,
                ffmController: ffmController
            )
        }
        .tint(AppTheme.accent)
        .imageScale(.small)
    }
}
