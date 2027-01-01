//
//  AfterFramesTests.swift
//  Block Party — a tab's first visit waits for its page to be drawn before it slides in (tab-lag 04).
//

import XCTest
@testable import BlockParty

@MainActor
final class AfterFramesTests: XCTestCase {
    func testRunsOnceAndNotBeforeTheFrames() {
        let ran = expectation(description: "ran")
        ran.assertForOverFulfill = true
        var calls = 0
        AfterFrames.run(2) {
            calls += 1
            ran.fulfill()
        }
        XCTAssertEqual(calls, 0, "the work never runs in the same turn")
        wait(for: [ran], timeout: 20)
        XCTAssertEqual(calls, 1)
        // A few more frames: the link has stopped.
        let later = expectation(description: "later")
        AfterFrames.run(3) { later.fulfill() }
        wait(for: [later], timeout: 20)
        XCTAssertEqual(calls, 1)
    }
}

@MainActor
final class TabSelectionTests: XCTestCase {
    func testAnyChangeOfTabTakesOverFromAWaitingSlide() {
        let tabs = TabSelection(.town)
        XCTAssertEqual(tabs.going, .town)
        tabs.going = .friends  // a tap whose first page is still being drawn
        tabs.tab = .search     // a launch flag or a tap on the Town feed's search
        XCTAssertEqual(tabs.going, .search)
    }

    /// tab-lag 05: the pages are made early in the bar's order, skipping the one on screen and any visited.
    func testEarlyPagesComeInTheBarsOrder() {
        let tabs = TabSelection(.town)
        var made: [Tab] = []
        while let page = tabs.nextEarly() {
            made.append(page)
            tabs.visited.insert(page)
        }
        XCTAssertEqual(made, [.friends, .search], "a neighbour's bar has no Insights (five-tabs 17), nor You (you-tab 17)")
        XCTAssertTrue(tabs.allBuilt)

        let owner = TabSelection(.town)
        owner.bar = Tab.bar(business: true)
        XCTAssertEqual(owner.nextEarly(), .insights, "an Owner's bar makes Insights second")

        let onSearch = TabSelection(.search)
        onSearch.visited = [.friends]
        XCTAssertEqual(onSearch.nextEarly(), .town, "a launch onto another tab makes Town first")
        XCTAssertFalse(onSearch.allBuilt)
        onSearch.visited.insert(.town)
        XCTAssertNil(onSearch.nextEarly())
        XCTAssertTrue(onSearch.allBuilt)
    }

    /// No page is made while a tab slides or waits for its page: that would stall the slide.
    func testNoEarlyPageDuringASwitch() {
        let tabs = TabSelection(.town)
        tabs.leaving = .friends
        XCTAssertNil(tabs.nextEarly())
        tabs.leaving = nil
        tabs.going = .search
        XCTAssertNil(tabs.nextEarly())
        XCTAssertFalse(tabs.allBuilt, "still to make, once the switch is over")
        tabs.going = .town
        XCTAssertEqual(tabs.nextEarly(), .friends)
    }
}
