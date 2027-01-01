//
//  TownFirstVisitTests.swift
//  BlockPartyTests — Town's first-visit page (BP app intro-sheets 02): where the lit Event of the day sits on any
//  phone, when the page comes up, and the Done island waiting for it.
//

import XCTest
@testable import BlockParty

@MainActor
final class TownFirstVisitTests: XCTestCase {
    /// The smallest phone iOS 26 runs on, Jesse's iPhone 16 Pro and the largest, with their safe area tops.
    private let phones: [(size: CGSize, safeTop: CGFloat)] = [
        (CGSize(width: 375, height: 667), 20), (CGSize(width: 402, height: 874), 62), (CGSize(width: 440, height: 956), 62),
    ]

    /// The poster as Town lays it out: 16 pt in from each side, 70 pt under the safe area.
    private func event(on phone: (size: CGSize, safeTop: CGFloat), height: CGFloat) -> CGRect {
        CGRect(x: 16, y: phone.safeTop + 70, width: phone.size.width - 32, height: height)
    }

    func testTheWholeEventStaysBrightAndClearOfTheLineOnEveryPhone() throws {
        for phone in phones {
            // A short Event, the photo poster (370 x 470 at 402 pt wide) and a tall flyer.
            for height: CGFloat in [200, (phone.size.width - 32) * 470 / 370, 760] {
                let event = event(on: phone, height: height)
                let layout = try XCTUnwrap(FirstVisitLayout(event: event, screen: phone.size, safeTop: phone.safeTop),
                                           "\(phone.size) \(height)")
                XCTAssertEqual(layout.lit.minY, event.minY + 18, "its top moves down 18 pt")
                XCTAssertLessThanOrEqual(layout.scale, 0.92)
                XCTAssertEqual(layout.lit.midX, event.midX, accuracy: 0.01, "pushed in about its top middle")
                XCTAssertEqual(layout.lit.width, event.width * layout.scale, accuracy: 0.01)
                XCTAssertEqual(layout.lit.height, event.height * layout.scale, accuracy: 0.01, "never cut")
                XCTAssertEqual(layout.wordsTop, phone.size.height - 166, "the line, with its two lines")
                XCTAssertLessThanOrEqual(layout.lit.maxY, layout.wordsTop - 24 + 0.01, "24 pt or more above the line")
                XCTAssertGreaterThanOrEqual(layout.lit.minY - FirstVisitLayout.titleUp, phone.safeTop, "the title clears the clock")
                XCTAssertGreaterThanOrEqual(layout.lit.minX, 16)
            }
        }
    }

    /// "makesure it will work no matter the size and not bug out" (Jesse, round 4): the arrow runs from under the title to
    /// the Event's chip, and the yellow lines stay on the phone and clear of the words.
    func testTheArrowAndTheYellowLinesStayOnScreenOnEveryPhone() throws {
        for phone in phones {
            for height: CGFloat in [200, (phone.size.width - 32) * 470 / 370, 760] {
                let layout = try XCTUnwrap(FirstVisitLayout(event: event(on: phone, height: height), screen: phone.size,
                                                            safeTop: phone.safeTop))
                let arrow = layout.arrow.boundingRect
                XCTAssertGreaterThan(arrow.minY, layout.lit.minY - FirstVisitLayout.titleUp + 21, "under the title")
                // Its tip: 29 pt down the Event, the chip's middle, and its head 5 pt under that.
                XCTAssertLessThanOrEqual(arrow.maxY, layout.lit.minY + 29 * layout.scale + 5.01, "it ends at the chip")
                XCTAssertGreaterThan(arrow.minX, layout.lit.minX, "\(phone.size) \(height)")
                let sparks = layout.sparks.boundingRect
                XCTAssertGreaterThanOrEqual(sparks.minX, 0, "\(phone.size) \(height)")
                XCTAssertLessThanOrEqual(sparks.maxX, phone.size.width, "\(phone.size) \(height)")
                XCTAssertGreaterThanOrEqual(sparks.minY, phone.safeTop, "\(phone.size) \(height)")
                XCTAssertLessThan(sparks.maxY, layout.wordsTop, "\(phone.size) \(height)")
            }
        }
    }

    func testAnEventThatFitsIsPushedInByEightPercent() throws {
        let phone = phones[1]
        let layout = try XCTUnwrap(FirstVisitLayout(event: event(on: phone, height: 470), screen: phone.size, safeTop: 62))
        XCTAssertEqual(layout.scale, 0.92)
        XCTAssertEqual(layout.lit, CGRect(x: 201 - 185 * 0.92, y: 150, width: 370 * 0.92, height: 470 * 0.92))
    }

    func testBiggerWordsLiftTheLineAndTheEventStaysClearOfIt() throws {
        let phone = phones[0]
        let event = event(on: phone, height: 470)
        let two = try XCTUnwrap(FirstVisitLayout(event: event, screen: phone.size, safeTop: 20))
        let four = try XCTUnwrap(FirstVisitLayout(event: event, screen: phone.size, safeTop: 20, words: 104))
        XCTAssertEqual(four.wordsTop, two.wordsTop - 62)
        XCTAssertLessThan(four.scale, two.scale)
        XCTAssertLessThanOrEqual(four.lit.maxY, four.wordsTop - 24 + 0.01)
    }

