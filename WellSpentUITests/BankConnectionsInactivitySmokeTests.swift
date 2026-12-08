import XCTest

/// The person looking at Bank Connections is using the app, so none of their own links can show as paused for
/// inactivity; the screen still loads with its Connect button. A link paused or disconnected for someone else's
/// inactivity needs 30+ days of real absence, so that state is covered by unit tests, not here.
/// Needs a live backend, a US account and `UITEST_EMAIL`/`UITEST_PASSWORD`.
final class BankConnectionsInactivitySmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testOwnLinksAreNeverPausedForTheViewer() throws {
        let app = XCUIApplication()
        try signInToEmptyAccount(app)
        createBudget(app, name: "UITest Banks \(Int(Date().timeIntervalSince1970))")

        XCTAssertTrue(openBudgetMenu(app))
        let banks = app.buttons["bankConnectionsNavLink"]
        guard banks.waitForExistence(timeout: 5) else {
            deleteCurrentBudget(app)
            throw XCTSkip("Bank Connections is US-only; this account is not in the US.")
        }
        banks.tap()
        XCTAssertTrue(app.buttons["connectBankButton"].waitForExistence(timeout: 15), "Bank Connections should load")
        let paused = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'pausedConnection_'"))
        XCTAssertEqual(paused.count, 0, "the viewer is active, so none of their links is paused")

        app.terminate()
        app.launchArguments = []
        app.launch()
        deleteCurrentBudget(app)
    }
}
