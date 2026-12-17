import XCTest

/// Needs no backend or account: `-uiTestMinimumBuild` (Debug only) makes the
/// gate enforce a minimum build above any real one.
final class AppUpdateGateSmokeTests: XCTestCase {
    @MainActor
    func testOutdatedBuildSeesOnlyTheUpdateGate() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetSession", "-uiTestMinimumBuild", "999999"]
        app.launch()

        XCTAssertTrue(app.staticTexts["appUpdateTitle"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["appUpdateButton"].isHittable)
        XCTAssertFalse(app.textFields["emailField"].exists, "login must not render behind the gate")
    }
}
