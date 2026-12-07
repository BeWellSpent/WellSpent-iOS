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

        // Reports opens on the Period tab: left after bills, the card, and money in and out.
        app.tabBars.buttons.element(boundBy: 3).tap() // Home, Plan, Review, Reports, More
        XCTAssertTrue(app.descendants(matching: .any)["periodLeftAfterBills"].waitForExistence(timeout: 20), "Reports should open on the Period tab with left after bills")
        // A manual card with a 0 opening balance and no payment recorded says so instead of showing a figure.
        XCTAssertTrue(app.descendants(matching: .any)["flowsCard_UITest Card"].waitForExistence(timeout: 10), "the Period tab should list the card with its balance state")
        // With no card figure there is no card debt to have paid, so the two debt-paid lines stay hidden.
        XCTAssertFalse(app.descendants(matching: .any)["periodPaidToEarlierDebt"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["periodCashAfterCardPayments"].exists)
        // The rest of the flows, including what the card charge did to what is owed, sit behind Details.
        app.buttons["flowsDetailsToggle"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["flowsCardsOwed"].waitForExistence(timeout: 10), "Details should show the owed-on-cards line")

        deleteCurrentBudget(app)
    }
}

/// The Period tab's period row: the list opens, and the previous period (when there is one) can be chosen.
final class ReportsPeriodPickerSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPeriodPickerOpensFromTheTopRow() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Periods \(Int(Date().timeIntervalSince1970))", paymentMethodName: "UITest Card")

        app.tabBars.buttons.element(boundBy: 3).tap() // Home, Plan, Review, Reports, More
        let picker = app.buttons["periodPickerButton"]
        XCTAssertTrue(picker.waitForExistence(timeout: 20), "the Period tab should show the period row")
        XCTAssertFalse(app.buttons["periodNext"].isEnabled, "the newest period has nothing after it")

        picker.tap()
        XCTAssertTrue(app.descendants(matching: .any)["periodPickerSheet"].waitForExistence(timeout: 10), "tapping the dates should open the list")
        app.buttons["sheetCancelButton"].tap()

        deleteCurrentBudget(app)
    }
}
