//
//  OneTopBarUITests.swift
//  Block Party — the one top row of Town, Friends and Search (BP app you-tab 20): your picture at its right opens your
//  Profile, whose bell beside your name opens Notifications, now the bell's only way in; the house opens the Town's page
//  from each tab. A UI test because each is a push from where a thumb lands.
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

    func testYourPictureThenTheBellOpensNotifications() {
        let app = launch("town")
        guard let you = button("Your profile", in: app) else { return XCTFail("no picture at the top of Town") }
        XCTAssertGreaterThan(you.frame.midX, app.windows.firstMatch.frame.midX, "your picture is at the right")
        XCTAssertNil(app.buttons.matching(identifier: "Notifications").onScreen(in: app), "the bell left Town")
        XCTAssertNil(app.buttons.matching(identifier: "Event calendar").onScreen(in: app), "the calendar left Town")
        you.tap()
        let bell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Notifications'")).firstMatch
        XCTAssertTrue(bell.waitForExistence(timeout: 10), "no bell beside your name")
        bell.tap()
        XCTAssertTrue(app.staticTexts["Notifications"].waitForExistence(timeout: 10), "the bell didn't open Notifications")
    }

    func testTheHouseOpensTheTownsPageFromFriendsAndSearch() {
        for (tab, label) in [("friends", "Block Party Friends"), ("search", "Block Party Search")] {
            let app = launch(tab)
            guard let house = button(label, in: app) else { return XCTFail("no house at the top of \(tab)") }
            house.tap()
            XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10), "the house didn't open the Town's page from \(tab)")
        }
    }
}