    func testNothingShowsWithTownOffItsTopOrAnEventTooTallToRead() {
        let phone = phones[1]
        XCTAssertNil(FirstVisitLayout(event: CGRect(x: 16, y: 80, width: 370, height: 470), screen: phone.size, safeTop: 62),
                     "scrolled: the title would sit under the clock")
        XCTAssertNil(FirstVisitLayout(event: event(on: phones[0], height: 1400), screen: phones[0].size, safeTop: 20),
                     "under 40% of its size nobody reads it")
        XCTAssertNil(FirstVisitLayout(event: .zero, screen: phone.size, safeTop: 62))
    }

    // MARK: - When it comes up

    private let layout: (CGRect) -> FirstVisitLayout? = {
        FirstVisitLayout(event: $0, screen: CGSize(width: 402, height: 874), safeTop: 62)
    }

    func testItComesUpOnceTheEventHoldsStillOnTown() async {
        let visit = TownFirstVisit()
        visit.saw(CGRect(x: 16, y: 132, width: 370, height: 470))
        visit.picture(in: true)
        let up = await visit.watch(for: .seconds(2), still: .milliseconds(50), ready: { true }, layout: layout)
        XCTAssertTrue(up)
        XCTAssertEqual(visit.layout?.scale, 0.92)
        visit.saw(CGRect(x: 16, y: 150, width: 340, height: 432))
        XCTAssertEqual(visit.layout?.lit.minY, 150, "its own push never moves it again")
    }

    func testItGivesUpWithNoEventOfTheDayOrTownNotOnScreen() async {
        let none = TownFirstVisit()
        let seen = await none.watch(for: .milliseconds(300), still: .milliseconds(50), ready: { true }, layout: layout)
        XCTAssertFalse(seen, "no Event of the day in this feed")
        XCTAssertNil(none.layout)

        let covered = TownFirstVisit()
        covered.saw(CGRect(x: 16, y: 132, width: 370, height: 470))
        covered.picture(in: true)
        let up = await covered.watch(for: .milliseconds(300), still: .milliseconds(50), ready: { false }, layout: layout)
        XCTAssertFalse(up, "a page or another tab is over Town")
    }

    /// The reviewer saw it light an empty poster while its flyer loaded: it waits for the picture, then holds still.
    func testItWaitsForThePostersPicture() async {
        let visit = TownFirstVisit()
        visit.saw(CGRect(x: 16, y: 132, width: 370, height: 470))
        let loading = await visit.watch(for: .milliseconds(300), still: .milliseconds(50), ready: { true }, layout: layout)
        XCTAssertFalse(loading, "the picture is still loading")
        XCTAssertNil(visit.layout)

        let late = TownFirstVisit()
        late.saw(CGRect(x: 16, y: 132, width: 370, height: 470))
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            late.picture(in: true)
        }
        let up = await late.watch(for: .seconds(2), still: .milliseconds(50), ready: { true }, layout: layout)
        XCTAssertTrue(up, "the picture came in")
    }

    func testClosingStopsThePosterReporting() async {
        let visit = TownFirstVisit()
        visit.saw(CGRect(x: 16, y: 132, width: 370, height: 470))
        visit.picture(in: true)
        _ = await visit.watch(for: .seconds(2), still: .milliseconds(50), ready: { true }, layout: layout)
        visit.close()
        XCTAssertNil(visit.layout)
        XCTAssertFalse(visit.watching)
    }

    // MARK: - The Done island waits for it

    private func store() -> OnboardingStore {
        let defaults = UserDefaults(suiteName: "TownFirstVisitTests")!
        defaults.removePersistentDomain(forName: "TownFirstVisitTests")
        return OnboardingStore(defaults: defaults)
    }

    func testAFinishOwesTheFirstVisitAndTheWelcomeDropsAfterIt() {
        let store = store()
        XCTAssertFalse(store.firstVisitOwed, "an account from before, or a log in: no page")
        store.finish()
        XCTAssertTrue(store.firstVisitOwed)
        XCTAssertTrue(store.welcomeOwed, "the hello pill holds too")
        XCTAssertFalse(store.welcoming, "the Done island waits for Got it")
        store.setupClosed()
        XCTAssertFalse(store.welcoming, "no setup was owed: its close changes nothing")
        store.firstVisitSeen()
        XCTAssertFalse(store.firstVisitOwed)
        XCTAssertTrue(store.welcoming, "Got it: the welcome drops")
        XCTAssertFalse(store.welcomeOwed)
        store.welcoming = false
        store.firstVisitSeen()
        XCTAssertFalse(store.welcoming, "only once")
    }

    func testSignedOutNoPageIsLeftOverForTheNextAccount() {
        let store = store()
        store.finish()
        store.reset()
        XCTAssertFalse(store.firstVisitOwed)
        XCTAssertFalse(store.welcomeOwed)
    }
}
