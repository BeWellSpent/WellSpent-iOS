import XCTest

/// A transaction row swipes with at most two actions per side, the hold menu lists every action, and
/// Preferences > Swipe actions changes what a swipe shows. Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class SwipeActionsSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSwipeShowsTwoPerSideHoldShowsAllAndPreferencesChangeIt() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Swipe \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
        let name = "UITest swipe row"
        let nameField = app.textFields["transactionNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["transactionAmountField"]
        amountField.tap()
        amountField.typeText("25")
        app.buttons["transactionPaymentMethodPicker"].tap()
        app.buttons["transactionPaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveTransactionButton"].tap()
        let row = app.staticTexts[name]
        XCTAssertTrue(row.waitForExistence(timeout: 10))

        // Defaults: Edit and Split on the right, Exclude and Delete on the left; the rest wait in the hold menu.
        row.swipeRight()
        XCTAssertTrue(app.buttons["editTransaction_\(name)"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["flagForReview_\(name)"].exists, "Pair is not one of the two swipe actions")
        row.swipeLeft()
        XCTAssertTrue(app.buttons["deleteTransaction_\(name)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["excludeTransaction_\(name)"].exists)
        XCTAssertFalse(app.buttons["flagForReview_\(name)"].exists)

        row.press(forDuration: 1.2)
        for id in ["editTransaction", "flagForReview", "excludeTransaction", "deleteTransaction"] {
            XCTAssertTrue(app.buttons["\(id)_\(name)"].waitForExistence(timeout: 5), "the hold menu lists \(id)")
        }
        app.tap()

        // Swap Exclude for Pair on the left, then the swipe shows Pair and Delete.
        XCTAssertTrue(openBudgetMenu(app))
        app.buttons["preferencesNavLink"].tap()
        app.buttons["swipeActionsLink"].tap()
        app.buttons["swipeActionsRow_spending_trailing"].tap()
        app.buttons["swipeActionPicker_first"].tap()
        app.buttons["Pair"].tap()
        XCTAssertTrue(app.buttons["swipeActionPicker_first"].exists)

        app.terminate()
        app.launchArguments = []
        app.launch()
        app.tabBars.buttons["Home"].tap()
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        let again = app.staticTexts[name]
        XCTAssertTrue(again.waitForExistence(timeout: 15))
        again.swipeLeft()
        XCTAssertTrue(app.buttons["flagForReview_\(name)"].waitForExistence(timeout: 5), "the chosen action now swipes")
        XCTAssertFalse(app.buttons["excludeTransaction_\(name)"].exists)

        deleteCurrentBudget(app)
    }
}
