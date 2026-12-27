//
//  OnboardingDoubleTapTests.swift
//  Block Party — a fast double tap on onboarding's Next or Back answers one step only (BP app break-it 17). The pill sits in
//  the same spot from step to step, and its second tap used to press the next step's button while that step slid in:
//  Follow any schools? was skipped unseen, and its Skip asked Apple for contacts before Find your friends had shown
//  why (ONBOARDING.md: permissions are asked in context). Back's second tap on the first question signed out.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class OnboardingDoubleTapTests: XCTestCase {

    /// Onboarding from `step`, nothing followed (`<5b5d>` is "[]"), as `OnboardingNextBarTests` starts it.
    private func launch(on step: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Asked fresh each run: a tap that reached Find your friends' Next brings Apple's question up.
        app.resetAuthorizationStatus(for: .contacts)
        app.launchArguments = ["-ui-tests", "-onboarding", "-onboarding.step", step, "-onboarding.finished", "NO",
                               "-onboarding.follows", "<5b5d>"]
        app.launch()
        return app
    }

    /// Follow 3's Next, twice: Follow any schools? comes up and stays.
    func testADoubleTapOnFollow3sNextStopsOnSchools() {
        let app = launch(on: "follow")
        let next = app.buttons["onboarding-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "no Next bar")
        // Follow 3 asks for 3 once its places are read; a failed read lets Next on.
        let follow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Follow, '"))
        if follow.element(boundBy: 0).waitForExistence(timeout: 10) {
            for followed in 1...3 {
                let pill = follow.element(boundBy: 0)
                XCTAssertTrue(pill.waitForExistence(timeout: 3), "no place to follow \(followed)")
                // Once the step has slid in and the last pill has popped.
                Thread.sleep(forTimeInterval: 0.6)
                pill.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
        XCTAssertTrue(next.wait(for: \.label, toEqual: "Next", timeout: 3), "Next bar says \(next.label)")

        next.doubleTap()
        let schools = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Follow any schools?'")).firstMatch
        XCTAssertTrue(schools.waitForExistence(timeout: 3), "never reached Follow any schools?")
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        XCTAssertTrue(schools.exists, "the second tap skipped Follow any schools?")
        XCTAssertEqual(next.label, "Skip")
    }

    /// Schools' Skip, twice: Find your friends comes up, and Apple's contacts question waits for its Next.
    func testADoubleTapOnSchoolsSkipDoesNotAskForContacts() {
        let app = launch(on: "schools")
        let next = app.buttons["onboarding-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "no Next bar")
        XCTAssertTrue(next.wait(for: \.label, toEqual: "Skip", timeout: 3), "Next bar says \(next.label)")

        next.doubleTap()
        let notNow = app.buttons["Not now"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 3), "never reached Find your friends")
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        XCTAssertFalse(ContactsPrompt.isUp, "the second tap asked for contacts while Find your friends slid in")
        XCTAssertTrue(notNow.exists, "the second tap left Find your friends")
    }

    /// Back on the second question, twice: the name page comes up and stays, where Back is Log out. One tap there still
    /// goes to the Welcome.
    func testADoubleTapOnBackStopsOnTheFirstQuestion() {
        let app = launch(on: "color")
        let back = app.buttons["Back"]
        XCTAssertTrue(back.waitForExistence(timeout: 15), "no Back on the color page")

        back.doubleTap()
        let logOut = app.buttons["Log out"], welcome = app.buttons["Already have an account? Log in"]
        XCTAssertTrue(logOut.waitForExistence(timeout: 3), "never reached the name page")
        XCTAssertFalse(welcome.waitForExistence(timeout: 1), "the second tap signed out to the Welcome")
        XCTAssertTrue(logOut.exists, "the second tap left the name page")

        logOut.tap()
        XCTAssertTrue(welcome.waitForExistence(timeout: 3), "one tap on Log out didn't reach the Welcome")
    }
}
