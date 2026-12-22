//
//  MapPinchUITests.swift
//  Block Party — the full map grown from Search's small map zooms out under a pinch and stays open (BP app
//  happening-now 11). Apple's zoom transition closed it on a pinch in, before the map had the fingers. AXe can't
//  pinch, so XCUITest's own `pinch(withScale:velocity:)` proves it.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class MapPinchUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-open-tab", "search", "-ui-tests"]
        app.launch()
    }

    /// A pinch in on the full map zooms it out; the map is still open after it.
    func testAPinchInZoomsTheMapOutAndKeepsItOpen() {
        let small = app.buttons.matching(NSPredicate(format: "label MATCHES '^(Today|Tomorrow), .*'")).firstMatch
        XCTAssertTrue(small.waitForExistence(timeout: 20), "no small map on Search")
        small.tap()

        let close = app.buttons["Close the map"]
        XCTAssertTrue(close.waitForExistence(timeout: 10), "the full map didn't open")
        sleep(2)

        keep("before the pinch")
        app.windows.firstMatch.pinch(withScale: 0.4, velocity: -1)
        sleep(2)
        keep("after the pinch")
        XCTAssertTrue(close.exists && close.isHittable, "a pinch in closed the full map")
    }

    /// The screen, kept in the result even when the test passes: the proof for Jesse's look.
    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
