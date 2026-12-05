//
//  AtNamesUITests.swift
//  Block Party — typing `@` in New post (BP app docs/plans/town-feed, ticket 60): the row of names comes up as you
//  type, from the `@` to the cursor, and a pick writes "@Name " in the words with the cursor after it. Typed for
//  real, since AXe can't type on BP Build. The sample friends (`-town-samples`) are the names; Dale Brunner is one.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class AtNamesUITests: XCTestCase {
    func testTypingAtShowsTheRowAndAPickWritesTheName() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-town-samples", "-ui-tests", "-new-post"]
        app.launch()

        let words = app.descendants(matching: .any)["new-post-words"]
        XCTAssertTrue(words.waitForExistence(timeout: 10), "no New post")
        words.tap()
        // The name a key at a time, as a thumb types it: typed in one burst, faster than the field's redraws, the
        // cursor slipped back a letter in about 3 of 120 runs ("@dla", BP app backlog 20).
        words.typeText("Pint night with @")
        "dal".forEach { words.typeText(String($0)) }
        let dale = app.buttons["Dale Brunner"]
        XCTAssertTrue(dale.waitForExistence(timeout: 5), "typing @dal showed no row")
        dale.tap()
        XCTAssertEqual(words.value as? String, "Pint night with @Dale Brunner ")
        XCTAssertFalse(app.buttons["Dale Brunner"].waitForExistence(timeout: 1), "the row stays after a pick")

        // The cursor sits after the name: what's typed next follows it.
        words.typeText("and ")
        words.typeText("@")
        XCTAssertTrue(app.buttons["Dale Brunner"].waitForExistence(timeout: 5), "an @ alone offers everyone")
        "zzz".forEach { words.typeText(String($0)) }
        XCTAssertFalse(app.buttons["Dale Brunner"].waitForExistence(timeout: 1), "no match: the row goes")
        XCTAssertEqual(words.value as? String, "Pint night with @Dale Brunner and @zzz")
    }
}
