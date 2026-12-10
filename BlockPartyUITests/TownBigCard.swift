//
//  TownBigCard.swift
//  Block Party — the UI tests' way to the Town feed's first big photo card. Since BP app town-feed 87 most
//  Events are small cards and the Going section sits under the poster, so the first big card starts below the
//  screen: slow drags, with no fling, bring its top into the screen's upper half.
//

import XCTest

extension XCUIApplication {
    /// The first big Town card's link, its top between a tenth of the way down and the screen's middle. Each
    /// look at the screen is a UI query, and a busy app can time one out (FLAKY.md 2026-12-09), so it drags half a
    /// screen at a time, slowly, and looks once per drag; a drag that carries the card up under the top bar is
    /// undone by a short drag back.
    func firstBigTownCard(file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let link = buttons["event-card-link"].firstMatch
        // The feed's first cards, before any drag; the big card itself is built only once it nears the screen.
        _ = buttons["small-event-card"].firstMatch.waitForExistence(timeout: 10)
        func drag(from: CGFloat, to: CGFloat) {
            coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
                .press(forDuration: 0.05, thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        for _ in 0..<12 {
            if link.exists {
                let top = link.frame.minY / frame.height
                if top < 0.1 { drag(from: 0.4, to: 0.65); continue }
                if top <= 0.5 { break }
                drag(from: 0.8, to: 0.8 - (top - 0.3)); continue
            }
            drag(from: 0.8, to: 0.3)
        }
        XCTAssertTrue(link.exists, "no big event card on Town", file: file, line: line)
        return link
    }
}

/// A small Town card opens its Event page on a tap, and a sideways drag across it (an edge swipe back) opens
/// nothing (BP app town-feed 87: the first build opened the page when the drag lifted inside the row).
final class SmallTownCardTests: XCTestCase {
    func testASidewaysDragAcrossASmallCardOpensNothingAndATapOpensIt() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-ui-tests", "-daily-samples", "-daily-hour", "12"]
        app.launch()
        let card = app.descendants(matching: .any)["small-event-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "no small card on Town")
        let row = card.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 2, dy: row.screenPoint.y))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0))
                .withOffset(CGVector(dx: 0, dy: row.screenPoint.y)))
        XCTAssertFalse(app.buttons["Back"].waitForExistence(timeout: 2), "a sideways drag across a small card opened its page")
        card.tap()
        XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 15), "a tap on a small card did not open its page")
    }
}
