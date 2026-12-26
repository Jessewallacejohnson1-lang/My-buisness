//
//  FriendsTabTurnsUITests.swift
//  Block Party — the Friends tab turns to its Friends page while a friend request waits, and the tab bar's dot stays
//  on until that page has shown it (BP app break-it 19). A UI test because the turn is the page's own state: the
//  rule under it is `FriendsBookTests`' visit tests. The samples answer two requests and the dot always on.
//

import XCTest

final class FriendsTabTurnsUITests: XCTestCase {

    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-tests", "-skip-onboarding", "-town-samples"]
        app.launch()
        return app
    }

    func testAVisitWithARequestWaitingOpensOnTheFriendsPageAndSeesIt() {
        let app = launch()
        let waiting = app.buttons["Friends, new friend request"]
        XCTAssertTrue(waiting.waitForExistence(timeout: 20), "the samples' dot isn't on the Friends tab")
        waiting.tap()
        XCTAssertTrue(app.buttons["2 friend requests"].waitForExistence(timeout: 10), "the tab didn't turn to its Friends page")
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 10), "shown, the request still has its dot")
    }

    /// Your Profile's Find Groups asks for Groups: the tab stays there, and the request it didn't show keeps its dot.
    func testATabAskedForStaysAndLeavesTheRequestUnseen() {
        let app = launch()
        XCTAssertTrue(app.buttons["Friends, new friend request"].waitForExistence(timeout: 20))
        // The Town bar keeps a second copy off screen: the one a thumb can reach.
        let you = app.buttons.matching(identifier: "Your profile").allElementsBoundByIndex.first { $0.isHittable }
        XCTAssertNotNil(you, "no Profile button on Town")
        you?.tap()
        let groups = app.buttons["Groups"]
        XCTAssertTrue(groups.waitForExistence(timeout: 10), "your Profile didn't open")
        groups.tap()
        let find = app.buttons["Find groups"]
        XCTAssertTrue(find.waitForExistence(timeout: 10))
        find.tap()
        XCTAssertTrue(app.buttons["Start a group"].waitForExistence(timeout: 10), "Find groups didn't land on Groups")
        // Past the visit's read: still Groups, still the dot.
        XCTAssertFalse(app.buttons["2 friend requests"].waitForExistence(timeout: 3), "the tab left the page asked for")
        XCTAssertTrue(app.buttons["Friends, new friend request"].exists, "the dot cleared with the request never shown")
    }
}
