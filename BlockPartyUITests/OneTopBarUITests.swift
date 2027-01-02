//
//  OneTopBarUITests.swift
//  Block Party — the one top row of Town, Friends and Search (BP app you-tab 20): on Town the bell at the left
//  of your picture opens Notifications, and your picture your Profile; the house opens the Town's page from all
//  three. A UI test because each is a push from where a thumb lands.
//

import XCTest

final class OneTopBarUITests: XCTestCase {

    private func launch(_ tab: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding", "-town-samples", "-open-tab", tab]
        app.launch()
        return app
    }

    /// Every tab stays built: the button a thumb can reach.
    private func button(_ label: String, in app: XCUIApplication) -> XCUIElement? {
        let all = app.buttons.matching(identifier: label)
        guard all.firstMatch.waitForExistence(timeout: 20) else { return nil }
        let deadline = Date().addingTimeInterval(10)
        repeat {
            if let shown = all.onScreen(in: app) { return shown }
            Thread.sleep(forTimeInterval: 0.3)
        } while Date() < deadline
        return nil
    }

    func testTownsBellOpensNotificationsAndYourPictureYourProfile() {
        let app = launch("town")
        guard let you = button("Your profile", in: app) else { return XCTFail("no picture at the top of Town") }
        XCTAssertGreaterThan(you.frame.midX, app.windows.firstMatch.frame.midX, "your picture is at the right")
        XCTAssertNil(app.buttons.matching(identifier: "Event calendar").onScreen(in: app), "the calendar left Town")
        let bell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Notifications'")).firstMatch
        XCTAssertTrue(bell.exists, "no bell on Town")
        XCTAssertLessThan(bell.frame.midX, you.frame.minX, "the bell is at the left of your picture")
        bell.tap()
        XCTAssertTrue(app.staticTexts["Notifications"].waitForExistence(timeout: 10), "the bell didn't open Notifications")
        // Its frame is the whole bar, the arrow at the left.
        app.buttons["Back"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
        guard let again = button("Your profile", in: app) else { return XCTFail("Back didn't land on Town") }
        again.tap()
        XCTAssertTrue(app.buttons["Edit profile"].waitForExistence(timeout: 10), "your picture didn't open your Profile")
    }

    func testTheHouseOpensTheTownsPageFromEveryTab() {
        for (tab, label) in [("town", "Block Party"), ("friends", "Block Party Friends"), ("search", "Block Party Search")] {
            let app = launch(tab)
            guard let house = button(label, in: app) else { return XCTFail("no house at the top of \(tab)") }
            house.tap()
            XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10), "the house didn't open the Town's page from \(tab)")
        }
    }
}
