import SwiftUI
import WellSpentREST

/// Pushed from the login screen: email, then the emailed code plus a new password, then a confirmation.
struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ForgotPasswordViewModel

    init(publicRESTClient: WellSpentREST.Client, email: String) {
        _viewModel = State(wrappedValue: ForgotPasswordViewModel(publicRESTClient: publicRESTClient, email: email))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                switch viewModel.step {
                case .email: emailStep
                case .code: codeStep
                case .done: doneStep
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Reset password")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.step == .done)
        .accessibilityIdentifier("forgotPasswordView")
    }

    private var emailStep: some View {
        Group {
            Text("Enter the email you signed up with and we'll send you a 6-digit code.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            HomeCard {
                VStack(spacing: 14) {
                    LabeledFieldBox(
                        label: Text("Email"),
                        footnote: Text("Signed up with Apple or Google? There's no password to reset: use that button on the log in screen.")
                    ) {
                        TextField("Email", text: $viewModel.email)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("forgotPasswordEmailField")
                    }
                    errorBanner
                    Button {
                        Task { await viewModel.requestCode() }
                    } label: {
                        if viewModel.isWorking { ProgressView().tint(.white) } else { Text("Send code") }
                    }
                    .buttonStyle(PrimaryActionButtonStyle())
                    .disabled(!viewModel.canRequestCode)
                    .accessibilityIdentifier("forgotPasswordSendCodeButton")
                }
            }
        }
    }

    private var codeStep: some View {
        Group {
            Text("If an account exists for \(viewModel.email), we sent a code. It expires in 10 minutes.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            HomeCard {
                VStack(spacing: 14) {
                    LabeledFieldBox(label: Text("Code")) {
                        TextField("6-digit code", text: $viewModel.code)
                            .keyboardType(.numberPad)
                            .textContentType(.oneTimeCode)
                            .accessibilityIdentifier("forgotPasswordCodeField")
                    }
                    LabeledFieldBox(
                        label: Text("New password"),
                        footnote: Text("At least 8 characters, with upper and lower case, a number and a symbol.")
                    ) {
                        SecureField("New password", text: $viewModel.newPassword)
                            .textContentType(.newPassword)
                            .accessibilityIdentifier("forgotPasswordNewPasswordField")
                    }
                    errorBanner
                    Button {
                        Task { await viewModel.resetPassword() }
                    } label: {
                        if viewModel.isWorking { ProgressView().tint(.white) } else { Text("Reset password") }
                    }
                    .buttonStyle(PrimaryActionButtonStyle())
                    .disabled(!viewModel.canReset)
                    .accessibilityIdentifier("forgotPasswordResetButton")
                }
            }
            resendButton
        }
    }

    private var doneStep: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 44))
                .foregroundStyle(.green)
            Text("Password updated")
                .font(.title3.weight(.semibold))
            Text("You've been signed out everywhere. Log in with your new password.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Back to log in") { dismiss() }
                .buttonStyle(PrimaryActionButtonStyle())
                .accessibilityIdentifier("forgotPasswordDoneButton")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 32)
        .accessibilityIdentifier("forgotPasswordDone")
    }

    @ViewBuilder
    private var errorBanner: some View {
        if let message = viewModel.errorMessage {
            InlineErrorBanner(message: message)
                .accessibilityIdentifier("forgotPasswordErrorMessage")
        }
    }

    /// Counts down the 60-second cooldown before another code can be requested.
    private var resendButton: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = Int((viewModel.cooldownEndsAt?.timeIntervalSince(context.date) ?? 0).rounded(.up))
            Button {
                Task { await viewModel.requestCode(showCodeStep: false) }
            } label: {
                if remaining > 0 {
                    Text("Send a new code in \(Duration.seconds(remaining).formatted(.time(pattern: .minuteSecond)))")
                        .monospacedDigit()
                } else {
                    Text("Send a new code")
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .disabled(viewModel.isWorking || remaining > 0)
            .accessibilityIdentifier("forgotPasswordResendButton")
        }
    }
}
