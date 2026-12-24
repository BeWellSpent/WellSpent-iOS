import XCTest

/// Bank Connections for a budget with no link of its own: Connect a Bank goes straight to Plaid Link (no choice sheet),
/// and the revoke-at-your-bank note is shown. The choice sheet and duplicate tag need a real linked bank, so they are
/// covered by unit tests. Needs a live backend, a US account and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class BankConnectChoiceSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEmptyBudgetShowsRevokeNoteAndNoChoiceSheet() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Choice \(Int(Date().timeIntervalSince1970))")

        XCTAssertTrue(openBudgetMenu(app))
        let banks = app.buttons["bankConnectionsNavLink"]
        guard banks.waitForExistence(timeout: 5) else {
            deleteCurrentBudget(app)
            throw XCTSkip("Bank Connections is US-only; this account is not in the US.")
        }
        banks.tap()
        XCTAssertTrue(app.buttons["connectBankButton"].waitForExistence(timeout: 15), "Bank Connections should load")
        XCTAssertTrue(app.staticTexts["revokeAtBankNote"].exists, "the revoke-at-your-bank note sits under Connect a Bank")
        XCTAssertFalse(app.otherElements["connectBankChoiceSheet"].exists)
        let duplicates = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'duplicateConnection_'"))
        XCTAssertEqual(duplicates.count, 0, "an empty budget has no duplicate connections")

        app.terminate()
        app.launchArguments = []
        app.launch()
        deleteCurrentBudget(app)
    }
}
