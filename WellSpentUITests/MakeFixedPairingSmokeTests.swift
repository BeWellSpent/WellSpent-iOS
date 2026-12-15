import XCTest

/// Making a variable transaction fixed shows the pair at once (#164), without relaunching the app.
/// Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class MakeFixedPairingSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testMakeFixedShowsTheLinkedPairWithoutRestart() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest MakeFixed \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
        let name = "UITest make fixed"
        let nameField = app.textFields["transactionNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["transactionAmountField"]
        amountField.tap()
        amountField.typeText("30")
        app.buttons["transactionPaymentMethodPicker"].tap()
        app.buttons["transactionPaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveTransactionButton"].tap()
        let row = app.staticTexts[name]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["expandMatchedFixed_\(name)"].exists)

        row.press(forDuration: 1.2)
        app.buttons["createFixedFromTransaction_\(name)"].tap()
        app.buttons["createFixedFromTransactionButton"].tap()

        XCTAssertTrue(app.buttons["expandMatchedFixed_\(name)"].waitForExistence(timeout: 10), "the variable row shows its linked fixed bill without a restart")

        // Tapping the row itself (not the chevron) expands and collapses the linked bill (#165).
        let linked = app.descendants(matching: .any)["matchedFixedExpense_\(name)"]
        row.tap()
        XCTAssertTrue(linked.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertFalse(linked.waitForExistence(timeout: 2))

        deleteCurrentBudget(app)
    }
}
