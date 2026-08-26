import SwiftUI

struct DashboardView: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var appState: AppState
    @State private var showSettings = false
    @State private var showLogs = false
    @State private var selectedGame: SupportedGame?

    @ObservedObject var ffthController: FFTHPatchController
    @ObservedObject var ffmController: FFMPatchController

    var body: some View {
        List {
            deviceSection
            gamesSection
            contactSection
        }
        .listStyle(.insetGrouped)
        .navigationBarTitleDisplayMode(.inline)
        .tint(AppTheme.accent)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showLogs = true } label: {
                    Image(systemName: "apple.terminal")
                }
                .accessibilityLabel(language.text("accessibility.open_logs"))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(language.text("accessibility.open_settings"))
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showLogs) { LogView() }
        .sheet(item: $selectedGame) { game in
            if game == .ffth {
                GameSelectionView(game: game, controller: ffthController)
            } else {
                GameSelectionView(game: game, controller: ffmController)
            }
        }
    }

    // MARK: - Device Section

    private var deviceSection: some View {
        Section {
            LabeledContent(language.text("dashboard.hardware_model")) {
                Text(AppInfo.displayMachineName)
                    .font(.body.monospaced())
            }
            LabeledContent(language.text("settings.ios_version")) {
                Text("\(AppInfo.osVersion) (\(AppInfo.osBuild))")
                    .font(.body.monospaced())
            }
            HStack {
                Text(language.text("settings.compatibility"))
                Spacer()
                Text(language.text(appState.isSupported ? "settings.supported" : "settings.unsupported"))
                    .foregroundStyle(appState.isSupported ? Color.green : Color.red)
            }
        } header: {
            Text(language.text("common.device"))
        }
    }

    // MARK: - Games Section

    private var gamesSection: some View {
        Section {
            gameRow(game: .ffth, isReady: ffthController.isInstalled)
            gameRow(game: .ffm, isReady: ffmController.isInstalled)
        } header: {
            Text(language.text("dashboard.games"))
        } footer: {
            Text(language.text("dashboard.games_footer"))
        }
    }

    private func gameRow(game: SupportedGame, isReady: Bool) -> some View {
        Button {
            selectedGame = game
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "gamecontroller.fill")
                    .font(.title2)
                    .foregroundStyle(AppTheme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.displayName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(isReady
                         ? language.text("dashboard.game_ready")
                         : language.text("dashboard.game_waiting"))
                        .font(.caption)
                        .foregroundStyle(isReady ? .green : .secondary)
                    Text(game.bundleIdentifier)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Contact Section

    private var contactSection: some View {
        Section {
            Link(destination: URL(string: "https://t.me/nguyen_quan_dz")!) {
                HStack(spacing: 12) {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(AppTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Telegram: nguyen_quan_dz")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Link(destination: URL(string: "https://zalo.me/0379957836")!) {
                HStack(spacing: 12) {
                    Image(systemName: "message.fill")
                        .foregroundStyle(AppTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Zalo: 0379957836")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        } header: {
            Text(language.text("dashboard.contact"))
        }
    }
}
