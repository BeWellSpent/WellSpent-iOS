import SwiftUI
import os

/// Confirms account deletion with proof it is the owner: the password, or a fresh Apple/Google sign-in when the
/// account has none. A stolen access token alone must not be able to do this (#153).
struct DeleteAccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    let viewModel: SettingsViewModel
    let onDeleted: () -> Void

    @State private var password = ""
    @State private var apple = AppleAuthCoordinator()
    @State private var google = GoogleAuthCoordinator()

    private static let logger = AppLogger.logger("DeleteAccount")

    private var isBusy: Bool { viewModel.isDeleting || apple.isSigningIn || google.isSigningIn }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("This will immediately deactivate your account. You will be signed out and will not be able to log back in. Contact support within 30 days if you want to recover it.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    switch viewModel.deletionMethod {
                    case .password: passwordProof
                    case .apple: providerProof(
                        explanation: Text("You signed up with Apple, so there is no password. Sign in with Apple once more and the account is deleted."),
                        button: Text("Continue with Apple"),
                        identifier: "deleteAccountAppleButton") { await confirmWithApple() }
                    case .google: providerProof(
                        explanation: Text("You signed up with Google, so there is no password. Sign in with Google once more and the account is deleted."),
                        button: Text("Continue with Google"),
                        identifier: "deleteAccountGoogleButton") { await confirmWithGoogle() }
                    }

                    if let message = viewModel.deleteErrorMessage ?? apple.errorMessage ?? google.errorMessage {
                        InlineErrorBanner(message: message)
                            .accessibilityIdentifier("deleteAccountErrorMessage")
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .sheetChrome(Text("Delete your account")) { dismiss() }
            .interactiveDismissDisabled(isBusy)
        }
        .presentationDetents([.medium, .large])
        .onAppear { viewModel.clearDeleteError() }
    }

    @ViewBuilder
    private var passwordProof: some View {
        LabeledFieldBox(label: Text("Password"), footnote: Text("We ask so nobody else holding your phone, or a copy of your session, can delete it.")) {
            SecureField("Password", text: $password)
                .textContentType(.password)
                .accessibilityIdentifier("deleteAccountPasswordField")
        }

        Button {
            Task { await confirm(.password(password)) }
        } label: {
            if viewModel.isDeleting { ProgressView() } else { Text("Delete Account") }
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .frame(maxWidth: .infinity, minHeight: 52)
        .disabled(password.isEmpty || isBusy)
        .accessibilityIdentifier("deleteAccountConfirmButton")
    }

    @ViewBuilder
    private func providerProof(explanation: Text, button: Text, identifier: String, action: @escaping () async -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Confirm it's you").font(.subheadline.weight(.semibold))
            explanation.font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18))

        Button {
            Task { await action() }
        } label: {
            if isBusy { ProgressView() } else { button }
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .frame(maxWidth: .infinity, minHeight: 52)
        .disabled(isBusy)
        .accessibilityIdentifier(identifier)
    }

    private func confirmWithApple() async {
        guard let proof = await apple.freshIdentityToken() else { return }
        await confirm(.appleIdentityToken(proof.identityToken, nonce: proof.nonce))
    }

    private func confirmWithGoogle() async {
        guard let grant = await google.freshAuthorizationCode(session: session) else { return }
        await confirm(.googleCode(grant.code, codeVerifier: grant.codeVerifier))
    }

    private func confirm(_ proof: SettingsViewModel.DeletionProof) async {
        if await viewModel.deleteAccount(proof: proof) {
            Self.logger.info("account deleted")
            dismiss()
            onDeleted()
        }
    }
}
