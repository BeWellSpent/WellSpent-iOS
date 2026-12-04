import XCTest

/// End to end: a charge on a credit card shows up as the "Owed on cards" line in Reports. (Home deliberately shows
/// nothing about cards: it is for how much was spent this month.) Needs a live backend and a seeded account (`UITEST_EMAIL`/`UITEST_PASSWORD`).
final class CardsChargedVsPaidSmokeTests: XCTestCase {
    /// `Wellspent_V1_PaymentType.credit`.
    private let creditTypeID = 2

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCardChargeShowsInReports() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Cards \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card", paymentTypeID: creditTypeID)

        // A transfer needs no category and counts as spending, so it is charged on the card.
        app.tabBars.buttons["Home"].tap()
        let subTabs = app.segmentedControls["overviewSubTabPicker"]
        XCTAssertTrue(subTabs.waitForExistence(timeout: 10))
        subTabs.buttons.element(boundBy: 1).tap()
        app.buttons["addTransactionButton"].tap()
        app.buttons["addVariableTransactionMenuItem"].tap()

        app.buttons["transactionFlow_transfer"].tap()
        let nameField = app.textFields["transactionNameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("UITest card charge")
        let amountField = app.textFields["transactionAmountField"]
        amountField.tap()
        amountField.typeText("20")
        let picker = app.buttons["transactionPaymentMethodPicker"]
        picker.tap()
        app.buttons["transactionPaymentMethodPicker_option_UITest Card"].tap()
        app.buttons["saveTransactionButton"].tap()

        // Reports: the flow card for the period shows the same figures.
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.descendants(matching: .any)["flowsCardsOwed"].waitForExistence(timeout: 20), "Reports should show the owed-on-cards line")
        XCTAssertTrue(app.descendants(matching: .any)["flowsLeftAfterBills"].exists, "Reports should show the period's left after bills")
        // A manual card with a 0 opening balance and no payment recorded says so instead of showing a figure.
        XCTAssertTrue(app.descendants(matching: .any)["flowsCard_UITest Card"].exists, "Reports should list the card with its balance state")

        deleteCurrentBudget(app)
    }
}
