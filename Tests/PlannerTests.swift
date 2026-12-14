import XCTest

final class PlannerTests: XCTestCase {
    @MainActor func testPlanCall() {
        let app = XCUIApplication()
        app.launchArguments = ["-top", "America/New_York", "-bottom", "Europe/Zurich"]
        app.launch()
        let clock = app.buttons["bottomTime"]
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        let original = app.buttons["topTime"].label
        clock.tap()
        let wheel = app.pickerWheels.element(boundBy: 0)
        XCTAssertTrue(wheel.waitForExistence(timeout: 4))
        wheel.adjust(toPickerWheelValue: (wheel.value as? String) == "5" ? "7" : "5")
        app.buttons["Done"].tap()
        XCTAssertTrue(clock.waitForExistence(timeout: 4))
        XCTAssertNotEqual(original, app.buttons["topTime"].label)
        app.buttons["Next day"].tap()
        let savedTop = app.buttons["topTime"].label
        let savedBottom = clock.label
        app.terminate()
        app.launch()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["topTime"].label, savedTop)
        XCTAssertEqual(clock.label, savedBottom)
        app.buttons["Copy proposal"].tap()
        XCTAssertTrue(app.buttons["Proposal copied"].waitForExistence(timeout: 2))
        app.buttons["Now"].tap()
        XCTAssertNotEqual(clock.label, savedBottom)
        app.buttons["Settings"].tap()
        let toggle = app.switches["24-hour time"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        let previous = toggle.value as? String
        XCTAssertNotNil(previous)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        app.buttons["Done"].tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        XCTAssertNotEqual(clock.label, savedBottom)
        app.buttons["Settings"].tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        XCTAssertNotEqual(toggle.value as? String, previous)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        app.buttons["Done"].tap()
    }
}
