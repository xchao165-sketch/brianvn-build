//
//  TrialGate.swift
//  BRIANVN
//
//  Free-trial gate for the TRIAL build variant (compile flag TRIAL).
//  The app asks the trial server whether the trial window is open; no key is
//  required. When the trial is closed or unreachable, the user is directed
//  to the paid version.
//

import Foundation

enum TrialConfig {
    /// Trial server URL ("bản sao" Cloudflare Worker). Point this at the
    /// deployed trial Worker; the server answers GET /trial/status.
    static let serverBaseURL = URL(string: "https://brianvn-trial.workers.dev")!
    static let statusPath = "/trial/status"
    static let requestTimeout: TimeInterval = 8
}

enum TrialGateState {
    case checking
    case open
    case closed
    case unreachable
}

final class TrialGate: ObservableObject {
    @Published private(set) var state: TrialGateState = .checking
    @Published private(set) var message: String?
    @Published private(set) var until: TimeInterval?

    var isOpen: Bool {
        if case .open = state { return true }
        return false
    }

    var isChecking: Bool {
        if case .checking = state { return true }
        return false
    }

    func check() async {
        guard !isOpen else { return }
        state = .checking
        var request = URLRequest(url: TrialConfig.serverBaseURL.appendingPathComponent(TrialConfig.statusPath))
        request.timeoutInterval = TrialConfig.requestTimeout
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                state = .unreachable
                return
            }
            let payload = try JSONDecoder().decode(TrialStatusResponse.self, from: data)
            await MainActor.run {
                if payload.open {
                    state = .open
                } else {
                    message = payload.message
                    until = payload.until
                    state = .closed
                }
            }
        } catch {
            await MainActor.run {
                state = .unreachable
            }
        }
    }
}

private struct TrialStatusResponse: Decodable {
    let open: Bool
    let until: TimeInterval?
    let message: String?
}