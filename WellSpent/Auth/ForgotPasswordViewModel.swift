import Observation
import SwiftUI
import WellSpentAPI
import WellSpentREST
import os

/// Forgot-password: request an emailed 6-digit code, then set a new password with it.
@MainActor
@Observable
final class ForgotPasswordViewModel {
    enum Step: Equatable { case email, code, done }

    var email = ""
    var code = ""
    var newPassword = ""
    private(set) var step: Step = .email
    private(set) var isWorking = false
    private(set) var errorMessage: String?
    private(set) var cooldownEndsAt: Date?

    private let publicRESTClient: WellSpentREST.Client
    private static let logger = AppLogger.logger("ForgotPassword")
    /// Matches the backend's 60-second resend cooldown.
    private static let resendCooldown: TimeInterval = 60

    init(publicRESTClient: WellSpentREST.Client, email: String = "") {
        self.publicRESTClient = publicRESTClient
        self.email = email
    }

    var canRequestCode: Bool {
        LoginViewModel.isValidEmail(email) && !isWorking
    }

    var canReset: Bool {
        Self.isValidCode(code) && !newPassword.isEmpty && !isWorking
    }

    var isInCooldown: Bool {
        guard let cooldownEndsAt else { return false }
        return cooldownEndsAt > Date()
    }

    static func isValidCode(_ code: String) -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespaces)
        return trimmed.count == 6 && trimmed.allSatisfy(\.isNumber)
    }

    /// `showCodeStep` is false for "send a new code", which stays on the code screen.
    func requestCode(showCodeStep: Bool = true) async {
        guard canRequestCode, !isInCooldown || showCodeStep else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        let fallback = String(localized: "Couldn't send the code. Try again in a moment.", locale: AppLanguageStore.currentLocale)
        do {
            let output = try await publicRESTClient.forgotPassword(.init(body: .json(.init(email: email.trimmingCharacters(in: .whitespaces)))))
            switch output {
            case .ok:
                cooldownEndsAt = Date().addingTimeInterval(Self.resendCooldown)
                if showCodeStep { step = .code }
            case .badRequest:
                // The only 400 is the resend cooldown: the account exists and a code was just sent, so go on to entering it.
                Self.logger.info("forgotPassword.request cooldown")
                errorMessage = String(localized: "A code was just sent. Wait a minute before asking for another.", locale: AppLanguageStore.currentLocale)
                if showCodeStep { step = .code }
            case .tooManyRequests:
                errorMessage = String(localized: "Too many attempts. Please try again later.", locale: AppLanguageStore.currentLocale)
            default:
                Self.logger.error("forgotPassword.request unexpected response")
                errorMessage = fallback
            }
        } catch {
            Self.logger.error("forgotPassword.request failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
        }
    }

    func resetPassword() async {
        guard canReset else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        let fallback = String(localized: "Couldn't reset the password. Try again in a moment.", locale: AppLanguageStore.currentLocale)
        do {
            let output = try await publicRESTClient.resetPassword(.init(body: .json(.init(
                email: email.trimmingCharacters(in: .whitespaces),
                code: code.trimmingCharacters(in: .whitespaces),
                newPassword: newPassword
            ))))
            switch output {
            case .ok:
                step = .done
                code = ""
                newPassword = ""
            case .badRequest(let badRequest):
                let message = (try? badRequest.body.json.message) ?? ""
                // A rules message names the password; anything else is the generic wrong-or-expired code.
                errorMessage = message.hasPrefix("password")
                    ? message
                    : String(localized: "That code is wrong or has expired. Check the email, or ask for a new code.", locale: AppLanguageStore.currentLocale)
            case .tooManyRequests:
                errorMessage = String(localized: "Too many attempts. Please try again later.", locale: AppLanguageStore.currentLocale)
            default:
                Self.logger.error("forgotPassword.reset unexpected response")
                errorMessage = fallback
            }
        } catch {
            Self.logger.error("forgotPassword.reset failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
        }
    }
}
