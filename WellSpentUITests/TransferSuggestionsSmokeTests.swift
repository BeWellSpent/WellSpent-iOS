import XCTest

/// End to end: two transfers of the same amount, one out and one in, show up on Review's Transfers side as one
/// suggestion; answering "My accounts" clears it. Needs a live backend and a seeded account.
final class TransferSuggestionsSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAMatchingPairIsSuggestedAndCanBeAnswered() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Transfers \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()

        addTransfer(app, name: "UITest moved out", amount: "75", moneyIn: false)
        addTransfer(app, name: "UITest moved in", amount: "75", moneyIn: true)

        // Home, Plan, Review, Reports, More
        app.tabBars.buttons.element(boundBy: 2).tap()
        let side = app.segmentedControls["reviewSidePicker"]
        XCTAssertTrue(side.waitForExistence(timeout: 20), "Review should offer Bills and Transfers")
        side.buttons.element(boundBy: 1).tap()

        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'transferSuggestionCard_'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 20), "the matching pair should be suggested")

        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'transferAnswer_my_accounts_'")).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["transferSuggestionsEmpty"].waitForExistence(timeout: 15), "an answered suggestion should leave the list")

        deleteCurrentBudget(app)
    }

    private func addTransfer(_ app: XCUIApplication, name: String, amount: String, moneyIn: Bool) {
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()
        if moneyIn { app.segmentedControls["transactionFlowPicker"].buttons.element(boundBy: 1).tap() }
        let transfer = app.buttons["transactionFlow_transfer"]
        XCTAssertTrue(transfer.waitForExistence(timeout: 5), "Transfer should be offered")
        transfer.tap()
        let nameField = app.textFields["transactionNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["transactionAmountField"]
        amountField.tap()
        amountField.typeText(amount)
        let picker = app.buttons["transactionPaymentMethodPicker"]
        picker.tap()
        app.buttons["transactionPaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveTransactionButton"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 10), "the transfer should be listed")
    }
}
