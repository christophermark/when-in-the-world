import XCTest

@MainActor
final class PlannerTests: XCTestCase {
    private func launch(_ zone: String = "America/Los_Angeles",
                        at stamp: String? = "2026-12-31T18:00:00Z") -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment = ["TZ": zone, "PLANNER_UI_TEST": "1", "RESET_PLANNER": "1"]
        if let stamp {
            app.launchEnvironment["TEST_MEETING"] = String(ISO8601DateFormatter().date(from: stamp)!.timeIntervalSince1970)
        }
        app.launch()
        app.launchEnvironment["RESET_PLANNER"] = "0"
        XCTAssertTrue(app.buttons["bottomZone"].waitForExistence(timeout: 12))
        return app
    }

    private func search(_ app: XCUIApplication, _ text: String, clock: String = "bottomZone") {
        app.buttons[clock].tap()
        app.buttons["Add city or country"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText(text)
    }

    func testCountryAndCityShareRulesAndKeepNames() {
        let app = launch()
        search(app, "Zurich", clock: "topZone")
        let zurich = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Zürich,")).firstMatch
        XCTAssertTrue(zurich.waitForExistence(timeout: 6))
        zurich.tap()
        XCTAssertTrue(app.staticTexts["Same local time"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["topZone"].label.contains("Zürich"))
        XCTAssertTrue(app.buttons["bottomZone"].label.contains("Switzerland"))
        search(app, "India")
        app.buttons["India"].tap()
        XCTAssertTrue(app.staticTexts["India is 4h 30m ahead"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["bottomZone"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["bottomZone"].label.contains("India"))
        XCTAssertTrue(app.buttons["topZone"].label.contains("Zürich"))
    }

    func testMultipleZonesRequireRegionalChoice() {
        let app = launch()
        search(app, "Australia")
        app.buttons["Australia"].tap()
        let regional = app.buttons["Brisbane, Australia"]
        XCTAssertTrue(regional.waitForExistence(timeout: 5))
        regional.tap()
        XCTAssertTrue(app.buttons["bottomZone"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["bottomZone"].label.contains("Brisbane"))
    }

    func testTravelAndDayBadges() {
        for (zone, title) in [("Asia/Tokyo", "Japan"), ("Europe/Zurich", "Switzerland")] {
            let app = launch(zone, at: "2026-12-31T23:30:00Z")
            XCTAssertTrue(app.buttons["topZone"].label.contains(title))
            XCTAssertTrue(app.buttons["bottomZone"].label.contains("U.S. Pacific"))
            XCTAssertTrue(app.buttons["bottomTime"].label.contains("1 day earlier"), app.buttons["bottomTime"].label)
            app.buttons["Swap time zones"].tap()
            XCTAssertTrue(app.buttons["topZone"].label.contains("U.S. Pacific"))
            XCTAssertTrue(app.buttons["bottomZone"].label.contains(title))
            XCTAssertTrue(app.buttons["bottomTime"].label.contains("1 day later"))
            app.terminate()
        }
    }

    func testCalendarAndEditingUpperClock() {
        let app = launch()
        let top = app.buttons["topTime"]
        let bottom = app.buttons["bottomTime"]
        XCTAssertTrue(app.buttons["Thu, Dec 31, 2026"].exists)
        XCTAssertFalse(bottom.label.contains("1 day"))
        let original = top.label
        app.buttons["Next day"].tap()
        XCTAssertTrue(app.buttons["Fri, Jan 1, 2027"].exists)
        app.buttons["Previous day"].tap()
        XCTAssertEqual(top.label, original)
        app.buttons["Thu, Dec 31, 2026"].tap()
        app.buttons["Cancel"].tap()
        XCTAssertEqual(top.label, original)
        top.tap()
        app.pickerWheels.element(boundBy: 0).adjust(toPickerWheelValue: "8")
        app.buttons["Done"].tap()
        XCTAssertTrue(top.label.contains("8:00"), top.label)
        XCTAssertTrue(bottom.label.contains("5:00"), bottom.label)
        XCTAssertTrue(app.staticTexts["Switzerland is 9h ahead"].exists)
    }

    func testSpringGapAndRepeatedHour() {
        let app = launch(at: "2026-03-07T10:30:00Z")
        app.buttons["Next day"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 4))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Sat, Mar 7, 2026"].exists)
        app.terminate()
        let fall = launch(at: "2026-11-01T08:30:00Z")
        let original = fall.buttons["bottomTime"].label
        fall.buttons["topTime"].tap()
        fall.buttons["Second · UTC−8"].tap()
        fall.buttons["Done"].tap()
        XCTAssertNotEqual(fall.buttons["bottomTime"].label, original)
        XCTAssertTrue(fall.buttons["topTime"].label.contains("UTC−8"))
    }

    func testTodayShortlistAndAlwaysAvailableLocalClock() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "America/Los_Angeles")
        formatter.dateFormat = "EEE, MMM d, yyyy"
        let before = formatter.string(from: Date())
        let app = launch(at: nil)
        let today = formatter.string(from: Date())
        XCTAssertTrue(app.buttons[today].exists || app.buttons[before].exists)
        XCTAssertTrue(app.buttons["topZone"].label.contains("Local, U.S. Pacific"))
        app.buttons["Settings"].tap()
        app.buttons["Remove U.S. Pacific · Los Angeles"].tap()
        app.buttons["Add city or country"].tap()
        let field = app.searchFields.firstMatch
        field.tap()
        field.typeText("India")
        app.buttons["India"].tap()
        XCTAssertTrue(app.buttons["Remove India"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["bottomZone"].label.contains("Switzerland"))
        app.buttons["bottomZone"].tap()
        XCTAssertTrue(app.buttons["Local · U.S. Pacific"].exists)
        app.buttons["India"].tap()
        XCTAssertTrue(app.buttons["bottomZone"].label.contains("India"))
        app.buttons["Settings"].tap()
        app.buttons["Remove India"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["bottomZone"].label.contains("Switzerland"))
    }

    func testAddCity() {
        let app = launch()
        let zone = app.buttons["bottomZone"]
        XCTAssertTrue(zone.waitForExistence(timeout: 8))
        search(app, "Chengdu")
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

    func testCopyBothTimesOmitsCalendarYear() {
        let app = launch("Asia/Tokyo", at: "2026-12-31T15:00:00Z")
        app.buttons["Copy both times"].tap()
        let confirmation = app.buttons["Times copied"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 2))
        XCTAssertEqual(confirmation.value as? String, """
        12:00 AM · Fri, Jan 1
        Japan

        7:00 AM · Thu, Dec 31
        U.S. Pacific
        """)
    }

    func testPlanCall() {
        let app = launch()
        let clock = app.buttons["bottomTime"]
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        let original = app.buttons["topTime"].label
        XCTAssertTrue(original.contains("10:00") && original.contains("AM"), original)
        clock.tap()
        let wheel = app.pickerWheels.element(boundBy: 0)
        XCTAssertTrue(wheel.waitForExistence(timeout: 4))
        wheel.adjust(toPickerWheelValue: "5")
        app.buttons["Done"].tap()
        XCTAssertTrue(clock.waitForExistence(timeout: 4))
        XCTAssertNotEqual(original, app.buttons["topTime"].label)
        XCTAssertTrue(app.buttons["topTime"].label.contains("8:00"))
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
        XCTAssertTrue(clock.label.contains("17:00"), clock.label)
        XCTAssertTrue(app.buttons["topTime"].label.contains("08:00"))
        app.buttons["Now"].tap()
        XCTAssertNotEqual(clock.label, savedBottom)
        app.buttons["Settings"].tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        XCTAssertNotEqual(toggle.value as? String, previous)
        app.buttons["Done"].tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "America/Los_Angeles")
        formatter.dateFormat = "EEE, MMM d, yyyy"
        XCTAssertTrue(app.buttons[formatter.string(from: Date())].exists)
    }
}
