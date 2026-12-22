import XCTest

/// Deleting the account asks for proof of ownership: a wrong password is refused with the server's message and the
/// account stays signed in. Never submits the right password, so the seeded account survives.
/// Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class DeleteAccountProofSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testWrongPasswordIsRefused() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Delete \(Int(Date().timeIntervalSince1970))")

        XCTAssertTrue(openBudgetMenu(app))
        let settings = app.buttons["settingsButton"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let deleteButton = app.buttons["deleteAccountButton"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 10))
        deleteButton.tap()

        let field = app.secureTextFields["deleteAccountPasswordField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "the sheet should ask for the password")
        let confirm = app.buttons["deleteAccountConfirmButton"]
        XCTAssertFalse(confirm.isEnabled, "nothing to submit until a password is typed")

        field.tap()
        field.typeText("definitely-not-the-password")
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()

        XCTAssertTrue(app.descendants(matching: .any)["deleteAccountErrorMessage"].waitForExistence(timeout: 10), "a wrong password must be refused")
        XCTAssertTrue(field.exists, "the sheet stays open and the user stays signed in")

        app.terminate()
        app.launchArguments = []
        app.launch()
        deleteCurrentBudget(app)
    }
}
