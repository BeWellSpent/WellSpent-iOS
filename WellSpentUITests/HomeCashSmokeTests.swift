import XCTest

/// Setup will not finish without a checking account and its balance, and Home then shows that real cash under
/// "Your cash". Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class HomeCashSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSetupNeedsCheckingAndHomeShowsItsBalance() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        // finishBudgetSetup checks Continue is off until a checking account is added, then adds one with 1000.
        createBudget(app, name: "UITest Cash \(Int(Date().timeIntervalSince1970))")

        app.tabBars.buttons["Home"].tap()
        let checking = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'homePersonChecking_'"))
        XCTAssertTrue(checking.firstMatch.waitForExistence(timeout: 15), "Home should show the checking balance under Your cash")
        XCTAssertFalse(checking.firstMatch.label.contains("this period"), "The checking line shows the balance only, not a change")
        let needsChecking = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'homePersonNeedsChecking_'"))
        XCTAssertEqual(needsChecking.count, 0, "With a checking balance there is nothing to ask for")

        deleteCurrentBudget(app)
    }
}
