import XCTest

final class LaunchUITests: XCTestCase {
    func testLaunchShowsOnboarding() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-hasOnboarded", "NO"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 5))
    }
}
