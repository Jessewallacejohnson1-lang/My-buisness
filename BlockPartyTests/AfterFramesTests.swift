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
        wait(for: [ran], timeout: 2)
        XCTAssertEqual(calls, 1)
        // A few more frames: the link has stopped.
        let later = expectation(description: "later")
        AfterFrames.run(3) { later.fulfill() }
        wait(for: [later], timeout: 2)
        XCTAssertEqual(calls, 1)
    }
}

@MainActor
final class TabSelectionTests: XCTestCase {
    func testAnyChangeOfTabTakesOverFromAWaitingSlide() {
        let tabs = TabSelection(.town)
        XCTAssertEqual(tabs.going, .town)
        tabs.going = .friends  // a tap whose first page is still being drawn
        tabs.tab = .you        // a scanned code or a launch flag
        XCTAssertEqual(tabs.going, .you)
    }

    /// tab-lag 05: the pages are made early in the bar's order, skipping the one on screen and any visited.
    func testEarlyPagesComeInTheBarsOrder() {
        let tabs = TabSelection(.town)
        var made: [Tab] = []
        while let page = tabs.nextEarly() {
            made.append(page)
            tabs.visited.insert(page)
        }
        XCTAssertEqual(made, [.blockParty, .friends, .search, .you])
        XCTAssertTrue(tabs.allBuilt)

        let onSearch = TabSelection(.search)
        onSearch.visited = [.blockParty]
        XCTAssertEqual(onSearch.nextEarly(), .town, "a launch onto another tab makes Town first")
        onSearch.visited.insert(.town)
        XCTAssertEqual(onSearch.nextEarly(), .friends)
        XCTAssertFalse(onSearch.allBuilt)
    }

    /// No page is made while a tab slides or waits for its page: that would stall the slide.
    func testNoEarlyPageDuringASwitch() {
        let tabs = TabSelection(.town)
        tabs.leaving = .blockParty
        XCTAssertNil(tabs.nextEarly())
        tabs.leaving = nil
        tabs.going = .you
        XCTAssertNil(tabs.nextEarly())
        XCTAssertFalse(tabs.allBuilt, "still to make, once the switch is over")
        tabs.going = .town
        XCTAssertEqual(tabs.nextEarly(), .blockParty)
    }
}
