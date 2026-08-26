import SwiftUI

struct GamePatchView: View {
    @Environment(\.appLanguage) private var language
    @StateObject private var ffthController = FFTHPatchController()
    @StateObject private var ffmController = FFMPatchController()
    @State private var selectedGame: SupportedGame?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    gameRow(for: .ffth)
                    gameRow(for: .ffm)
                } header: {
                    Text(language.text("patch.title"))
                } footer: {
                    Text(language.text("patch.workspace_detail_footer"))
                }
            }
            .navigationTitle(language.text("patch.title"))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedGame) { game in
                if game == .ffth {
                    GameSelectionView(game: game, controller: ffthController)
                } else {
                    GameSelectionView(game: game, controller: ffmController)
                }
            }
        }
    }

    private func gameRow(for game: SupportedGame) -> some View {
        let installed = game == .ffth ? ffthController.isInstalled : ffmController.isInstalled
        return HStack(spacing: 10) {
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
                        Text(installed ? "FFTH đã sẵn sàng" : "Bundle \(game.bundleIdentifier)")
                            .font(.caption)
                            .foregroundStyle(installed ? .green : .secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                if game == .ffth {
                    ffthController.openGame()
                } else {
                    ffmController.openGame()
                }
            } label: {
                Image(systemName: "arrow.up.right.circle.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(GamePatchConfig.openDirectlyPrefix + game.displayName)
        }
        .padding(.vertical, 4)
    }
}
