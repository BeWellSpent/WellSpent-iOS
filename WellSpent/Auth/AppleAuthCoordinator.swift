import AuthenticationServices
import Foundation
import Observation
import os
import UIKit
import WellSpentREST

/// Drives native Sign in with Apple.
///
/// Far simpler than `GoogleAuthCoordinator`: `ASAuthorizationAppleIDProvider`
/// hands back a signed identity token directly, so there is no browser sheet,
/// no `state` round trip, no redirect URI, and none of the Universal Link
/// machinery that took four attempts to get right for Google. The button
/// itself (`SignInWithAppleButton`) owns the request/response plumbing; this
/// type only turns the resulting credential into a session.
@MainActor
@Observable
final class AppleAuthCoordinator: NSObject {
    private static let logger = AppLogger.logger("AppleAuth")

    private(set) var isSigningIn = false
    private(set) var errorMessage: String?

    /// Held so neither is deallocated mid-flow — `ASAuthorizationController`
    /// doesn't retain itself, same caveat as `ASWebAuthenticationSession` in
    /// `GoogleAuthCoordinator`.
    private var activeController: ASAuthorizationController?
    private var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?

    /// What proves a fresh Apple sign-in for a sensitive action: the identity token and the raw nonce it was bound to.
    struct ReauthProof: Equatable {
        let identityToken: String
        let nonce: String
    }

    /// Presents the system Sign in with Apple sheet and, on success, exchanges
    /// the resulting credential for a session.
    ///
    /// Drives `ASAuthorizationController` directly rather than going through
    /// SwiftUI's `SignInWithAppleButton`, because the UI uses a compact
    /// logo-only button (permitted by the HIG when space is constrained) and
    /// that wrapper only renders the full-width labelled variant.
    func signIn(session: SessionStore) async {
        guard !isSigningIn else { return }
        isSigningIn = true
        errorMessage = nil
        defer { isSigningIn = false }

        let credential: ASAuthorizationAppleIDCredential
        let nonce = OAuthProof.randomToken()
        do {
            credential = try await requestCredential(nonce: nonce)
        } catch let authError as ASAuthorizationError where authError.code == .canceled {
            // Dismissing the sheet is a normal outcome, not worth surfacing —
            // same treatment GoogleAuthCoordinator gives its own cancellation.
            return
        } catch {
            Self.logger.error("authorization failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = Self.genericErrorMessage()
            return
        }

        await submit(credential: credential, nonce: nonce, session: session)
    }

    /// Shows the Apple sheet again and returns the fresh identity token with its nonce, to confirm a sensitive action
    /// such as deleting the account. Nil when cancelled or failed (`errorMessage` is set on failure).
    func freshIdentityToken() async -> ReauthProof? {
        guard !isSigningIn else { return nil }
        isSigningIn = true
        errorMessage = nil
        defer { isSigningIn = false }

        let nonce = OAuthProof.randomToken()
        do {
            let credential = try await requestCredential(nonce: nonce)
            guard let token = Self.string(from: credential.identityToken) else {
                Self.logger.error("reauth credential carried no identity token")
                errorMessage = Self.genericErrorMessage()
                return nil
            }
            return ReauthProof(identityToken: token, nonce: nonce)
        } catch let authError as ASAuthorizationError where authError.code == .canceled {
            return nil
        } catch {
            Self.logger.error("reauth authorization failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = Self.genericErrorMessage()
            return nil
        }
    }

    /// Apple puts `nonce` into the identity token as given, so only its hash is sent here; the raw value goes to our server.
    private func requestCredential(nonce: String) async throws -> ASAuthorizationAppleIDCredential {
        try await withCheckedThrowingContinuation { continuation in
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = [.fullName, .email]
            request.nonce = OAuthProof.sha256Hex(nonce)

            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self

            self.continuation = continuation
            self.activeController = controller
            controller.performRequests()
        }
    }

    private func resume(with result: Result<ASAuthorizationAppleIDCredential, Error>) {
        // Guard against a delegate firing twice — resuming a continuation more
        // than once traps.
        guard let continuation else { return }
        self.continuation = nil
        activeController = nil
        continuation.resume(with: result)
    }

    func submit(credential: ASAuthorizationAppleIDCredential, nonce: String, session: SessionStore) async {
        guard let identityToken = Self.string(from: credential.identityToken) else {
            Self.logger.error("credential carried no identity token")
            errorMessage = Self.genericErrorMessage()
            return
        }
        // Apple returns the name only on the very first authorization and
        // never again, so it has to be forwarded now or it's lost — the
        // backend stores it at account-creation time and never overwrites it.
        let name = Self.nameComponents(from: credential.fullName)
        let authorizationCode = Self.string(from: credential.authorizationCode) ?? ""

        do {
            let output = try await session.publicRESTClient.signInWithApple(.init(body: .json(.init(
                identityToken: identityToken,
                authorizationCode: authorizationCode,
                firstName: name.first,
                lastName: name.last,
                language: "",
                currency: "",
                deviceId: session.deviceID,
                nonce: nonce
            ))))
            switch output {
            case .ok(let ok):
                let body = try ok.body.json
                session.startSession(accessToken: body.accessToken, refreshToken: body.refreshToken)
            case .badRequest:
                errorMessage = Self.errorMessage(forRESTCode: "invalid_argument")
            case .forbidden:
                errorMessage = Self.errorMessage(forRESTCode: "forbidden")
            default:
                errorMessage = Self.genericErrorMessage()
            }
        } catch {
            Self.logger.error("signInWithApple REST call failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? Self.genericErrorMessage()
        }
    }

    // MARK: - Pure helpers

    /// Splits Apple's `PersonNameComponents` into the two flat fields the RPC
    /// carries. Both are empty for a returning user, since Apple only ever
    /// populates the name once.
    nonisolated static func nameComponents(from components: PersonNameComponents?) -> (first: String, last: String) {
        guard let components else { return ("", "") }
        return (components.givenName ?? "", components.familyName ?? "")
    }

    nonisolated static func string(from data: Data?) -> String? {
        guard let data, !data.isEmpty else { return nil }
        let value = String(decoding: data, as: UTF8.self)
        return value.isEmpty ? nil : value
    }

    nonisolated static func genericErrorMessage() -> String {
        String(localized: "Apple sign-in failed. Please try again.", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
    }

    /// Maps backend REST error codes (see
    /// `WellSpent-backend/src/WellSpent.Api/Errors/ErrorHandlingMiddleware.cs`)
    /// to user-facing copy, mirroring `LoginViewModel`'s REST error mapping.
    /// Goes through `String(localized:bundle:locale:)` since this runs
    /// outside a SwiftUI view body.
    nonisolated static func errorMessage(forRESTCode code: String) -> String {
        switch code {
        case "invalid_argument":
            return String(
                localized: "Apple sign-in couldn't be verified. Please try again.",
                locale: AppLanguageStore.currentLocale
            )
        case "forbidden":
            return String(
                localized: "This account can't sign in right now.",
                locale: AppLanguageStore.currentLocale
            )
        default:
            return genericErrorMessage()
        }
    }
}

extension AppleAuthCoordinator: ASAuthorizationControllerDelegate {
    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            Self.logger.error("authorization returned an unexpected credential type")
            resume(with: .failure(ASAuthorizationError(.invalidResponse)))
            return
        }
        resume(with: .success(credential))
    }

    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        resume(with: .failure(error))
    }
}

extension AppleAuthCoordinator: ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first ?? ASPresentationAnchor()
    }
}
