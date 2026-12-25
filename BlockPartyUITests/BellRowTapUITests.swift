//
//  BellRowTapUITests.swift
//  Block Party — a row on the bell's page opens its page once (BP app codebase-health-5 02). What a row's tap opens
//  moved from the page to the Opener, so each row is a button that pushes through it; a fast second tap must not put
//  a second copy of the page on the stack.
//

import XCTest

final class BellRowTapUITests: XCTestCase {

    /// A fast double tap on "Kate Moore accepted your friend request": her page, and one Back lands on Notifications.
    func testADoubleTapOnABellRowOpensItsPageOnce() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-notice-samples", "-open-notifications", "-ui-tests"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'accepted your friend request'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "no accepted row on the bell's page")
        row.doubleTap()

        XCTAssertTrue(app.buttons["Message Kate"].waitForExistence(timeout: 10), "the row didn't open her page")
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5), "one Back didn't land on Notifications: her page opened twice")
    }
}
