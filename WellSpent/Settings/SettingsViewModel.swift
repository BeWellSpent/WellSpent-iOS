import Foundation
import Observation
import WellSpentAPI
import WellSpentREST
import os

@MainActor
@Observable
final class SettingsViewModel {
    var firstName = ""
    var lastName = ""
    var countryCode = ""
    var stateCode = ""
    var filingStatus: Wellspent_V1_FilingStatus = .unspecified
    var taxPaymentFrequency: Wellspent_V1_TaxPaymentFrequency = .unspecified
    var language = "en"
    var currency = "USD"

    var currentPassword = ""
    var newPassword = ""

    private(set) var email = ""
    /// True when `email` is an Apple "Hide My Email" relay alias. Decided by
    /// the backend, not by suffix-matching the relay domain here, so every
    /// client answers it the same way.
    ///
    /// Wraps the generated `hasApplePrivateEmail_p` — swift-protobuf appends
    /// `_p` to any field whose name starts with `has_`, since it reserves
    /// `hasX` for presence accessors. Kept to this one place rather than
    /// letting that artifact spread through the UI.
    private(set) var hasApplePrivateEmail = false
    private(set) var plan: Wellspent_V1_AccountPlan = .unspecified
    private(set) var countries: [Country] = []
    private(set) var isLoading = false
    private(set) var isSavingProfile = false
    private(set) var isChangingPassword = false
    private(set) var isDeleting = false
    private(set) var profileErrorMessage: String?
    private(set) var passwordErrorMessage: String?
    private(set) var passwordChangeSucceeded = false
    private(set) var deleteErrorMessage: String?
    /// Until `load()` says otherwise, assume a password account: the most common case, and the sheet re-reads this when it opens.
    private(set) var signIn = UserRESTMapping.SignInMethods(hasPassword: true, oauthProviders: [])

    private static let logger = AppLogger.logger("Settings")

    /// What proves the owner is at the keyboard before the account is deleted.
    enum DeletionProof: Equatable {
        case password(String)
        case appleIdentityToken(String, nonce: String)
        case googleCode(String, codeVerifier: String)
    }

    enum DeletionMethod: Equatable { case password, apple, google }

    /// A password when the account has one, otherwise the provider it signed up with (Apple first).
    var deletionMethod: DeletionMethod {
        Self.deletionMethod(for: signIn)
    }

    nonisolated static func deletionMethod(for signIn: UserRESTMapping.SignInMethods) -> DeletionMethod {
        if signIn.hasPassword { return .password }
        return signIn.oauthProviders.contains("apple") || !signIn.oauthProviders.contains("google") ? .apple : .google
    }

    /// The country list is served on the REST transport, where it is
    /// cacheable — it is the same three rows for every caller on earth and
    /// changes roughly never. Deliberately the *public* REST client even
    /// here, on an authenticated screen: sending a token would make the
    /// response look user-specific to a cache that cannot know otherwise.
    /// Always Go — the C# backend has no countries endpoint at all, same as
    /// web's `useCountries.ts`.
    private let restClient: WellSpentREST.Client
    /// The C# backend's authenticated client, for GetMe/UpdateMe/ChangePassword/DeleteMe.
    private let csharpAuthenticatedRESTClient: WellSpentREST.Client

    var isUnitedStates: Bool { countryCode == "US" }

    var canSubmitPassword: Bool {
        !currentPassword.isEmpty && RegisterViewModel.passwordError(for: newPassword) == nil && !isChangingPassword
    }

    init(publicRESTClient: WellSpentREST.Client, csharpAuthenticatedRESTClient: WellSpentREST.Client) {
        self.restClient = publicRESTClient
        self.csharpAuthenticatedRESTClient = csharpAuthenticatedRESTClient
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        async let account = UserRESTMapping.currentAccount(restClient: csharpAuthenticatedRESTClient)
        async let countriesResult = try? restClient.enabledCountries()

        if let account = await account {
            apply(account.user)
            signIn = account.signIn
        } else {
            Self.logger.error("settings.load GetMe failed")
        }
        if let fetched = await countriesResult {
            countries = fetched.filter(\.isEnabled)
        }
    }

