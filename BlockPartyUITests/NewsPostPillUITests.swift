//
//  NewsPostPillUITests.swift
//  Block Party — a business's News post card (BP app post-card 05): the place's logo and name on its photo open the
//  place's page, and a tap on the photo beside them still opens the photos.
//

import XCTest

final class NewsPostPillUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // WELL & Company's sample post first in the Town feed, scrolled into view; its saved read brings its place's id.
        app.launchArguments = ["-open-tab", "town", "-town-samples", "-town-news-flyer", "-ui-tests",
                               "-feed-scrolled", "-feed-scrolled-y", "1150"]
        app.launch()
    }

    func testThePillOpensThePlacesPage() {
        let pill = app.buttons["WELL & Company"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 15), "no place pill on the News post card")
        // The launch jump can leave the pill under the clock's strip, which since you-tab 18's frosted band covers it
        // (or below the screen): drag it to the middle first, as a thumb would.
        let screen = app.windows.firstMatch.frame
        for _ in 0..<4 where abs(pill.frame.midY - screen.midY) > screen.height / 4 {
            let by = max(-screen.height / 2, min(screen.height / 2, screen.midY - pill.frame.midY))
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: screen.midX, dy: screen.midY - by / 2))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: by)))
        }
        pill.tap()
        XCTAssertTrue(app.buttons["Follow, WELL & Company St. Joseph"].waitForExistence(timeout: 5),
                      "a tap on the pill didn't open the place's page")
    }

    func testATapOnThePhotoStillOpensThePhotos() {
        let pill = app.buttons["WELL & Company"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 15), "no place pill on the News post card")
        // The photo itself, on the screen and still: a fixed point under the pill missed it whenever the launch jump
        // did nothing, 2 of 15 GitHub runs (post-card 06).
        let photo = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "News from WELL & Company.")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 5), "no photo on the News post card")
        let shown = onScreen(photo)
        // Its left side, halfway down what shows, clear of the pill on its top right.
        let spot = CGPoint(x: shown.minX + shown.width / 4, y: max(shown.midY, pill.frame.maxY + 40))
        XCTAssertTrue(shown.contains(spot), "the photo is off the screen: \(shown)")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: spot.x, dy: spot.y)).tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5), "a tap on the photo didn't open the photos")
    }

    /// The part of the photo the screen shows once it holds still. The launch jump to 1150 pt sometimes does nothing and
    /// leaves the card below the screen (2 to 8 of 10 runs on the Mac), so a drag brings it on, at most half a screen a
    /// time. 300 pt, so the tap halfway down what shows stays clear of the tab bar.
    private func onScreen(_ photo: XCUIElement) -> CGRect {
        let screen = app.windows.firstMatch.frame
        for _ in 0..<4 {
            let frame = stillFrame(of: photo)
            let shown = frame.intersection(screen)
            if shown.height >= 300 { return shown }
            let by = max(-screen.height / 2, min(screen.height / 2, screen.midY - frame.midY))
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: screen.midX, dy: screen.midY - by / 2))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: by)))
        }
        return stillFrame(of: photo).intersection(screen)
    }

    /// The element's frame once two reads 0.3 s apart agree, or the last read after 5 s.
    private func stillFrame(of element: XCUIElement) -> CGRect {
        var last = element.frame
        for _ in 0..<16 {
            Thread.sleep(forTimeInterval: 0.3)
            let now = element.frame
            if now == last { return now }
            last = now
        }
        return last
    }
}
