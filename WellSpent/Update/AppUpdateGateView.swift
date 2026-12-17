import SwiftUI

/// Replaces the app outright (no dismiss, no "later") while the build is too
/// old, the same way the verification gate does.
struct AppUpdateGateView: View {
    let policy: AppUpdatePolicy
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 22))
                .accessibilityHidden(true)

            Text("Update required")
                .font(.title.weight(.bold))
                .padding(.top, 28)
                .accessibilityIdentifier("appUpdateTitle")
            Text("A new version of WellSpent is available. Please update to keep using the app.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 10)

            Button {
                if let url = URL(string: policy.updateURL) { openURL(url) }
            } label: {
                Text("Update")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(.white)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.top, 32)
            .accessibilityIdentifier("appUpdateButton")

            if let build = AppUpdatePolicy.currentBuild {
                Text("You have build \(build) · build \(policy.minimumBuild) or newer is required")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 16)
            }
        }
        .frame(maxWidth: 300)
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}
