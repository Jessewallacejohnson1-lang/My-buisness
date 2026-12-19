//
//  NeighbourPostCardUITests.swift
//  Block Party — a neighbour's post card (BP app post-card 04): a double tap on its photo hearts the post and opens
//  nothing, and a single tap opens the photos. AXe can't double tap, so XCUITest's own `doubleTap()` proves it.
//

import XCTest

final class NeighbourPostCardUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // Marlene's sample post, four photos, 12 hearts, scrolled into view.
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-town-posts", "-ui-tests",
                               "-feed-scrolled", "-feed-scrolled-y", "950"]
        app.launch()
    }

    func testADoubleTapHeartsAndATapOpensThePhotos() {
        let photos = app.buttons["Photos"].firstMatch
        XCTAssertTrue(photos.waitForExistence(timeout: 15), "no post card photo on Town")
        let heart = app.buttons["Like, 12 likes"].firstMatch
        XCTAssertTrue(heart.waitForExistence(timeout: 5), "no heart with 12 likes")

        photos.doubleTap()
        XCTAssertTrue(app.buttons["Like, 13 likes"].waitForExistence(timeout: 3), "a double tap didn't heart the post")
        XCTAssertFalse(app.buttons["Close"].waitForExistence(timeout: 1), "a double tap opened the photos")

        photos.tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5), "a tap didn't open the photos")
    }
}
