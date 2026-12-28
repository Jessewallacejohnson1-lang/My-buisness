//
//  CommentDeleteAsksUITests.swift
//  Block Party — Delete on a comment asks "Delete comment?" first, in Apple's list, as Delete on your own post asks
//  (BP app break-it 42). Before, a hold and one tap took a comment away for good, with no ask and no way back.
//

import XCTest

final class CommentDeleteAsksUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Marlene's sample post as yours, on its own page, its comments up: Dale's comment, held, and Delete tapped.
    private func askToDelete(_ comment: XCUIElement) -> XCUIElement {
        comment.press(forDuration: 1)
        let delete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "a hold on a comment of your post has no Delete")
        delete.tap()
        let ask = app.sheets["Delete comment?"]
        XCTAssertTrue(ask.waitForExistence(timeout: 5), "Delete didn't ask first")
        return ask
    }

    func testDeleteOnACommentAsksAndCancelKeepsIt() {
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-town-posts", "-town-posts-yours",
                               "-notice-samples", "-open-notifications", "-ui-tests"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'mentioned you in a post'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "no post row on the bell's page")
        row.tap()
        let comments = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Comment'")).firstMatch
        XCTAssertTrue(comments.waitForExistence(timeout: 10), "no Comment button on the Post page")
        comments.tap()
        let comment = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Saved us a table'")).firstMatch
        XCTAssertTrue(comment.waitForExistence(timeout: 10), "Dale's comment isn't in the sheet")

        // Cancel, or on iOS 26, where Apple's list shows none, a tap outside it: the comment stays.
        var ask = askToDelete(comment)
        let cancel = ask.buttons["Cancel"]
        let outside = app.otherElements["PopoverDismissRegion"]
        if cancel.exists {
            cancel.tap()
        } else if outside.exists {
            outside.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap()
        }
        XCTAssertTrue(ask.waitForNonExistence(timeout: 5), "the ask didn't close")
        XCTAssertTrue(comment.exists, "Cancel took the comment away")

        ask = askToDelete(comment)
        ask.buttons["Delete"].tap()
        XCTAssertTrue(comment.waitForNonExistence(timeout: 5), "Delete left the comment in the sheet")
    }
}
