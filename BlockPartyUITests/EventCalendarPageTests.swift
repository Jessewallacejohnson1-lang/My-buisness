//
//  EventCalendarPageTests.swift
//  Block Party — the Event calendar opened from the Week (on the Friends tab since five-tabs 17) answers a touch (BP
//  app five-tabs 14): the
//  grey fade behind its back arrow, 640 pt tall and clipped to the bar, took every touch under it, so Next month,
//  the days and the scroll did nothing. A UI test because the fault was where touches land on screen.
//

import XCTest

final class EventCalendarPageTests: XCTestCase {

    func testNextMonthTurnsTheMonthOnTheWeeksCalendar() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding", "-open-tab", "friends"]
        app.launch()
        // The tab opens on Groups with no chats (friends 16): the Week is on its Friends page.
        let friends = app.buttons["Friends"].firstMatch
        XCTAssertTrue(friends.waitForExistence(timeout: 20), "the Friends tab's Friends picture tab isn't there")
        friends.tap()
        let button = app.buttons["calendar"]
        XCTAssertTrue(button.waitForExistence(timeout: 20), "the Week's calendar button isn't on the Friends tab")
        button.tap()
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
}
