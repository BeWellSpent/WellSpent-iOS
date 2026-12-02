import XCTest

/// End-to-end check that Payment is a regular "What was it?" choice, on equal footing with My accounts:
/// offered in both directions, savable on a new transaction, listed under Payments, and changeable back.
/// Needs a live backend and a seeded account (`UITEST_EMAIL`/`UITEST_PASSWORD`), like `BudgetSmokeTests`.
final class PaymentFlowChoiceSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPaymentIsChoosableBothWaysSavesToPaymentsAndChangesBack() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Payment \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        showOverviewSubTab(app, index: 1)
        openAddTransactionForm(app)

        // Both directions offer Payment and My accounts, side by side.
        let payment = app.buttons["transactionFlow_payment"]
        let ownTransfer = app.buttons["transactionFlow_own_transfer"]
        XCTAssertTrue(payment.waitForExistence(timeout: 5), "Payment should be offered for money out")
        XCTAssertTrue(ownTransfer.exists, "My accounts should be offered for money out")

        let direction = app.segmentedControls["transactionFlowPicker"]
        direction.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(payment.waitForExistence(timeout: 5), "Payment should be offered for money in")
        XCTAssertTrue(ownTransfer.exists, "My accounts should be offered for money in")
        direction.buttons.element(boundBy: 0).tap()

        // Save a new transaction as a payment.
        let name = "UITest card payment"
        payment.tap()
        XCTAssertTrue(payment.isSelected, "tapping Payment should select it")
        let nameField = app.textFields["transactionNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["transactionAmountField"]
        amountField.tap()
        amountField.typeText("25")
        selectPaymentMethod(app, named: "UITest Card")
        app.buttons["saveTransactionButton"].tap()

        // It lands under Payments, not in the Transactions list.
        showOverviewSubTab(app, index: 2)
        let paymentRow = app.staticTexts[name]
        XCTAssertTrue(paymentRow.waitForExistence(timeout: 10), "the new payment should be listed under Payments")

        // A payment is no longer locked to its own chip: change it back to Spend.
        paymentRow.swipeRight()
        app.buttons["editTransaction_\(name)"].tap()
        let spend = app.buttons["transactionFlow_spend"]
        XCTAssertTrue(spend.waitForExistence(timeout: 5), "a payment row should offer the other choices")
        XCTAssertTrue(payment.isSelected, "the row should open as a payment")
        spend.tap()
        XCTAssertTrue(spend.isSelected)
        app.buttons["saveTransactionButton"].tap()

        // Gone from Payments, present in Transactions.
        XCTAssertTrue(paymentRow.waitForNonExistence(timeout: 10), "it should leave the Payments tab")
        showOverviewSubTab(app, index: 1)
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 10), "it should now be a regular transaction")

        deleteCurrentBudget(app)
    }

    private func openAddTransactionForm(_ app: XCUIApplication) {
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
    }

    private func selectPaymentMethod(_ app: XCUIApplication, named name: String) {
        let picker = app.buttons["transactionPaymentMethodPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let option = app.buttons["transactionPaymentMethodPicker_option_\(name)"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
    }

    /// By index, not label: the segments are translated. 0 Overview, 1 Transactions, 2 Payments, 3 Transfers.
    private func showOverviewSubTab(_ app: XCUIApplication, index: Int) {
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: index).tap()
    }
}
