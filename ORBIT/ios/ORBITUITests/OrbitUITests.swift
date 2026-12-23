import XCTest

final class OrbitUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-orbit-ui-tests", "-orbit-reset"]
        app.launch()
    }

    func testLaunchNavigationSearchAndSaving() {
        XCTAssertTrue(app.buttons["nav.globe"].waitForExistence(timeout: 10))
        app.buttons["openSearch"].tap()
        let field = app.textFields["searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Buenos Aires")
        let result = app.buttons["searchResult.city-1159151559"]
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        result.tap()
        XCTAssertTrue(app.buttons["savePlace"].waitForExistence(timeout: 5))
        app.buttons["savePlace"].tap()
        app.buttons["nav.saved"].tap()
        XCTAssertTrue(app.buttons["savedItem.place:city-1159151559"].waitForExistence(timeout: 5))
        app.buttons["nav.discover"].tap()
        XCTAssertTrue(app.buttons["openSearch"].waitForExistence(timeout: 5))
        app.buttons["nav.timeline"].tap()
        XCTAssertTrue(app.staticTexts["timelineAreaLabel"].waitForExistence(timeout: 5))
    }

    func testMissingMapboxConfigurationShowsExplanation() {
        app.buttons["layerMenu"].tap()
        app.buttons["layer.map"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["nav.globe"].exists)
    }

    func testLocationDenial() {
        app.resetAuthorizationStatus(for: .location)
        app.buttons["locationButton"].tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        let deny = alert.buttons.matching(NSPredicate(format: "label == %@ OR label == %@ OR label == %@",
                                                      "Don’t Allow", "Don't Allow", "No permitir")).firstMatch
        XCTAssertTrue(deny.exists)
        deny.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
    }
}

