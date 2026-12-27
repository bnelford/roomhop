import UIKit
import XCTest

/// The parts that only exist in the app: serving the page from the bundle, the
/// sign link flow, and saving to a file. The page itself is tested in test/.
/// Uses the built-in demo, so no network is needed.
final class RoomHopUITests: XCTestCase {
    func testWelcomeThenPastedSignLinkSetsRoomAndSurvivesRelaunch() {
        UIPasteboard.general.string = "https://example.org/roomhop/#here-wb"   // Workshop B in src/demo.js
        let app = XCUIApplication()
        app.launchEnvironment["ROOMHOP_TEST_FOLDER"] = UUID().uuidString
        app.launch()
        let page = app.webViews.firstMatch
        let look = page.buttons["Look around a sample event"]
        XCTAssertTrue(look.waitForExistence(timeout: 20), "the page should load from the bundle and welcome a new user")
        look.tap()

        page.buttons["Scan sign"].tap()
        // The simulator asks for the camera the first time.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        let paste = app.buttons["Paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 10))
        paste.tap()

        XCTAssertTrue(page.staticTexts["📍 You're here"].waitForExistence(timeout: 10))
        XCTAssertTrue(page.staticTexts["Workshop B"].firstMatch.exists)

        app.terminate()
        app.launch()
        let room = page.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'Workshop B'")).firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 20), "“I'm at” should be restored from the saved file")
        XCTAssertFalse(look.exists, "the welcome is for the first launch only")
    }
}
