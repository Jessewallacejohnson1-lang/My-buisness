//
//  NewsPostPillUITests.swift
//  Block Party — a business's News post card (BP app post-card 05): the place's logo and name on its photo open the
//  place's page, and a tap on the photo beside them still opens the photos.
//

import XCTest

final class NewsPostPillUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // WELL & Company's sample post first in the Town feed, scrolled into view; its saved read brings its place's id.
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-town-news-flyer", "-ui-tests",
                               "-feed-scrolled", "-feed-scrolled-y", "1150"]
        app.launch()
    }

    func testThePillOpensThePlacesPage() {
        let pill = app.buttons["WELL & Company"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 15), "no place pill on the News post card")
        pill.tap()
        XCTAssertTrue(app.buttons["Follow, WELL & Company St. Joseph"].waitForExistence(timeout: 5),
                      "a tap on the pill didn't open the place's page")
    }

    func testATapOnThePhotoStillOpensThePhotos() {
        let pill = app.buttons["WELL & Company"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 15), "no place pill on the News post card")
        // The photo's left side, clear of the pill on its top right.
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: 150, dy: pill.frame.midY + 250)).tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5), "a tap on the photo didn't open the photos")
    }
}
