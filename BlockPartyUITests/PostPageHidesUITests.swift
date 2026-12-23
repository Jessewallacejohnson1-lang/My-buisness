//
//  PostPageHidesUITests.swift
//  Block Party — a post on its own page, opened from the bell (BP app break-it 13): Delete takes it off the page, and
//  Not interested folds it into the feed's "Hidden · Undo" line, as both do on Town and on a #tag's page. The page
//  drew the card whatever was hidden, so a Delete that had worked looked as if it had failed.
//

import XCTest

final class PostPageHidesUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// The bell's sample row for Marlene's post, tapped: her post on its own page.
    private func openPost(_ flags: [String] = []) -> XCUIElement {
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-town-posts", "-notice-samples",
                               "-open-notifications", "-ui-tests"] + flags
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'mentioned you in a post'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "no post row on the bell's page")
        row.tap()
        let menu = app.descendants(matching: .any)["More options"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "no ••• on the Post page")
        return menu
    }

    func testDeletingYourPostTakesItOffItsPage() {
        let menu = openPost(["-town-posts-yours"])
        menu.tap()
        app.buttons["Delete"].firstMatch.tap()
        let ask = app.sheets["Delete post?"]
        XCTAssertTrue(ask.waitForExistence(timeout: 5), "Delete didn't ask first")
        ask.buttons["Delete"].tap()

        XCTAssertTrue(menu.waitForNonExistence(timeout: 5), "the deleted post is still on its page")
        XCTAssertFalse(app.buttons["Undo"].exists, "a Delete has no Undo")
        XCTAssertTrue(app.buttons["Back"].exists, "the page lost its Back")
    }

    func testNotInterestedFoldsThePostToItsUndoLineAndUndoBringsItBack() {
        let menu = openPost()
        menu.tap()
        let notInterested = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Not interested'")).firstMatch
        XCTAssertTrue(notInterested.waitForExistence(timeout: 5), "the ••• sheet has no Not interested")
        notInterested.tap()

        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "no Hidden · Undo line on the Post page")
        XCTAssertTrue(app.staticTexts["Hidden"].exists)
        XCTAssertFalse(menu.exists, "the post is still drawn beside its Undo line")

        undo.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "Undo didn't bring the post back")
    }
}
