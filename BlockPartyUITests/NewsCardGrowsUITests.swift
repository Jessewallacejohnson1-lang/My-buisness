//
//  NewsCardGrowsUITests.swift
//  Block Party — an outlet's News card on the Community tab grows into its page in the app, never the outlet's website
//  at once, and a drag down closes the page back into the card (BP app news 07).
//

import XCTest

final class NewsCardGrowsUITests: XCTestCase {

    func testAnOutletsStoryOpensInTheAppAndADragDownClosesIt() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-open-friends", "-town-samples", "-ui-tests"]
        app.launch()
        let news = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "News from "))
        XCTAssertTrue(news.firstMatch.waitForExistence(timeout: 15), "no News on the Community tab")

        // WJON's sample story, on wjon.com, a few cards down.
        let story = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "News from WJON"))
        var card = story.onScreen(in: app)
        for _ in 0..<10 where card == nil {
            app.swipeUp(velocity: .slow)
            card = story.onScreen(in: app)
        }
        try XCTUnwrap(card, "WJON's card never came on screen").tap()

        let read = app.buttons["Read article"].firstMatch
        XCTAssertTrue(read.waitForExistence(timeout: 5), "a tap on the card didn't open the story's page")

        let middle = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 350)))
        XCTAssertTrue(read.waitForNonExistence(timeout: 5), "a drag down didn't close the page")
        // The samples have two friend requests waiting: the tab stays on Community all the same.
        XCTAssertNotNil(story.onScreen(in: app), "the page didn't close back onto its card")
    }
}
