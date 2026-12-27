import XCTest

final class NavigationSmokeTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    func testTabsSearchAndLocalSettings() throws {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 15))
        let search = app.buttons["Seri ara"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(search.frame.minY, 18)
        XCTAssertLessThanOrEqual(tabs.frame.maxY, app.frame.maxY + 1)
        tabs.buttons["Keşfet"].tap()
        let field = app.textFields["Seri veya tür ara"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Solo")
        tabs.buttons["Kütüphane"].tap()
        XCTAssertTrue(app.navigationBars["Kütüphane"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.textFields["Kütüphanede ara"].exists)
        tabs.buttons["Hesap"].tap()
        XCTAssertTrue(app.navigationBars["Hesap"].waitForExistence(timeout: 10))
        let settings = app.buttons["Okuma tercihleri"]
        for _ in 0..<6 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable)
        settings.tap()
        XCTAssertTrue(app.navigationBars["Okuyucu ayarları"].waitForExistence(timeout: 10))
        app.buttons["Bitti"].tap()
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "Account and safe area"
        capture.lifetime = .keepAlways
        add(capture)
    }
}
