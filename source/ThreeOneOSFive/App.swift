import SwiftUI
import UIKit

@main
struct ThreeOneOSFiveApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var patchDraftCoordinator = PatchDraftCoordinator()
    @StateObject private var fileOperationCoordinator = FileOperationCoordinator()
    @StateObject private var remoteFeatures = RemoteFeatureController.shared
#if QA_NO_KEY
    /// QA/Test entitlement provider. Same gate flow as production, but the
    /// entitlement is provisioned locally so no Production License Key entry
    /// is required. The production LicenseManager path is untouched.
    @StateObject private var licenseManager = QALicenseProvider.shared
#elseif !NOKEY
    @StateObject private var licenseManager = LicenseManager.shared
#endif
#if TRIAL
    @StateObject private var trialGate = TrialGate()
#endif
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.english.rawValue
    @State private var showOnboarding = OnboardingStore.shouldShow()
    @State private var showAttribution = false
    @State private var updateOffer: AppUpdateChecker.Offer?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        setupLogCapture()
        log("app: BRIAN VN launching — iOS \(AppInfo.osVersion) (\(AppInfo.osBuild)) \(AppInfo.machineName)")
    }

    private var language: AppLanguage {
        AppLanguage(rawValue: languageCode) ?? .english
    }

    /// The full app content with all shared environment modifiers.
    /// Identical across the QA / NOKEY / TRIAL / PAID build variants.
    private var mainContent: some View {
        ContentView()
            .environmentObject(appState)
            .environmentObject(patchDraftCoordinator)
            .environmentObject(fileOperationCoordinator)
            .environment(\.appLanguage, language)
            .environment(\.locale, language.locale)
            .opacity(showOnboarding ? 0 : 1)
            .allowsHitTesting(!showOnboarding)
    }

    private func checkForUpdate() {
        Task {
            guard let offer = await AppUpdateChecker.check() else { return }
            await MainActor.run { updateOffer = offer }
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Group {
                    if remoteFeatures.requiresUpdate {
                        // Forced-update gate (PROXY build behavior:
                        // _requiresUpdate / _requiredVersion / _updateURL).
                        UpdateRequiredView(
                            requiredVersion: remoteFeatures.requiredVersion ?? "",
                            currentVersion: AppInfo.displayVersion,
                            updateURL: remoteFeatures.updateURL ?? AppInfo.projectURL
                        )
                    } else {
#if QA_NO_KEY
                        if licenseManager.isLicensed {
                            mainContent
                        } else {
                            LicenseGateView()
                                .environmentObject(licenseManager)
                        }
#elseif NOKEY
                        mainContent
#elseif TRIAL
                        if trialGate.isOpen {
                            mainContent
                        } else {
                            TrialGateView()
                                .environmentObject(trialGate)
                        }
#else
                        if licenseManager.isLicensed {
                            mainContent
                        } else {
                            LicenseGateView()
                                .environmentObject(licenseManager)
                        }
#endif
                    }
                }
                .environment(\.appLanguage, language)
                .environment(\.locale, language.locale)

                if showOnboarding {
                    OnboardingView {
                        OnboardingStore.markCompleted()
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                            showOnboarding = false
                        }
                        appState.detectSupport()
                        checkForUpdate()
                    }
                    .environment(\.appLanguage, language)
                    .environment(\.locale, language.locale)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(1)
                }
            }
            .displayIdentityAttribution(isPresented: $showAttribution, enabled: !showOnboarding)
            .sheet(isPresented: $showAttribution) {
                DisplayAttributionSheet()
            }
            .alert(item: $updateOffer) { offer in
                Alert(
                    title: Text(language.text("update.title")),
                    message: Text(language.text("update.message", offer.version)),
                    primaryButton: .default(Text(language.text("update.agree"))) {
                        UIApplication.shared.open(offer.url)
                    },
                    secondaryButton: .cancel(Text(language.text("update.dismiss"))) {
                        AppUpdateChecker.dismiss(version: offer.version)
                    }
                )
            }
            .onAppear {
                if !showOnboarding {
                    appState.detectSupport()
                    checkForUpdate()
                }
            }
            .task {
                // Remote feature manifest (PROXY layer). Loads once; drives the
                // forced-update check and remote patch package availability.
                await RemoteFeatureController.shared.load()
            }
            .onChange(of: scenePhase) { phase in
                guard phase == .active, !showOnboarding else { return }
                appState.detectSupport()
            }
            .onOpenURL { url in
                patchDraftCoordinator.presentImport(url)
            }
        }
    }
}

