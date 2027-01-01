//
//  HelloPillPushUITests.swift
//  Block Party — a push up on the hello pill sends it away (BP app backlog 168). The pill read the finger in its own
//  points while it moved with it, so it jumped back down on every other step and stayed up when let go.
//

import XCTest

final class HelloPillPushUITests: XCTestCase {

    /// A slow push up, held still at its end so a fling can't carry it: the pill goes, well inside the 10 s it stays.
    func testASlowPushUpSendsThePillAway() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding", "-town-samples", "-hello-final", "win",
                               "-hello-drop-hold"]
        app.launch()
        let pill = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Johnnies beat Gusties'")).firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 30), "the pill didn't drop")

        let finger = pill.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        finger.press(forDuration: 0.05, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -60)),
                     withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(pill.waitForNonExistence(timeout: 3), "pushed up, the pill came back down")
    }
}
