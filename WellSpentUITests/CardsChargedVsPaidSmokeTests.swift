import XCTest

/// End to end: a charge on a credit card shows up as "charged on cards" on the person's Home card and as the
/// "Owed on cards" line in Reports. Needs a live backend and a seeded account (`UITEST_EMAIL`/`UITEST_PASSWORD`).
final class CardsChargedVsPaidSmokeTests: XCTestCase {
    /// `Wellspent_V1_PaymentType.credit`.
    private let creditTypeID = 2

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCardChargeShowsOnHomeAndInReports() throws {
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

        // Home: the person card carries the cards lines.
        subTabs.buttons.element(boundBy: 0).tap()
        let cardsLine = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'homePersonCards_'")).firstMatch
        XCTAssertTrue(cardsLine.waitForExistence(timeout: 15), "the person card should show what was charged on cards")
        XCTAssertTrue(cardsLine.label.contains("charged on cards"), "unexpected cards line: \(cardsLine.label)")
        let owedLine = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'homePersonCardsOwed_'")).firstMatch
        XCTAssertTrue(owedLine.exists, "the owed-on-cards line should follow it")

        // Reports: the flow card for the period shows the same figures.
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.descendants(matching: .any)["flowsCardsOwed"].waitForExistence(timeout: 20), "Reports should show the owed-on-cards line")

        deleteCurrentBudget(app)
    }
}
