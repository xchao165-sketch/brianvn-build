import SwiftUI

struct UpdateRequiredView: View {
    @Environment(\.appLanguage) private var language
    let requiredVersion: String
    let currentVersion: String
    let updateURL: URL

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

                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)

                VStack(spacing: 6) {
                    Text(language.text("update.required_title"))
                        .font(.title2.bold())
                    Text(language.text("update.required_message", currentVersion, requiredVersion))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button {
                    UIApplication.shared.open(updateURL)
                } label: {
                    Text(language.text("update.required_button"))
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)

                Spacer()
            }
            .padding(24)
            .frame(maxWidth: 460)
        }
    }
}
