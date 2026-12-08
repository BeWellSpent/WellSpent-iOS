import XCTest

/// Settings no longer lists bank connections (they are managed per budget, under More › Bank Connections), so
/// stale or disconnected links never show there. Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class SettingsNoBankListSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSettingsHasNoBankConnectionsList() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Settings \(Int(Date().timeIntervalSince1970))")

        XCTAssertTrue(openBudgetMenu(app))
        let settings = app.buttons["settingsButton"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.descendants(matching: .any)["settingsFirstNameField"].waitForExistence(timeout: 10), "Settings should open")
        XCTAssertFalse(app.buttons["connectBankButton"].exists, "Settings must not list or connect banks; that lives in the budget's Bank Connections")

        app.terminate()
        app.launchArguments = []
        app.launch()
        deleteCurrentBudget(app)
    }
}
