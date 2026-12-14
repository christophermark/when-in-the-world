import XCTest

final class PlannerTests: XCTestCase {
    @MainActor func testAddCity() {
        let app = XCUIApplication()
        app.launch()
        let zone = app.buttons["bottomZone"]
        XCTAssertTrue(zone.waitForExistence(timeout: 8))
        zone.tap()
        app.buttons["Add city"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Chengdu")
        let city = app.buttons["Chengdu, Sichuan, China"]
        XCTAssertTrue(city.waitForExistence(timeout: 6))
        city.tap()
        XCTAssertTrue(zone.waitForExistence(timeout: 5))
        XCTAssertTrue(zone.label.contains("Chengdu"))
        app.terminate()
        app.launch()
        XCTAssertTrue(zone.waitForExistence(timeout: 8))
        XCTAssertTrue(zone.label.contains("Chengdu"))
        app.buttons["bottomTime"].tap()
        XCTAssertTrue(app.navigationBars["Chengdu"].waitForExistence(timeout: 4))
        app.buttons["Cancel"].tap()
        app.buttons["Settings"].tap()
        app.buttons["Remove Chengdu, Sichuan, China"].tap()
        app.buttons["Done"].tap()
        XCTAssertFalse(zone.label.contains("Chengdu"))
    }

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
        app.buttons["Copy both times"].tap()
        XCTAssertTrue(app.buttons["Times copied"].waitForExistence(timeout: 2))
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
