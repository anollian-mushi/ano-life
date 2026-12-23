import XCTest

final class AnoLifeUITests: XCTestCase {
    private let storeName = "uitest-\(UUID().uuidString)"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestStore", storeName]
        app.launch()
        return app
    }

    private func attachScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testEveryTabOpens() {
        let app = launch()
        for (tab, title) in [("My Day", "My Day"), ("My Money", "My Money"), ("My Mind", "My Mind"),
                             ("Cinema", "AnoCinema"), ("Home", "AnoLife")] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "\(tab) did not open")
        }
    }

    func testTaskSurvivesRestart() {
        var app = launch()
        app.tabBars.buttons["My Day"].tap()
        app.buttons["Add task"].tap()
        let field = app.textFields["taskTitle"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Water the plants")
        app.buttons["Save"].tap()
        // The row is a button, so its title is the button's label, not a separate text element.
        XCTAssertTrue(app.buttons["Water the plants"].waitForExistence(timeout: 5))
        attachScreenshot(app, "my-day")

        app.terminate()
        app = launch()
        XCTAssertTrue(app.staticTexts["Water the plants"].waitForExistence(timeout: 5), "Missing on Home")
        attachScreenshot(app, "home")
        app.tabBars.buttons["My Day"].tap()
        XCTAssertTrue(app.buttons["Water the plants"].waitForExistence(timeout: 5), "Missing on My Day")
    }

    func testReminderAsksForPermissionAfterExplaining() {
        let app = launch()
        app.tabBars.buttons["My Day"].tap()
        app.buttons["Add task"].tap()
        let field = app.textFields["taskTitle"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Call home\n")
        // Tap the switch itself; the middle of the row does not toggle it.
        let toggle = app.switches["Remind me"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Time"].waitForExistence(timeout: 5))
        attachScreenshot(app, "reminder")
        app.buttons["Save"].tap()

        let explanation = app.alerts["Allow reminders?"]
        XCTAssertTrue(explanation.waitForExistence(timeout: 5))
        explanation.buttons["Continue"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = system.alerts.buttons["Allow"]
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Call home' AND label CONTAINS 'Reminder'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
    }

    func testTickingAndUntickingATask() {
        let app = launch()
        app.tabBars.buttons["My Day"].tap()
        app.buttons["Add task"].tap()
        let field = app.textFields["taskTitle"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Read")
        app.buttons["Save"].tap()
        let done = app.buttons["Mark Read as done"], notDone = app.buttons["Mark Read as not done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        // Near the corners as well as in the middle, like a real finger.
        for (x, y) in [(0.5, 0.5), (0.9, 0.85), (0.1, 0.15)] {
            done.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
            XCTAssertTrue(notDone.waitForExistence(timeout: 5), "Could not tick at \(x), \(y)")
            notDone.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
            XCTAssertTrue(done.waitForExistence(timeout: 5), "Could not untick at \(x), \(y)")
        }
        done.tap()
        XCTAssertTrue(notDone.waitForExistence(timeout: 5))
        attachScreenshot(app, "completed-task")
        app.buttons["Read"].tap()
        app.buttons["Mark as not done"].tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
    }

    func testBackupScreenOpens() {
        let app = launch()
        app.buttons["Settings"].tap()
        app.buttons["Backup and restore"].tap()
        XCTAssertTrue(app.buttons["Back up now"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Restore from a backup"].exists)
        attachScreenshot(app, "backup")
    }

    func testSwitchingThemes() {
        let app = launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        for theme in ["Dark", "Light", "System"] {
            app.segmentedControls.buttons[theme].tap()
            XCTAssertTrue(app.segmentedControls.buttons[theme].isSelected)
            attachScreenshot(app, "theme-\(theme)")
        }
    }
}
