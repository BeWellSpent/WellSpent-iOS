import XCTest

/// A new budget has only its first period, so nothing is brought in from earlier and a person's Home card shows no
/// "brought in" line (it appears once an earlier period exists). Needs a live backend and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class HomeBroughtInSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testFirstPeriodShowsNoBroughtInLine() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest BroughtIn \(Int(Date().timeIntervalSince1970))")

        app.tabBars.buttons["Home"].tap()
        let personCards = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'homePersonCard_'"))
        XCTAssertTrue(personCards.firstMatch.waitForExistence(timeout: 15), "Home should show the person's card")

        let broughtIn = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'homePersonBroughtIn_'"))
        XCTAssertEqual(broughtIn.count, 0, "The first period has nothing earlier, so no brought-in line")

        deleteCurrentBudget(app)
    }
}
