//
//  PollTitleTapUITests.swift
//  Block Party — back to a poll's question from a choice (BP app backlog 158; Jesse, 2026-12-29: "it wouldn't let me
//  edit the title after I left it"). The words are 32 pt tall: a finger a few points over or under them did nothing,
//  and what was typed next went in the choice.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class PollTitleTapUITests: XCTestCase {
    func testATapJustOffTheTitlePutsTheCursorInIt() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-town-samples", "-ui-tests", "-new-post", "-new-poll", "First post is up now^Pizza^Burger"]
        app.launch()

        let title = app.descendants(matching: .any)["new-poll-question"]
        let choice = app.descendants(matching: .any)["new-poll-choice-1"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "no Poll page")
        let height = title.frame.height
        // 10 and 4 pt over the words, on them, and 4 and 10 pt under them, at the same letter (the ticket's range).
        for (letter, y) in [("V", -10), ("W", -4), ("X", height / 2), ("Y", height + 4), ("Z", height + 10)] {
            choice.tap()
            title.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 75, dy: y)).tap()
            app.typeText(letter)
            let words = title.value as? String ?? ""
            XCTAssertTrue(words.contains(letter), "\(y) pt down the title: it reads \"\(words)\"")
            XCTAssertFalse(words.hasSuffix(letter), "at the finger, not the end: \"\(words)\"")
        }
        XCTAssertEqual(choice.value as? String, "Pizza", "nothing typed in the choice")
    }
}
