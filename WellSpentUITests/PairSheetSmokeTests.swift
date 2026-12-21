import XCTest

/// The Pair sheet shows the payment being paired with its account and owner, and Confirm stays off until a bill is picked.
/// Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class PairSheetSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPairSheetShowsTheSourcePaymentAndGatesConfirm() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest PairSheet \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
        let name = "UITest pair sheet"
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

        row.press(forDuration: 1.2)
        app.buttons["flagForReview_\(name)"].tap()

        let source = app.descendants(matching: .any)["pairSourceCard"]
        XCTAssertTrue(source.waitForExistence(timeout: 10), "the sheet names the payment being paired")
        XCTAssertTrue(source.staticTexts["UITest Card"].exists, "and the account it came from")
        XCTAssertFalse(app.buttons["confirmMarkForReview"].isEnabled, "nothing picked yet")

        app.buttons["sheetCancelButton"].tap()
        deleteCurrentBudget(app)
    }

    /// The Match sheet names the bill being matched and keeps Match off until something is selected, then allows a selection under or over the plan.
    @MainActor
    func testMatchSheetShowsTheBillAndGatesMatch() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest MatchSheet \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
        let variableName = "UITest match pick"
        let variableField = app.textFields["transactionNameField"]
        variableField.tap()
        variableField.typeText(variableName)
        let variableAmount = app.textFields["transactionAmountField"]
        variableAmount.tap()
        variableAmount.typeText("12")
        app.buttons["transactionPaymentMethodPicker"].tap()
        app.buttons["transactionPaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveTransactionButton"].tap()
        XCTAssertTrue(app.staticTexts[variableName].waitForExistence(timeout: 10))

        app.buttons["addTransactionButton"].tap()
        app.buttons["addFixedExpenseMenuItem"].tap()
        let name = "UITest match sheet"
        let nameField = app.textFields["fixedExpenseNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["fixedExpenseAmountField"]
        amountField.tap()
        amountField.typeText("30")
        app.buttons["fixedExpensePaymentMethodPicker"].tap()
        app.buttons["fixedExpensePaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveFixedExpenseButton"].tap()

        let row = app.staticTexts[name]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.press(forDuration: 1.2)
        app.buttons["matchTransactions_\(name)"].tap()

        XCTAssertTrue(app.descendants(matching: .any)["matchSourceCard"].waitForExistence(timeout: 10), "the sheet names the bill being matched")
        XCTAssertFalse(app.buttons["confirmMatchTransactions"].isEnabled, "nothing selected yet")

        // A selection below the bill's amount can still be matched; the sheet says what it will be paid at.
        app.buttons["matchTransactionsCandidate_\(variableName)"].tap()
        XCTAssertTrue(app.buttons["confirmMatchTransactions"].isEnabled, "any selection can be matched, under or over the plan")
        XCTAssertTrue(app.staticTexts["matchPaidAtNote"].waitForExistence(timeout: 5))

        app.buttons["sheetCancelButton"].tap()
        deleteCurrentBudget(app)
    }
}
