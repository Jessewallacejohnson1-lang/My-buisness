//
//  LaunchBallTests.swift
//  Block Party — after the launch the Town feed is there and answers a tap. The splash deleted on
//  2026-09-18 left the app black on every cold start while every test passed, because the tests
//  never saw it (docs/rules/swift-traps.md); this one plays the launch and waits it out.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class LaunchBallTests: XCTestCase {

    /// The launch plays, and once it has gone a tap on Town's first card opens its Event page.
    /// A layer left over the app takes the tap and the page never opens (2026-11-01: an invisible
    /// launch layer did exactly that while every frame looked right).
    func testTownIsThereAndTappableAfterTheLaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // `-launch-play` plays the launch under `-ui-tests`, which otherwise skips it, and shows it
        // to XCUITest as the element `launch`.
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-ui-tests", "-launch-play",
                               "-daily-samples", "-daily-hour", "12"]
        app.launch()
        XCTAssertTrue(app.otherElements["launch"].waitForExistence(timeout: 10), "the launch didn't play")

        // Town's first Event is a small card since town-feed 87; a tap on its middle opens its page.
        let card = app.descendants(matching: .any)["small-event-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "no event card on Town")
        // Under 1 s on a phone, and the app shows within 6 s whatever happens. A fixed wait, because
        // XCUITest still lists the finished launch's element (hidden from VoiceOver, untouchable)
        // and never sees it go: the tap below is the proof that it went.
        Thread.sleep(forTimeInterval: 9)
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 15), "Town's card didn't open after the launch")
    }

    /// Once the yellow is mostly gone, a tap goes through to Town; before that the launch takes it
    /// and does nothing (Jesse, 2026-11-02 and 2026-11-18). Held moments (`-launch-at`): 1500 is the
    /// circle become the Post button with the rest of the yellow gone, 300 is the still on full yellow (LaunchMotionTests
    /// checks both).
    func testATapOnceTheYellowIsGoneReachesTown() {
        continueAfterFailure = false
        for (moment, opens) in [("1500", true), ("300", false)] {
            let app = XCUIApplication()
            app.launchArguments = ["-open-tab", "town", "-town-samples", "-ui-tests", "-launch-play",
                                   "-launch-at", moment, "-daily-samples", "-daily-hour", "12"]
            app.launch()
            let card = app.descendants(matching: .any)["small-event-card"].firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 10), "no event card on Town")
            Thread.sleep(forTimeInterval: 2)
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertEqual(app.buttons["Back"].waitForExistence(timeout: opens ? 15 : 4), opens,
                           opens ? "a tap once the yellow was gone didn't reach Town" : "a tap on the yellow went through to Town")
            app.terminate()
        }
    }
}
