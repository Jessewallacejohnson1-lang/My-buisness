//
//  OnboardingFinishTests.swift
//  Block Party — Next on onboarding's last step hands over to the tabs. On 2026-12-04 it didn't:
//  the Welcome island came up, the gate chose the tabs, and onboarding stayed on screen for good,
//  on Jesse's iPhone and on every simulator (BP app docs/plans/onboarding/issues/58). The gate's
//  two screens sat in a `Group`, straight in `LaunchHost`'s `ZStack` beside the launch's
//  `TimelineView`; `LaunchHost` now gives the app a parent of its own (docs/rules/swift-traps.md).
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class OnboardingFinishTests: XCTestCase {

    func testNextOnTheLastStepBringsUpTheTabs() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Contacts reads iPhone's contacts as it shows. Asked fresh each run and allowed before Next: on a simulator
        // that had never answered, Apple's sheet came up over the step and took Next's tap (2026-12-05).
        app.resetAuthorizationStatus(for: .contacts)
        // The test runner keeps the app's data between runs: start unfinished, on Contacts, the last step.
        app.launchArguments = ["-ui-tests", "-onboarding", "-town-samples",
                               "-onboarding.step", "contacts", "-onboarding.finished", "NO"]
        app.launch()

        let next = app.buttons["onboarding-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "not on onboarding")
        // Allowed till the step shows what it read: a wait for the prompt to go wasn't enough at load 200, its
        // sheet came up late and took Next's tap.
        let read = app.staticTexts.matching(NSPredicate(format: "label IN %@", ["On Block Party", "Invite to Block Party",
            "No contacts with a phone number or email.", "Contacts are off."])).firstMatch
        ContactsPrompt.allow { read.exists }
        XCTAssertTrue(read.exists, "Contacts never showed what it read")
        next.tap()
        // Not the Welcome island's words: it passes in a moment, and under a full run's load the
        // look-up missed it (2026-12-05).
        // The island holds the last step up till the answers land (`onboardingUp`), then the tabs come.
        XCTAssertTrue(app.buttons["Town"].waitForExistence(timeout: 10), "the tabs never came up after Next")
        // Gone once the 0.35 s cross-fade ends.
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: next)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 3), .completed, "onboarding stayed on screen over the tabs")
    }
}
