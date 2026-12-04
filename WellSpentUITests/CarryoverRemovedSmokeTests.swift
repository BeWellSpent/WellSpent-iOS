import XCTest

/// Carryover and the new-period review are gone: Preferences offers no carryover switch, and a fresh budget opens straight on Home.
/// Needs a live backend and a seeded account (`UITEST_EMAIL`/`UITEST_PASSWORD`).
final class CarryoverRemovedSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPreferencesHasNoCarryoverToggle() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest NoCarry \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        XCTAssertFalse(app.buttons["confirmPeriodReviewButton"].exists, "no review gate after setup")
        XCTAssertTrue(openBudgetMenu(app))
        let preferences = app.buttons["preferencesNavLink"]
        XCTAssertTrue(preferences.waitForExistence(timeout: 10))
        preferences.tap()
        XCTAssertTrue(app.switches["plannedAmountSyncToggle"].waitForExistence(timeout: 10), "the other budget settings still show")
        XCTAssertFalse(app.switches["carryoverToggle"].exists, "the carryover switch is removed")

        // Relaunch (keeping the session) so cleanup starts from Home, not from inside Preferences.
        app.terminate()
        app.launchArguments = []
        app.launch()

        deleteCurrentBudget(app)
    }
}
