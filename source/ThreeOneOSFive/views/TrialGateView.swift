//
//  TrialGateView.swift
//  BRIANVN
//
//  Gate for the TRIAL build: shows the trial state and, when the trial is
//  closed or unreachable, markets the paid version (key) to the user.
//

import SwiftUI

struct TrialGateView: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var trialGate: TrialGate
    @State private var appeared = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppTheme.accent.opacity(0.18), Color(.systemBackground)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                Spacer()

                Image(systemName: iconName)
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(tint)

                VStack(spacing: 6) {
                    Text(title)
                        .font(.title2.bold())
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if let message = trialGate.message, trialGate.state != .checking {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                if let until = trialGate.until, until > 0 {
                    Text("Lần mở trial tiếp theo do chủ server quyết định.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                if trialGate.isChecking {
                    ProgressView()
                } else {
                    Button {
                        Task { await trialGate.check() }
                    } label: {
                        Text(language.text("common.ok"))
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
                }

                HStack(spacing: 24) {
                    Link("Telegram: nguyen_quan_dz", destination: URL(string: "https://t.me/nguyen_quan_dz")!)
                    Link("Zalo: 0379957836", destination: URL(string: "https://zalo.me/0379957836")!)
                }
                .font(.caption)
                .foregroundStyle(AppTheme.accent)

                Spacer()
            }
            .padding(24)
            .frame(maxWidth: 460)
        }
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3)) { appeared = true }
            Task { await trialGate.check() }
        }
    }

    private var iconName: String {
        switch trialGate.state {
        case .open: return "checkmark.seal.fill"
        case .checking: return "hourglass"
        default: return "lock.shield.fill"
        }
    }

    private var tint: Color {
        switch trialGate.state {
        case .open: return .green
        case .checking: return AppTheme.accent
        default: return AppTheme.accent
        }
    }

    private var title: String {
        switch trialGate.state {
        case .open: return "Trial đang mở"
        case .checking: return "Đang kiểm tra trial…"
        case .unreachable: return "Không thể kết nối máy chủ trial"
        case .closed: return "Trial đã đóng"
        }
    }

    private var subtitle: String {
        switch trialGate.state {
        case .open: return "Chào mừng bạn trải nghiệm BRIAN VN miễn phí"
        case .checking: return ""
        case .unreachable: return "Kiểm tra kết nối mạng rồi thử lại."
        case .closed: return "Mua key để sử dụng BRIAN VN trọn vẹn, không bị giới hạn bởi khung giờ trial."
        }
    }
}