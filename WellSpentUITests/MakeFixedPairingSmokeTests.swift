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

        // A paired row can only be unpaired: Pair is gone from its hold menu.
        row.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["unmarkPaid_\(name)"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["flagForReview_\(name)"].exists, "a paired row does not offer Pair")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()

        deleteCurrentBudget(app)
    }

    /// A payment that settled a bill shows which one and can undo it from the Payments tab (#167).
    @MainActor
    func testPaymentThatSettledABillShowsItAndUnmarksIt() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest PaysBill \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
        let name = "UITest pays bill"
        let nameField = app.textFields["transactionNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["transactionAmountField"]
        amountField.tap()
        amountField.typeText("40")
        app.buttons["transactionPaymentMethodPicker"].tap()
        app.buttons["transactionPaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveTransactionButton"].tap()
        let row = app.staticTexts[name]
        XCTAssertTrue(row.waitForExistence(timeout: 10))

        // Make it fixed (links the pair), then re-file the row as a card payment.
        row.press(forDuration: 1.2)
        app.buttons["createFixedFromTransaction_\(name)"].tap()
        app.buttons["createFixedFromTransactionButton"].tap()
        XCTAssertTrue(app.buttons["expandMatchedFixed_\(name)"].waitForExistence(timeout: 10))
        row.press(forDuration: 1.2)
        app.buttons["editTransaction_\(name)"].tap()
        app.buttons["transactionFlow_payment"].tap()
        app.buttons["saveTransactionButton"].tap()

        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 2).tap()
        let paymentRow = app.staticTexts[name]
        XCTAssertTrue(paymentRow.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["paysBill_\(name)"].waitForExistence(timeout: 5), "the payment says which bill it pays")

        paymentRow.press(forDuration: 1.2)
        let unmark = app.buttons["unmarkPaid_\(name)"]
        XCTAssertTrue(unmark.waitForExistence(timeout: 5), "the hold menu can undo the pairing")
        unmark.tap()
        XCTAssertTrue(app.descendants(matching: .any)["paysBill_\(name)"].waitForNonExistence(timeout: 10), "the tag goes once unpaired")

        deleteCurrentBudget(app)
    }
}
