//
//  LicenseGateView.swift
//  BRIANVN
//
//  Gate shown until the license key is verified. Reconstructed from the
//  IPA binary: state fields _isLicensed / _isVerifying / _message, and the
//  hardcoded Vietnamese copy recovered from the binary's string constants.
//
//  Generic over LicenseProviding so QA builds (QA_NO_KEY) can drive the SAME
//  gate UI with QALicenseProvider while production keeps LicenseManager.
//

import SwiftUI

struct LicenseGateView<Provider: LicenseProviding>: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var licenseManager: Provider
    @State private var key = ""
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

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)

                VStack(spacing: 6) {
                    Text(language.text("onboarding.welcome_title"))
                        .font(.title2.bold())
                    Text("Nhập key để mở khóa ứng dụng")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                SecureField("Key", text: $key)
                    .textContentType(.oneTimeCode)
                    .submitLabel(.done)
                    .padding(12)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                    .onSubmit { submit() }
                    .disabled(licenseManager.isVerifying)

                if let message = licenseManager.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                Button {
                    submit()
                } label: {
                    Group {
                        if licenseManager.isVerifying {
                            ProgressView().controlSize(.small)
                        } else {
                            Text(language.text("common.ok")).fontWeight(.semibold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(key.isEmpty || licenseManager.isVerifying)

                Text("Nhập key để tiếp tục sử dụng BRIAN VN.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Spacer()
            }
            .padding(24)
            .frame(maxWidth: 460)
        }
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3)) { appeared = true }
        }
    }

    private func submit() {
        licenseManager.verify(key)
    }
}