    /// Internal (not private) so it's directly testable as a pure prefill
    /// step, without needing a live `GetMe` network call.
    func apply(_ user: Wellspent_V1_User) {
        email = user.email
        hasApplePrivateEmail = user.hasApplePrivateEmail_p
        plan = user.plan
        firstName = user.firstName
        lastName = user.lastName
        countryCode = user.countryCode
        stateCode = user.stateCode
        filingStatus = user.filingStatus
        taxPaymentFrequency = user.taxPaymentFrequency
        language = user.language.isEmpty ? "en" : user.language
        currency = user.currency.isEmpty ? "USD" : user.currency
        AppLanguageStore.apply(language)
    }

    /// Saves the profile and, on success, returns the updated `User` so the
    /// caller can propagate it to `BudgetHomeViewModel` without a refetch.
    func saveProfile() async -> Wellspent_V1_User? {
        isSavingProfile = true
        profileErrorMessage = nil
        defer { isSavingProfile = false }

        do {
            let output = try await csharpAuthenticatedRESTClient.updateMe(.init(body: .json(.init(
                firstName: firstName,
                lastName: lastName,
                countryCode: countryCode,
                stateCode: isUnitedStates ? stateCode : "",
                filingStatus: isUnitedStates ? filingStatus.rawValue : 0,
                taxPaymentFrequency: isUnitedStates ? taxPaymentFrequency.rawValue : 0,
                language: language,
                currency: currency
            ))))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                profileErrorMessage = "Couldn't save your profile."
                return nil
            }
            let user = UserRESTMapping.proto(from: body.user)
            apply(user)
            signIn = UserRESTMapping.signInMethods(from: body.user)
            return user
        } catch {
            profileErrorMessage = RESTNetworkError.connectivityMessage(for: error) ?? "Couldn't save your profile."
            return nil
        }
    }

    func changePassword() async {
        guard canSubmitPassword else { return }
        isChangingPassword = true
        passwordErrorMessage = nil
        passwordChangeSucceeded = false
        defer { isChangingPassword = false }

        do {
            let output = try await csharpAuthenticatedRESTClient.changePassword(.init(body: .json(.init(
                currentPassword: currentPassword,
                newPassword: newPassword
            ))))
            switch output {
            case .ok:
                currentPassword = ""
                newPassword = ""
                passwordChangeSucceeded = true
            case .badRequest(let badRequest):
                passwordErrorMessage = (try? badRequest.body.json.message) ?? "Please check your current password and try again."
            default:
                passwordErrorMessage = "Something went wrong. Please try again."
            }
        } catch {
            passwordErrorMessage = RESTNetworkError.connectivityMessage(for: error) ?? "Something went wrong. Please try again."
        }
    }

    func clearDeleteError() { deleteErrorMessage = nil }

    func deleteAccount(proof: DeletionProof) async -> Bool {
        isDeleting = true
        deleteErrorMessage = nil
        defer { isDeleting = false }

        let body: Components.Schemas.DeleteAccountRequest
        switch proof {
        case .password(let password): body = .init(currentPassword: password)
        case .appleIdentityToken(let token, let nonce): body = .init(appleIdentityToken: token, appleNonce: nonce)
        case .googleCode(let code, let verifier): body = .init(googleCode: code, googleCodeVerifier: verifier)
        }
        let fallback = String(localized: "Couldn't delete your account.", locale: AppLanguageStore.currentLocale)
        do {
            switch try await csharpAuthenticatedRESTClient.deleteMe(.init(body: .json(body))) {
            case .ok:
                return true
            case .badRequest(let badRequest):
                deleteErrorMessage = (try? badRequest.body.json.message) ?? fallback
            case .tooManyRequests:
                deleteErrorMessage = String(localized: "Too many attempts. Try again in a few minutes.", locale: AppLanguageStore.currentLocale)
            default:
                deleteErrorMessage = fallback
            }
            Self.logger.error("settings.deleteAccount rejected method=\(String(describing: self.deletionMethod), privacy: .public)")
        } catch {
            Self.logger.error("settings.deleteAccount REST failed: \(error.localizedDescription, privacy: .public)")
            deleteErrorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
        }
        return false
    }
}
