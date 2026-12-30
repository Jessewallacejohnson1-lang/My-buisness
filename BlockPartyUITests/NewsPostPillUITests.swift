//
//  NewsPostPillUITests.swift
//  Block Party — a business's News post card (BP app post-card 05): the place's logo and name on its photo open the
//  place's page, and a tap on the photo beside them still opens the photos. The day and where it was posted, under its
//  words, opens the post (post-card 11), and a web address in the words opens (post-card 13).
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

    /// The day and where it was posted, under the words, opens that post (post-card 11): the simulator has no Instagram,
    /// so it comes up in the in-app browser.
    func testTheLineUnderTheWordsOpensThePost() {
        // By what VoiceOver reads: the card's own id covers every button in it.
        let line = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Posted ")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 15), "the posted line is no button on the News post card")
        // Clear of the clock's band and the tab bar before the tap, as the pill above.
        let screen = app.windows.firstMatch.frame
        for _ in 0..<4 where abs(stillFrame(of: line).midY - screen.midY) > screen.height / 4 {
            let by = max(-screen.height / 2, min(screen.height / 2, screen.midY - line.frame.midY))
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: screen.midX, dy: screen.midY - by / 2))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: by)))
        }
        line.tap()
        // Apple's in-app browser names its address "URL"; the sample post is WELL & Company's on Facebook.
        let address = app.descendants(matching: .any).matching(identifier: "URL").firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 10), "a tap on the posted line didn't open the post")
        let asked = address.value as? String ?? ""
        XCTAssertTrue(asked.contains("facebook.com"), "the browser was asked for \(asked), not the post's link")
    }

    /// A web address in the words opens in the in-app browser (post-card 13), and the words stay open after Done: the tap
    /// on the address never also folds them.
    func testAWebAddressInTheWordsOpens() {
        let more = app.buttons["More"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no … more on the News post card")
        bringToMiddle(more)
        more.tap()
        // The sample post ends in "Learn more: https://example.com/holiday".
        let address = app.links.matching(NSPredicate(format: "label CONTAINS %@", "example.com")).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5), "the web address in the words is no link")
        bringToMiddle(address)
        address.tap()
        let url = app.descendants(matching: .any).matching(identifier: "URL").firstMatch
        XCTAssertTrue(url.waitForExistence(timeout: 10), "a tap on the web address didn't open it")
        let asked = url.value as? String ?? ""
        XCTAssertTrue(asked.contains("example.com"), "the browser was asked for \(asked), not the address")
        // Apple's browser names its close button Done, or Close since its round X (iOS 26).
        let close = app.buttons.matching(NSPredicate(format: "label IN %@ OR identifier IN %@", ["Done", "Close"],
                                                     ["Done", "Close"])).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5), "the browser has no close button: \(app.buttons.debugDescription)")
        // The browser's X belongs to Apple's browser process, so the element's own tap lands nowhere: tap its spot, again
        // if the first came while the browser still slid up.
        for _ in 0..<3 where url.exists {
            Thread.sleep(forTimeInterval: 1)
            close.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = url.waitForNonExistence(timeout: 3)
        }
        XCTAssertFalse(url.exists, "the browser didn't close")
        XCTAssertTrue(address.waitForExistence(timeout: 5), "the words folded when the address was tapped")
        XCTAssertFalse(app.buttons["More"].firstMatch.exists, "the words folded when the address was tapped")
    }

    /// Drags the screen till the element sits in its middle half, clear of the clock's band and the tab bar.
    private func bringToMiddle(_ element: XCUIElement) {
        let screen = app.windows.firstMatch.frame
        for _ in 0..<4 where abs(stillFrame(of: element).midY - screen.midY) > screen.height / 4 {
            let by = max(-screen.height / 2, min(screen.height / 2, screen.midY - element.frame.midY))
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: screen.midX, dy: screen.midY - by / 2))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: by)))
        }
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
