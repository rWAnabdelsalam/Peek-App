import XCTest

/// Imports the bundled sample (read by a fake extractor, never the real model), reviews it, saves and stars.
final class ImportReviewUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testSampleImportReviewSaveAndStar() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-hasOnboarded", "YES"]
        app.launch()

        XCTAssertTrue(app.buttons["home.import"].waitForExistence(timeout: 5))
        app.buttons["home.import"].tap()
        // The sheet can take several seconds to appear the first time on the simulator (Photos picker set-up).
        XCTAssertTrue(app.buttons["import.sample"].waitForExistence(timeout: 20), app.debugDescription)
        app.buttons["import.sample"].tap()

        // Event details, then the session list.
        XCTAssertTrue(app.buttons["review.continue"].waitForExistence(timeout: 10), app.debugDescription)
        app.buttons["review.continue"].tap()

        // The sample lists two rooms for one session: saving is blocked until the user picks.
        let save = app.buttons["review.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        app.staticTexts["Accessible color systems"].tap()
        let choice = app.buttons["Studio 1"].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 10))
        choice.tap()
        app.buttons["editor.done"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertTrue(save.isEnabled)
        save.tap()

        // Home shows the schedule. Day 2 sessions are still to come whatever time the test runs.
        let star = app.buttons["star.Writing UI copy people actually read"]
        XCTAssertTrue(star.waitForExistence(timeout: 10))
        // Wait for the import sheet to finish closing before tapping underneath it.
        let sheetGone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: save)
        wait(for: [sheetGone], timeout: 5)
        star.tap()
        let starred = expectation(for: NSPredicate(format: "label BEGINSWITH 'Remove star'"), evaluatedWith: star)
        wait(for: [starred], timeout: 5)
        app.tabBars.buttons["My Plan"].tap()
        let planned = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Writing UI copy people actually read")).firstMatch
        XCTAssertTrue(planned.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.staticTexts["No starred sessions yet"].exists)
    }
}
