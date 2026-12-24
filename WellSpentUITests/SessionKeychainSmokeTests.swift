import XCTest

/// Requires a seeded test account — set `UITEST_EMAIL`/`UITEST_PASSWORD` (see `LogoutSmokeTests`).
/// The session tokens now sit in the device-only Keychain class (#161); a relaunch must still restore them.
final class SessionKeychainSmokeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSessionSurvivesRelaunchWithDeviceOnlyKeychain() throws {
        let app = XCUIApplication()
        try signInSeededUser(app)

        app.terminate()
        app.launchArguments = []
        app.launch()

        XCTAssertTrue(waitForAuthenticatedLanding(app), "expected the stored session to restore after a relaunch")
        XCTAssertFalse(app.descendants(matching: .any)["loginView"].exists)
    }
}
