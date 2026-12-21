//
//  EventCalendarPageTests.swift
//  Block Party — the Event calendar, opened from Search's Event calendar pill (the Week that opened it left the
//  Friends tab in friends 21), answers a touch (BP app five-tabs 14): the
//  grey fade behind its back arrow, 640 pt tall and clipped to the bar, took every touch under it, so Next month,
//  the days and the scroll did nothing. A UI test because the fault was where touches land on screen.
//

import XCTest

final class EventCalendarPageTests: XCTestCase {

    /// The three glass buttons answer a touch (backlog 91): search swaps the month's row for the field and Cancel brings
    /// it back; the filter opens Apple's menu with All Events on top.
    func testTheCalendarsButtonsAnswer() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding", "-open-tab", "search"]
        app.launch()
        let button = onScreenCalendarButton(app)
        XCTAssertNotNil(button, "Search's Event calendar tile isn't there")
        button?.tap()
        let search = app.buttons["Search Events"]
        XCTAssertTrue(search.waitForExistence(timeout: 20), "the Event calendar didn't open")
        XCTAssertTrue(app.buttons["Today"].exists)
        search.tap()
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "search didn't open its field")
        XCTAssertFalse(app.buttons["Today"].exists, "the field takes the month's row")
        cancel.tap()
        XCTAssertTrue(app.buttons["Filter"].waitForExistence(timeout: 10), "Cancel didn't bring the month's row back")
        app.buttons["Filter"].tap()
        XCTAssertTrue(app.buttons["All Events"].waitForExistence(timeout: 10), "the filter's menu didn't open")
    }

    /// The Town bar's calendar button opens the Event calendar on today (BP app town-feed 97).
    func testTownsCalendarButtonOpensTheEventCalendarOnToday() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding"]
        app.launch()
        let button = onScreenCalendarButton(app)
        XCTAssertNotNil(button, "the Town bar's calendar button isn't there")
        button?.tap()
        let today = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Today'")).firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 20), "the Event calendar didn't open on today")
    }

    /// Town's bar and Search both carry an "Event calendar" button, and every tab stays built: the one on screen.
    private func onScreenCalendarButton(_ app: XCUIApplication) -> XCUIElement? {
        let all = app.buttons.matching(NSPredicate(format: "label == 'Event calendar'"))
        guard all.firstMatch.waitForExistence(timeout: 20) else { return nil }
        let deadline = Date().addingTimeInterval(10)
        repeat {
            if let shown = all.allElementsBoundByIndex.first(where: { $0.isHittable }) { return shown }
            Thread.sleep(forTimeInterval: 0.3)
        } while Date() < deadline
        return nil
    }
}
