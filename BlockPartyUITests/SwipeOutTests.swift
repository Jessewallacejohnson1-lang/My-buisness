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
        // The sheet's own X: the Profile under it has the words "Edit profile" too, and Back, not Close.
        sleep(1)
        XCTAssertTrue(app.buttons["Close"].firstMatch.exists, "it closed Edit profile too")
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
        let next = app.buttons["phone-next"].firstMatch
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

    /// A simulator has no scanner: the page says so, under the same X.
    func testTheCodeScannerSlidesOffOntoYourCode() {
        launch("-skip-onboarding", "-town-samples", "-open-profile")
        let share = app.buttons["Share your profile"].firstMatch
        see(share, "no Share your profile")
        share.tap()
        let scan = app.buttons["Scan a code"].firstMatch
        see(scan, "Your code didn't open")
        sleep(1)
        scan.tap()
        let close = app.buttons["Close"].firstMatch
        see(close, "the scanner didn't open")
        sleep(1)
        swipe()
        gone(close, "the swipe didn't close the scanner")
        sleep(1)
        see(scan, "it closed Your code too")
    }

    func testAnEventFromTheReviewQueueSwipesBack() {
        launch("-skip-onboarding", "-town-samples", "-open-profile", "-profile-moderation", "-review-queue-preview")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Free iPhone giveaway'")).firstMatch
        see(row, "no sample Event in the queue")
        row.tap()
        let back = app.buttons["Back"].firstMatch
        see(back, "its page didn't open")
        sleep(1)
        swipe()
        see(app.staticTexts["Review queue"].firstMatch, "the swipe didn't go back to the queue")
    }

    // MARK: Sign-up

    /// A typed question: one element that is not a static text (`TypedWords`).
    private func typed(_ words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", words)).firstMatch
    }

    func testASignUpQuestionGoesBackAndTheFirstStays() {
        launch("-onboarding", "-onboarding.step", "color", "-onboarding.finished", "NO",
               "-onboarding.name", "")
        let color = typed("Pick a color.")
        let name = typed("What should we call you?")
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

    /// The Welcome with phone sign-in on and nothing sent. By the name page's Log out: an account an earlier test left
    /// signed up goes past the Welcome.
    private func welcome() {
        launch("-onboarding", "-onboarding.step", "name", "-onboarding.finished", "NO", "-phone-sign-in", "stand-in")
        let out = app.buttons["Log out"].firstMatch
        see(out, "not on the name page")
        sleep(2)
        out.tap()
    }

    /// The texted code is a step of the phone number's own screen (BP app onboarding 82).
    func testTheTextedCodeGoesBackToTheNumberThenTheWelcome() {
        welcome()
        let start = app.buttons["Continue with phone"].firstMatch
        see(start, "not on the Welcome")
        start.tap()
        let number = app.textFields["Phone number"].firstMatch
        let next = app.buttons["phone-next"].firstMatch
        see(next, "the phone number didn't open")
        number.typeText("3205550142")
        next.tap()
        let code = typed("Enter the code")
        see(code, "Next didn't go on to the code")
        see(next, "the code's question didn't type")
        sleep(1)
        swipe()
        see(number, "the swipe didn't go back to the number")
        gone(code, "the code stayed up")
        XCTAssertEqual(number.value as? String, "3205550142", "the number wasn't kept")
        sleep(1)
        swipe()
        gone(number, "the swipe didn't close the phone number")
        see(start, "not back on the Welcome")
    }

    /// A number typed on Log in is fixed there: its code goes back to Log in, by the swipe and by the chevron.
    func testLogInsTextedCodeGoesBackToLogIn() {
        welcome()
        let door = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Log in'")).firstMatch
        see(door, "not on the Welcome")
        door.tap()
        let box = app.textFields["Phone number or email"].firstMatch
        see(box, "Log in didn't open")
        sleep(1)
        box.tap()
        box.typeText("3205550142")
        let code = typed("Enter the code")
        for way in ["swipe", "chevron"] {
            app.buttons["onboarding-next"].firstMatch.tap()
            see(code, "Log in didn't go on to the code")
            see(app.buttons["phone-next"].firstMatch, "the code's question didn't type")
            sleep(1)
            if way == "swipe" { swipe() } else { app.buttons["Back"].firstMatch.tap() }
            gone(code, "the \(way) left the code up")
            see(box, "not back on Log in by the \(way)")
            XCTAssertEqual(box.value as? String, "3205550142", "Log in lost the number")
            sleep(1)
        }
    }

    /// Contacts' bubbles and Find your friends' picture have a drag of their own; the edge is still the step's.
    func testPagesWithTheirOwnDragGoBack() {
        launch("-onboarding", "-onboarding.step", "contacts", "-onboarding.finished", "NO", "-town-samples")
        let all = app.buttons["See all contacts"].firstMatch
        see(all, "not on Contacts")
        sleep(3)
        swipe(to: 0.35)
        sleep(1)
        XCTAssertTrue(all.isHittable, "let go before halfway, it left")
        swipe()
        gone(all, "the swipe didn't leave Contacts")
        let friends = app.buttons["Not now"].firstMatch
        see(friends, "not on Find your friends")
        sleep(3)
        swipe()
        gone(friends, "the swipe didn't leave Find your friends")
    }
}
