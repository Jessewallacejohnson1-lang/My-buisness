//
//  EventCalendarPageTests.swift
//  Block Party — the Event calendar, opened from Search's Event calendar pill (the Week that opened it left the
//  Friends tab in friends 21), answers a touch (BP app five-tabs 14): the
//  grey fade behind its back arrow, 640 pt tall and clipped to the bar, took every touch under it, so Next month,
//  the days and the scroll did nothing. A UI test because the fault was where touches land on screen.
//

import XCTest

final class EventCalendarPageTests: XCTestCase {

    func testNextMonthTurnsTheMonthOnTheWeeksCalendar() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding", "-open-tab", "search"]
        app.launch()
        let button = onScreenCalendarButton(app)
        XCTAssertNotNil(button, "Search's Event calendar pill isn't there")
        button?.tap()
        let next = app.buttons["Next month"]
        XCTAssertTrue(next.waitForExistence(timeout: 20), "the Event calendar didn't open")
        // Previous month is there on every month, off on the first: it comes on once the month has turned. A fresh
        // query each look: one bound before the tap was found again by its picture's name, "chevron.left", which
        // three buttons share, so it never read the turn (2026-12-02).
        let previousOn = app.buttons.matching(NSPredicate(format: "label == 'Previous month' AND isEnabled == true")).firstMatch
        XCTAssertFalse(previousOn.exists, "the calendar opens on this month, where Previous month is off")
        next.tap()
        XCTAssertTrue(previousOn.waitForExistence(timeout: 15), "Next month didn't turn the month")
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
