import Testing
import WellSpentREST
@testable import WellSpent

@Suite("ForgotPasswordViewModel")
@MainActor
struct ForgotPasswordViewModelTests {
    private func makeViewModel(email: String = "") -> ForgotPasswordViewModel {
        ForgotPasswordViewModel(publicRESTClient: RESTClient.makePublicClient(baseURL: "http://localhost:1"), email: email)
    }

    @Test("starts on the email step, prefilled from the login screen")
    func startsOnEmail() {
        let viewModel = makeViewModel(email: "ada@example.com")
        #expect(viewModel.step == .email)
        #expect(viewModel.email == "ada@example.com")
    }

    @Test("a code is only requested for something shaped like an email")
    func canRequestCode() {
        let viewModel = makeViewModel()
        #expect(!viewModel.canRequestCode)
        viewModel.email = "not-an-email"
        #expect(!viewModel.canRequestCode)
        viewModel.email = "ada@example.com"
        #expect(viewModel.canRequestCode)
    }

    @Test("the code must be exactly six digits", arguments: [
        ("123456", true), (" 123456 ", true), ("12345", false), ("1234567", false), ("12a456", false), ("", false)
    ])
    func codeShape(code: String, valid: Bool) {
        #expect(ForgotPasswordViewModel.isValidCode(code) == valid)
    }

    @Test("reset needs a valid code and a new password")
    func canReset() {
        let viewModel = makeViewModel(email: "ada@example.com")
        #expect(!viewModel.canReset)
        viewModel.code = "123456"
        #expect(!viewModel.canReset)
        viewModel.newPassword = "NewPassw0rd!"
        #expect(viewModel.canReset)
        viewModel.code = "12"
        #expect(!viewModel.canReset)
    }

    @Test("no cooldown until a code has been sent")
    func noCooldownAtStart() {
        #expect(!makeViewModel().isInCooldown)
    }
}
