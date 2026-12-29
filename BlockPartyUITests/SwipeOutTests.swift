//
//  SwipeOutTests.swift
//  Block Party — a swipe from the left edge leaves each screen that once closed only by its arrow or X (BP app backlog
//  157). UI tests because AXe's touches never start a screen-edge swipe.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class SwipeOutTests: XCTestCase {

    private var app: XCUIApplication!

    private func launch(_ flags: String...) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-tests"] + flags
        app.launch()
    }

    /// A finger from the left edge to `x` of the width. Slow and held at its end, so where it stops decides, not a fling.
    private func swipe(to x: CGFloat = 0.9, height y: CGFloat = 0.5) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: y)).withOffset(CGVector(dx: 1, dy: 0))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)),
                   withVelocity: .default, thenHoldForDuration: 0.3)
    }

    private func see(_ element: XCUIElement, _ why: String, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 20), why, line: line)
    }

    private func gone(_ element: XCUIElement, _ why: String, line: UInt = #line) {
        XCTAssertTrue(element.waitForNonExistence(timeout: 10), why, line: line)
    }

    private var post: XCUIElement { app.descendants(matching: .any)["new-post-words"].firstMatch }

    private func openPost() {
        launch("-skip-onboarding", "-town-samples")
        let button = app.buttons["New post"].firstMatch
        see(button, "no Post button")
        button.tap()
        see(post, "New post didn't open")
        // Its circle and fade end.
        sleep(1)
    }

    // MARK: New post

    func testAnEmptyNewPostSlidesOffAndOpensAgain() {
        openPost()
        swipe(to: 0.3)
        XCTAssertTrue(post.waitForExistence(timeout: 3) && post.isHittable, "a short drag closed New post")
        swipe()
        gone(post, "the swipe didn't close New post")
        app.buttons["New post"].firstMatch.tap()
        see(post, "New post didn't open again")
    }

    func testNewPostWithWordsAsksDiscard() {
        openPost()
        post.tap()
        post.typeText("Lost cat")
        swipe()
        see(app.buttons["Discard"].firstMatch, "the swipe didn't ask")
        XCTAssertTrue(post.exists, "the words went without an answer")
        app.buttons["Discard"].firstMatch.tap()
        gone(post, "Discard didn't close New post")
    }

    func testNewEventAndPollGoBackToNewPost() {
        openPost()
        app.buttons["New event"].firstMatch.tap()
        let title = app.staticTexts["New event"]
        see(title, "New event didn't open")
        sleep(1)
        swipe()
        gone(title, "the swipe didn't leave New event")
        XCTAssertTrue(post.exists, "it left New post too")

        app.buttons["Poll"].firstMatch.tap()
        gone(app.buttons["Poll"].firstMatch, "the Poll didn't open")
        sleep(1)
        swipe()
        see(app.buttons["Poll"].firstMatch, "the swipe didn't leave the Poll")
    }

    // MARK: The other covers

    func testTheMapSlidesOffAndAMidScreenDragDoesNot() {
        launch("-skip-onboarding", "-town-samples", "-open-map")
        let close = app.buttons["Close the map"]
        see(close, "the map didn't open")
        sleep(2)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)))
        XCTAssertTrue(close.exists, "a drag on the map closed it")
        swipe()
        gone(close, "the swipe didn't close the map")
    }

    func testPhotoAdjustSlidesOffOntoEditProfile() {
        launch("-skip-onboarding", "-town-samples", "-open-profile", "-profile-edit", "-profile-adjust", "photo")
        let photo = app.descendants(matching: .any)["Your photo"].firstMatch
        see(photo, "Adjust didn't open")
        sleep(1)
        swipe()
        gone(photo, "the swipe didn't close Adjust")
        XCTAssertTrue(app.staticTexts["Edit profile"].exists, "it closed Edit profile too")
    }

    func testBusinessSetupGoesBackAStepThenCloses() {
        launch("-skip-onboarding", "-town-samples", "-business-setup", "kind")
        let kind = app.staticTexts["Is it a business or an organization?"]
        let find = app.staticTexts["What's the business name?"]
        see(kind, "the setup didn't open")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Business'")).firstMatch.tap()
        app.buttons["Next"].firstMatch.tap()
        see(find, "Next didn't go on")
        sleep(1)
        swipe()
        see(kind, "the swipe didn't go back a step")
        gone(find, "Find stayed up")
        sleep(1)
        swipe()
        gone(kind, "the swipe didn't close the setup")
        XCTAssertTrue(app.buttons["Town"].waitForExistence(timeout: 10), "not back on the app")
    }

    func testPhoneNumberSlidesOffOntoSettings() {
        launch("-skip-onboarding", "-town-samples", "-open-profile", "-profile-settings", "-phone-sign-in")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Phone number'")).firstMatch
        see(row, "no Phone number row")
        row.tap()
        let next = app.buttons["Close"].firstMatch
        see(next, "Phone didn't open")
        sleep(1)
        swipe()
        gone(next, "the swipe didn't close Phone")
        see(app.staticTexts["Settings"].firstMatch, "not back on Settings")
    }

    /// Settings comes up on the stack from the first frame here, as an Event page put back after iOS closed the app does.
    func testAPageThereFromTheFirstFrameSwipesBack() {
        launch("-skip-onboarding", "-town-samples", "-open-profile", "-profile-settings")
        let title = app.staticTexts["Settings"].firstMatch
        see(title, "Settings didn't open")
        sleep(1)
        swipe()
        gone(title, "the swipe didn't leave Settings")
    }

    // MARK: Sign-up

    func testASignUpQuestionGoesBackAndTheFirstStays() {
        launch("-onboarding", "-onboarding.step", "color", "-onboarding.finished", "NO")
        let color = app.staticTexts["Pick a color."].firstMatch
        let name = app.staticTexts["What should we call you?"].firstMatch
        see(color, "not on the color")
        sleep(2)
        swipe()
        see(name, "the swipe didn't go back to the name")
        gone(color, "the color stayed up")
        sleep(2)
        swipe()
        sleep(1)
        XCTAssertTrue(name.exists, "a swipe on the first question signed out")
    }
}
