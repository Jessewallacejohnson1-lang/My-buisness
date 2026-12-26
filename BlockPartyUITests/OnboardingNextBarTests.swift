//
//  OnboardingNextBarTests.swift
//  Block Party — onboarding's locked rule (ONBOARDING.md): the Next bar never moves, except
//  to ride with the keyboard. Walks every question step and reads the bar's frame on each,
//  then steps back once. The typed pages (name, color, event, gender, birthday; BP app onboarding 73) have no
//  dashes and the wide round pill, 16 pt in: riding the keyboard on the name page, over the wheel on Birthday.
//  From Photo the pill is every step's in every step's spot; Photo's Skip goes on without a photo (onboarding 57).
//  Birthday starts on a saved one, so Next is allowed (ticket 19); Interests takes 3 picks (20);
//  Follow 3 takes 3 follows once its places are read (22); Schools says Skip (61); Find your friends' Next asks
//  iPhone for contacts, which the test allows, from a fresh answer each run (23).
//
//  `-onboarding` shows the flow as a first launch would; the `-onboarding.*` pairs set its
//  saved place and name, and `-bp.interests` its picks, through the
//  launch arguments' defaults domain, so every run starts on the Welcome with no name and no picks
//  even though the test runner keeps the app's data between runs.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class OnboardingNextBarTests: XCTestCase {

    /// The progress bar, by what VoiceOver reads on it.
    /// The dashes' "Step n of 6": they start at Interests (BP app onboarding 73).
    private func bar(_ app: XCUIApplication, _ step: Int) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Step \(step) of 7")).firstMatch
    }

    /// The bar's frame once it has held still for 0.3 s (the keyboard leaving carries it down).
    private func resting(_ next: XCUIElement) -> CGRect {
        let deadline = Date().addingTimeInterval(3)
        var last = next.frame
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            if next.frame == last { break }
            last = next.frame
        }
        return last
    }

    /// The bar's frame once it has come to rest (the keyboard leaving carries it down).
    private func settled(_ next: XCUIElement, at home: CGRect) -> CGRect {
        let deadline = Date().addingTimeInterval(3)
        while next.frame != home, Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
        return next.frame
    }

    func testNextBarHoldsStillOnEveryStep() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // A refusal kept from an earlier run would end the flow on Find your friends.
        app.resetAuthorizationStatus(for: .contacts)
        // Follow 3's picks and Interests' stay saved between runs too: `<5b5d>` is "[]", so it starts on
        // none, and `()` empties the interests a run before left under their own key. Starts on the name page:
        // Create account before it would make a live account (onboarding 27).
        app.launchArguments = ["-ui-tests", "-onboarding",
                               "-onboarding.step", "name", "-onboarding.finished", "NO",
                               "-onboarding.name", "", "-onboarding.firstName", "", "-onboarding.lastName", "",
                               "-onboarding.bio", "", "-onboarding.birthday", "2001-10-24", "-onboarding.kids", "",
                               "-bp.interests", "()", "-onboarding.interests", "()", "-onboarding.follows", "<5b5d>"]
        app.launch()

        let next = app.buttons["onboarding-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "no Next bar")
        // The name page (BP app onboarding 73): no dashes; one line, and the wide round pill riding the keyboard
        // that comes up with the page. The typing is whole at once under `-ui-tests`.
        let name = app.textFields["Your name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "not on the name page")
        XCTAssertFalse(bar(app, 1).exists, "dashes on the name page")
        name.tap()
        name.typeText("Avery")
        let riding = resting(next)
        XCTAssertEqual(riding.width, app.frame.width - 32, accuracy: 0.5, "not the wide round pill")
        XCTAssertEqual(riding.height, 48, accuracy: 0.5)
        next.tap()
        // Color, event and gender each go on with Skip, and the pill stays where the page before left it.
        for (page, mark) in [("color", app.buttons["Blue"]), ("event", app.textFields["Art Crawl, hockey game…"]),
                             ("gender", app.buttons["Nonbinary"])] {
            XCTAssertTrue(mark.waitForExistence(timeout: 3), "never reached the \(page) page")
            XCTAssertTrue(next.wait(for: \.label, toEqual: "Skip", timeout: 3), "the \(page) page's pill says \(next.label)")
            XCTAssertEqual(resting(next).width, riding.width, accuracy: 0.5, "the \(page) page's pill isn't the typed pages'")
            next.tap()
        }
        // Birthday opens its wheel (ticket 19): the pill rides above it, no dashes.
        let day = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'October 24, 2001'")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 3), "never reached Birthday")
        XCTAssertFalse(bar(app, 1).exists, "dashes on Birthday")
        let wheel = resting(next)
        XCTAssertEqual(wheel.width, riding.width, accuracy: 0.5, "Birthday's pill isn't the typed pages'")
        XCTAssertEqual(app.frame.maxY - wheel.maxY, 272 + 12, accuracy: 0.5, "not 12 pt over the wheel's 272 pt panel")
        next.tap()
        // The kids page (BP app onboarding 75): the typed pages' pill says Skip till Yes or No; Yes picks Families &
        // kids on Interests, so it asks for 2 more there.
        let yes = app.buttons["Yes"]
        XCTAssertTrue(yes.waitForExistence(timeout: 3), "never reached the kids page")
        XCTAssertFalse(bar(app, 1).exists, "dashes on the kids page")
        XCTAssertTrue(next.wait(for: \.label, toEqual: "Skip", timeout: 3), "the kids page's pill says \(next.label)")
        XCTAssertEqual(resting(next).width, riding.width, accuracy: 0.5, "the kids page's pill isn't the typed pages'")
        yes.tap()
        XCTAssertTrue(next.wait(for: \.label, toEqual: "Next", timeout: 3), "the kids page's pill says \(next.label)")
        next.tap()
        // Photo, typed on black since onboarding 76: one button, Add photo, in the typed pages' pill spot; Skip goes
        // on without a photo. The business page waits for Schools.
        let addPhoto = app.buttons["onboarding-add-photo"]
        XCTAssertTrue(addPhoto.waitForExistence(timeout: 3), "never reached the photo step")
        XCTAssertFalse(app.buttons["No thanks"].exists, "the business page came before the photo (onboarding 76)")
        XCTAssertFalse(bar(app, 1).exists, "dashes on the photo step")
        XCTAssertFalse(next.exists, "Next and Add photo both on the photo step")
        let photo = resting(addPhoto)
        XCTAssertEqual(photo.width, riding.width, accuracy: 0.5, "the photo step's pill isn't the typed pages'")
        XCTAssertGreaterThan(photo.maxY, riding.maxY, "the pill didn't ride the keyboard on the name page")
        XCTAssertLessThan(wheel.maxY, photo.maxY, "the pill didn't ride above the wheel on Birthday")
        app.buttons["Skip"].tap()
        XCTAssertTrue(bar(app, 1).waitForExistence(timeout: 3), "never reached Interests")
        let home = resting(next)
        XCTAssertEqual(home.height, 48, accuracy: 0.5)   // Luma's flat pill (onboarding 34)
        XCTAssertEqual(home.width, app.frame.width - 40, accuracy: 0.5, "not every step's pill, 20 pt in from each side")

        // Interests (dash 1) to Contacts (dash 6), past the business page (dash 4): four moves, the frame read after
        // each.
        let reached = [1: 2, 2: 3, 3: 5, 4: 6]
        for step in 1...4 {
            switch step {
            case 1:
                // Interests asks for 3 before it lets you on (ticket 20); the kids page's Yes made one already (75).
                // The title rolls its number (onboarding 26): read it once the roll has landed.
                XCTAssertTrue(next.wait(for: \.label, toEqual: "Pick 2 more", timeout: 3), "Next bar says \(next.label)")
                XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Families & kids' AND isSelected == YES"))
                    .element(boundBy: 0).waitForExistence(timeout: 3), "Families & kids isn't picked")
                for picked in 1...2 {
                    // The first row not yet picked (onboarding 28).
                    let chip = app.buttons.matching(NSPredicate(format: "identifier == 'interest-chip' AND isSelected == NO"))
                        .element(boundBy: 0)
                    XCTAssertTrue(chip.waitForExistence(timeout: 3), "no chip to pick \(picked)")
                    Thread.sleep(forTimeInterval: 0.6)
                    chip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                }
                XCTAssertTrue(next.wait(for: \.label, toEqual: "Next", timeout: 3), "Next bar says \(next.label)")
                next.tap()
            case 2:
                // Follow 3 asks for 3 once its places are read (ticket 22, a grid since 26); a failed read
                // lets Next on.
                if app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Follow, '")).element(boundBy: 0)
                    .waitForExistence(timeout: 10) {
                    XCTAssertTrue(next.wait(for: \.label, toEqual: "Follow 3 more", timeout: 3), "Next bar says \(next.label)")
                    for followed in 1...3 {
                        let pill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Follow, '")).element(boundBy: 0)
                        XCTAssertTrue(pill.waitForExistence(timeout: 3), "no place to follow \(followed)")
                        // Once the step has slid in and the last pill has popped, as the chips above.
                        Thread.sleep(forTimeInterval: 0.6)
                        pill.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                    }
                }
                XCTAssertTrue(next.wait(for: \.label, toEqual: "Next", timeout: 3), "Next bar says \(next.label)")
                next.tap()
            case 3:
                // Schools goes on with nothing followed (onboarding 61), to an adult's business page with its dash
                // (onboarding 76, business-accounts 03): No thanks goes on as a neighbour, to Find your friends.
                XCTAssertTrue(next.wait(for: \.label, toEqual: "Skip", timeout: 3), "Next bar says \(next.label)")
                next.tap()
                let no = app.buttons["No thanks"]
                XCTAssertTrue(no.waitForExistence(timeout: 3), "no business page after an adult's Schools")
                XCTAssertTrue(bar(app, 4).exists, "the business page's dash")
                no.tap()
            case 4:
                next.tap()
                ContactsPrompt.allow { bar(app, 6).exists }
            default:
                next.tap()
            }
            XCTAssertTrue(bar(app, reached[step]!).waitForExistence(timeout: 3), "never got past step \(step)")
            XCTAssertEqual(settled(next, at: home), home, "Next bar moved on step \(step)")
        }

        app.buttons["Back"].tap()
        XCTAssertTrue(bar(app, 5).waitForExistence(timeout: 3))
        XCTAssertEqual(next.frame, home, "Next bar moved going back")
    }
}
