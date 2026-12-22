import XCTest

/// A savings source plans an amount for a person and creates no transaction:
/// the add form has no account or payment days, and nothing shows up under Transactions.
/// Needs a live backend and a seeded account (`UITEST_EMAIL`/`UITEST_PASSWORD`), like `BudgetSmokeTests`.
final class SavingsNoTransactionSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAddingSavingsNeedsOnlyNameAmountAndPersonAndCreatesNoTransaction() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Savings \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        XCTAssertTrue(openManagePanels(app))
        let savingsLink = app.buttons["savingsNavLink"].exists ? app.buttons["savingsNavLink"] : app.descendants(matching: .any)["savingsNavLink"]
        XCTAssertTrue(savingsLink.waitForExistence(timeout: 10), "expected the Savings link in More")
        savingsLink.tap()

        let addButton = app.buttons["addSavingsButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        addButton.tap()

        // Only a person picker remains next to name and amount.
        XCTAssertTrue(app.descendants(matching: .any)["addSavingsPersonPicker"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["addSavingsPaymentMethodPicker"].exists, "the account picker is gone")

        let name = "UITest Rainy Day"
        let nameField = app.textFields["addSavingsNameField"]
        nameField.tap()
        nameField.typeText(name)
        let amountField = app.textFields["addSavingsAmountField"]
        amountField.tap()
        amountField.typeText("120")

        let save = app.buttons["saveSavingsButton"]
        XCTAssertTrue(save.isEnabled, "name, amount and the preselected person are enough")
        save.tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 10), "the source should be listed")

        // Nothing was spawned as a transaction.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.segmentedControls["overviewSubTabPicker"].waitForExistence(timeout: 10))
        app.segmentedControls["overviewSubTabPicker"].buttons.element(boundBy: 1).tap()
        XCTAssertFalse(app.staticTexts[name].waitForExistence(timeout: 3), "saving must not create a transaction")

        deleteCurrentBudget(app)
    }
}