/// Access state shown on the Home dashboard's "Exploit access" row.
/// (Display strings CONFIRMED in the original localization; enum is an
/// internal reconstruction detail.)
enum ExploitAccessStatus: Equatable {
    case notRequested
    case requesting
    case ready
    case failed

    var displayKey: String {
        switch self {
        case .notRequested: return "dashboard.access_not_requested"
        case .requesting: return "dashboard.requesting_access"
        case .ready: return "dashboard.ready_to_edit"
        case .failed: return "dashboard.request_failed"
        }
    }
}

class AppState: ObservableObject {
    @Published var exploitStatus: ExploitStatus = .notStarted
    @Published var unsupportedMessage: String?
    @Published var kernelExploitRunning = false

    var kernelExploitApplicable: Bool {
        KernelExploit.isApplicable(
            major: AppInfo.versionTuple.major,
            minor: AppInfo.versionTuple.minor,
            patch: AppInfo.versionTuple.patch,
            build: AppInfo.osBuild
        )
    }

    var isSupported: Bool { unsupportedMessage == nil }

    var exploitAccess: ExploitAccessStatus {
        if kernelExploitRunning { return .requesting }
        if exploitStatus.isSuccess { return .ready }
        if exploitStatus.isFailed { return .failed }
        return .notRequested
    }

    func detectSupport() {
        let v = AppInfo.versionTuple
        let supported = ExploitSupportPolicy.isSupported(
            major: v.major,
            minor: v.minor,
            patch: v.patch,
            build: AppInfo.osBuild
        )
#if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--simulate-access") {
            exploitStatus = .success(method: "Simulator preview")
        }
#endif

        unsupportedMessage = supported ? nil : "iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))"
        if let unsupportedMessage {
            exploitStatus = .unsupported(unsupportedMessage)
            return
        }

        let applicable = KernelExploit.isApplicable(
            major: v.major,
            minor: v.minor,
            patch: v.patch,
            build: AppInfo.osBuild
        )
        guard applicable else { return }

        refreshKernelExploitStatus()
    }

    private func refreshKernelExploitStatus() {
        guard !kernelExploitRunning else { return }

        // iOS < 26: kernel R/W success persists (no sandbox probe)
        // iOS >= 26: verify full sandbox escape is still active
        if KernelExploit.requiresSandboxEscape {
            if KernelExploit.hasSandboxAccess() {
                if !exploitStatus.isSuccess {
                    exploitStatus = .success(method: "kexploit")
                    log("app: existing sandbox access is still active; skipping kernel exploit")
                }
            } else if exploitStatus.isSuccess {
                exploitStatus = .notStarted
                log("app: sandbox access is no longer active")
            }
        }
    }

    func runKernelExploitIfNeeded() {
        refreshKernelExploitStatus()
        guard !kernelExploitRunning,
              !exploitStatus.isSuccess,
              !exploitStatus.isFailed else { return }
        kernelExploitRunning = true
        exploitStatus = .notStarted
        log("app: running kernel exploit on background...")
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = KernelExploit.run()
            DispatchQueue.main.async {
                self.kernelExploitRunning = false
                if ok {
                    self.exploitStatus = .success(method: "kexploit")
                    if KernelExploit.requiresSandboxEscape {
                        log("app: kernel exploit success — sandbox access verified")
                    } else {
                        log("app: kernel exploit success — kernel access active")
                    }
                } else {
                    self.exploitStatus = .failed(method: "kexploit", code: -1)
                    log("app: kernel exploit failed — relaunch the app before retrying")
                }
            }
        }
    }
}
