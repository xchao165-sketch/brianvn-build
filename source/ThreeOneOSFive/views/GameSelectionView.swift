import SwiftUI

struct GameSelectionView<C: GamePatchControllerProtocol>: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    @State private var showApplyConfirmation = false
    @State private var selectedFeatureID: String?

    let game: SupportedGame
    @ObservedObject var controller: C

    var body: some View {
        NavigationStack {
            List {
                aimSection
                locatorSection
                modSection
            }
            .listStyle(.insetGrouped)
            .navigationTitle(game.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.close")) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        controller.openGame()
                    } label: {
                        Text(GamePatchConfig.openDirectlyPrefix + game.displayName)
                    }
                    .accessibilityLabel(GamePatchConfig.openDirectlyPrefix + game.displayName)
                }
            }
            .confirmationDialog(
                language.text("patch.apply_confirm_title"),
                isPresented: $showApplyConfirmation,
                titleVisibility: .visible
            ) {
                Button(language.text("patch.apply")) {
                    if let selectedFeatureID {
                        controller.apply(presetID: selectedFeatureID)
                    }
                }
                Button(language.text("common.cancel"), role: .cancel) {}
            } message: {
                Text(language.text("patch.apply_confirm_message"))
            }
            .onAppear {
                Task { await controller.refreshManifest() }
            }
        }
    }

    // MARK: - Aim section

    private var aimSection: some View {
        Section {
            ForEach(aimPatchIDs, id: \.self) { patchID in
                patchRow(patchID)
            }
        } header: {
            Text("Aim")
        } footer: {
            Text(game == .ffth ? GamePatchFooter.thConfig.rawValue : GamePatchFooter.maxConfig.rawValue)
        }
    }

    // MARK: - Locator section

    private var locatorSection: some View {
        Section {
            ForEach(locatorPatchIDs, id: \.self) { patchID in
                patchRow(patchID)
            }
        } header: {
            Text("Định vị")
        } footer: {
            Text(game == .ffth ? GamePatchFooter.thLocator.rawValue : GamePatchFooter.maxLocator.rawValue)
        }
    }

    // MARK: - Mod section

    private var modSection: some View {
        Section {
            ForEach(modPatchIDs, id: \.self) { patchID in
                patchRow(patchID)
            }
        } header: {
            Text("MOD")
        } footer: {
            Text(game == .ffth ? GamePatchFooter.thMod.rawValue : GamePatchFooter.maxMod.rawValue)
        }
    }

    // MARK: - Patch row

    private func patchRow(_ patchID: String) -> some View {
        Button {
            selectedFeatureID = patchID
            showApplyConfirmation = true
        } label: {
            HStack {
                Image(systemName: "sparkles")
                    .foregroundStyle(AppTheme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayTitle(for: patchID))
                        .foregroundStyle(.primary)
                    Text(patchID)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let busy = controller.busyPreset, busy == patchID {
                    ProgressView().controlSize(.small)
                } else if controller.activeReceipts.contains(patchID) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
        }
    }

    // MARK: - Patch ID filtering

    private var allPatchIDs: [String] {
        game.bundledPatchIDs
    }

    private var aimPatchIDs: [String] {
        allPatchIDs.filter { $0.hasPrefix("Aim.") }
    }

    private var locatorPatchIDs: [String] {
        allPatchIDs.filter { $0.hasPrefix("D.nh.V.") }
    }

    private var modPatchIDs: [String] {
        allPatchIDs.filter { $0.hasPrefix("Mod.") }
    }

    // MARK: - Display titles

    private func displayTitle(for patchID: String) -> String {
        if game == .ffth {
            for preset in FFTHPatchPreset.allCases {
                if preset.rawValue == patchID { return preset.vietnameseTitle }
            }
        } else {
            for preset in FFMPatchPreset.allCases {
                if preset.rawValue == patchID { return preset.vietnameseTitle }
            }
        }
        return patchID
    }
}
