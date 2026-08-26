import SwiftUI
import UIKit

struct DashboardView: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var appState: AppState
    @AppStorage("features.cleaner.enabled") private var cleanerEnabled = true
    @AppStorage("features.wallpapers.enabled") private var wallpapersEnabled = true
    @State private var showSettings = false
    @State private var showLogs = false
    @State private var showBrowser = false
    @State private var showEditor = false
    @State private var selectedGame: SupportedGame?
    @State private var tabSession = FilesTabSession()

    @ObservedObject var ffthController: FFTHPatchController
    @ObservedObject var ffmController: FFMPatchController

    private var showKernelStatus: Bool {
        appState.kernelExploitApplicable && AppInfo.versionTuple.major < 26
    }

    var body: some View {
        List {
            if !appState.isSupported {
                unsupportedSection
            }
            deviceSection
            if showKernelStatus {
                kernelStatusSection
            }
            exploitAccessSection
            actionsSection
            gamesSection
            featuresSection
            installationSection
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
        .sheet(isPresented: $showBrowser) {
            AppDataBrowserView(tabSession: $tabSession)
        }
        .sheet(isPresented: $showEditor) {
            GestaltEditorView(canEdit: appState.exploitStatus.isSuccess)
        }
        .sheet(item: $selectedGame) { game in
            if game == .ffth {
                GameSelectionView(game: game, controller: ffthController)
            } else {
                GameSelectionView(game: game, controller: ffmController)
            }
        }
    }

    // MARK: - Unsupported

    private var unsupportedSection: some View {
        Section {
            LabeledContent(language.text("dashboard.unsupported_device")) {
                Text(language.text("dashboard.unavailable"))
                    .foregroundStyle(Color.red)
            }
            Text(language.text(
                "dashboard.unsupported_footer",
                AppInfo.osVersion,
                AppInfo.osBuild
            ))
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Device Section

    private var deviceSection: some View {
        Section {
            LabeledContent(language.text("dashboard.device_name")) {
                Text(UIDevice.current.name)
                    .font(.body.monospaced())
            }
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
        } footer: {
            Text(language.text("settings.supported_range_summary"))
        }
    }

    // MARK: - Kernel Status Section

    private var kernelStatusSection: some View {
        Section {
            HStack {
                Text(language.text("dashboard.kernel_status"))
                Spacer()
                if appState.kernelExploitRunning {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text(language.text("dashboard.kernel_running"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(language.text(appState.exploitStatus.isSuccess ? "dashboard.kernel_active" : "dashboard.kernel_inactive"))
                        .foregroundStyle(appState.exploitStatus.isSuccess ? Color.green : Color.secondary)
                }
            }
        }
    }

    // MARK: - Exploit Access Section

    private var exploitAccessSection: some View {
        Section {
            LabeledContent(language.text("dashboard.exploit_access")) {
                Text(language.text(appState.exploitAccess.displayKey))
                    .foregroundStyle(exploitAccessColor)
            }

            if !appState.exploitStatus.isSuccess {
                Button {
                    appState.runKernelExploitIfNeeded()
                } label: {
                    HStack {
                        if appState.kernelExploitRunning {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "bolt.fill")
                        }
                        Text(language.text("dashboard.run_exploit"))
                    }
                }
                .disabled(appState.kernelExploitRunning)
                .accessibilityHint(language.text("accessibility.run_exploit_hint"))
            } else {
                Button {
                    appState.runKernelExploitIfNeeded()
                } label: {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                        Text(language.text("dashboard.refresh_access"))
                    }
                }
                .accessibilityHint(language.text("accessibility.requesting_access"))
            }
        } footer: {
            Text(language.text("dashboard.access_footer"))
        }
    }

    private var exploitAccessColor: Color {
        switch appState.exploitAccess {
        case .ready: return .green
        case .requesting: return AppTheme.accent
        case .failed: return .red
        case .notRequested: return .secondary
        }
    }

    // MARK: - Actions Section

    private var actionsSection: some View {
        Section {
            Button {
                showBrowser = true
            } label: {
                HStack(spacing: 12) {
                    AppRowIcon(systemName: "folder.fill")
                    Text(language.text("dashboard.open_browser"))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(.tertiary)
                }
            }
            .accessibilityHint(language.text("dashboard.browser_footer"))

            Button {
                showEditor = true
            } label: {
                HStack(spacing: 12) {
                    AppRowIcon(systemName: "slider.horizontal.3")
                    Text(language.text("dashboard.open_editor"))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(.tertiary)
                }
            }
            .accessibilityHint(language.text("accessibility.open_editor_hint"))
        } footer: {
            Text(language.text("dashboard.editor_locked"))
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

    // MARK: - Features Section

    private var featuresSection: some View {
        Section {
            Toggle(isOn: $cleanerEnabled) {
                Label(language.text("tab.cleaner"), systemImage: "sparkles")
            }
            Toggle(isOn: $wallpapersEnabled) {
                Label(language.text("tab.wallpapers"), systemImage: "photo.on.rectangle.angled")
            }
        } header: {
            Text(language.text("dashboard.features"))
        } footer: {
            Text(language.text("dashboard.features_footer"))
        }
    }

    // MARK: - Installation Section

    private var installationSection: some View {
        Section {
            Text(language.text("dashboard.enterprise_signing"))
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text(language.text("dashboard.installation"))
        } footer: {
            Text(language.text("dashboard.device_actions_warning"))
        }
    }
}

// MARK: - Gestalt Editor

struct GestaltEditorView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    let canEdit: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent(language.text("dashboard.device_name")) {
                        Text(UIDevice.current.name)
                    }
                    LabeledContent(language.text("dashboard.hardware_model")) {
                        Text(AppInfo.displayMachineName)
                    }
                    LabeledContent(language.text("settings.ios_version")) {
                        Text("\(AppInfo.osVersion) (\(AppInfo.osBuild))")
                    }
                } header: {
                    Text(language.text("common.device"))
                }

                if !canEdit {
                    Section {
                        Text(language.text("dashboard.editor_locked"))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(language.text("dashboard.open_editor"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.close")) { dismiss() }
                }
            }
        }
    }
}