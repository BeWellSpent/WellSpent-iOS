import XCTest

/// Forgot password from the log in screen: ask for a code, then a wrong code is refused with an error and the user stays on the screen.
/// Needs a live backend. Uses a made-up address, so no email is sent and no account is touched; the real emailed code cannot be read here.
final class ForgotPasswordSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testRequestCodeThenWrongCodeIsRefused() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetSession"]
        app.launch()

        let link = app.buttons["forgotPasswordLink"]
        XCTAssertTrue(link.waitForExistence(timeout: 10), "the log in screen should offer Forgot password")
        link.tap()

        let send = app.buttons["forgotPasswordSendCodeButton"]
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        XCTAssertFalse(send.isEnabled, "nothing to send until an email is typed")

        let email = app.textFields["forgotPasswordEmailField"]
        email.tap()
        email.typeText("nobody-\(Int(Date().timeIntervalSince1970))@example.com")
        XCTAssertTrue(send.isEnabled)
        send.tap()

        let codeField = app.textFields["forgotPasswordCodeField"]
        XCTAssertTrue(codeField.waitForExistence(timeout: 10), "any address moves on to the code step, so accounts can't be probed")
        let reset = app.buttons["forgotPasswordResetButton"]
        XCTAssertFalse(reset.isEnabled)

        codeField.tap()
        codeField.typeText("000000")
        let password = app.secureTextFields["forgotPasswordNewPasswordField"]
        password.tap()
        password.typeText("Sm0ke-Other-Passw0rd!")
        XCTAssertTrue(reset.isEnabled)
        reset.tap()

        XCTAssertTrue(app.descendants(matching: .any)["forgotPasswordErrorMessage"].waitForExistence(timeout: 10), "a wrong code must be refused")
        XCTAssertTrue(codeField.exists, "the user stays on the code step")
    }
}
