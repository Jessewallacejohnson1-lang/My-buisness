//
//  CommentDeleteAsksUITests.swift
//  Block Party — Delete on a comment asks "Delete comment?" first, in Apple's list, as Delete on your own post asks
//  (BP app break-it 42). Before, a hold and one tap took a comment away for good, with no ask and no way back.
//  A tap on a commenter's photo or name opens their profile, and a hold there still opens the menu (BP app backlog 179).
//

import XCTest

final class CommentDeleteAsksUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Marlene's sample post as yours, on its own page, its comments up: Dale's.
    private func openDalesComment() -> XCUIElement {
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-town-posts", "-town-posts-yours",
                               "-notice-samples", "-open-notifications", "-ui-tests"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'mentioned you in a post'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "no post row on the bell's page")
        row.tap()
        return showComments()
    }

    /// The Post page's comments up: Dale's.
    private func showComments() -> XCUIElement {
        let comments = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Comment'")).firstMatch
        XCTAssertTrue(comments.waitForExistence(timeout: 10), "no Comment button on the Post page")
        comments.tap()
        let comment = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Saved us a table'")).firstMatch
        XCTAssertTrue(comment.waitForExistence(timeout: 10), "Dale's comment isn't in the sheet")
        return comment
    }

    /// Dale's comment, held, and Delete tapped.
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
        let comment = openDalesComment()

        // Cancel, or on iOS 26, where Apple's list shows none, a tap outside it: the comment stays.
        var ask = askToDelete(comment)
        let cancel = ask.buttons["Cancel"]
        if cancel.exists {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        }
        XCTAssertTrue(ask.waitForNonExistence(timeout: 5), "the ask didn't close")
        XCTAssertTrue(comment.exists, "Cancel took the comment away")

        ask = askToDelete(comment)
        ask.buttons["Delete"].tap()
        XCTAssertTrue(comment.waitForNonExistence(timeout: 5), "Delete left the comment in the sheet")
    }

    /// The photo, then the name: each takes the sheet down with their profile up under it. A hold on either is the
    /// comment's menu, never the profile.
    func testACommentersPhotoAndNameOpenTheirProfile() {
        var comment = openDalesComment()
        let photo = CGVector(dx: 28, dy: 24), name = CGVector(dx: 72, dy: 14)
        let profile = app.staticTexts["Dale Brunner"].firstMatch

        let menu = app.buttons["Delete"].firstMatch
        for spot in [photo, name] {
            comment.coordinate(withNormalizedOffset: .zero).withOffset(spot).press(forDuration: 1)
            XCTAssertTrue(menu.waitForExistence(timeout: 5), "a hold on the photo or the name has no menu")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            XCTAssertTrue(menu.waitForNonExistence(timeout: 5), "the menu didn't close")
            XCTAssertTrue(comment.exists, "a hold on the photo or the name took the comments down")
        }

        func opensProfile(_ spot: CGVector, _ what: String) {
            comment.coordinate(withNormalizedOffset: .zero).withOffset(spot).tap()
            XCTAssertTrue(comment.waitForNonExistence(timeout: 5), "a tap on the \(what) left the comments up")
            XCTAssertTrue(profile.waitForExistence(timeout: 5), "a tap on the \(what) didn't open their profile")
        }
        opensProfile(photo, "photo")
        // Back's frame is the whole top bar: its arrow is at the left.
        app.buttons["Back"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
        comment = showComments()
        opensProfile(name, "name")
    }
}
