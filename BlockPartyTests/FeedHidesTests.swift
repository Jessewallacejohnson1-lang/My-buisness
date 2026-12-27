//
//  FeedHidesTests.swift
//  What you take out of the Town feed (`FeedHides`): Not interested, Mute and Report (tickets 21
//  and 22), their Undo, and the Muted list. That the list leaves hidden cards out is `TownFeed`'s,
//  tested in TownFeedEventsTests.
//

import XCTest
@testable import BlockParty

/// Keeps every choice it's told, answers a Mute with its host, and fails when told to.
@MainActor
final class FeedChooser {
    var told: [FeedChoice] = []
    var error: Error?
    var muted: [MutedHost] = []
    var delay: Duration?
    func choose(_ choice: FeedChoice) async throws -> String? {
        if let delay { try await Task.sleep(for: delay) }
        if let error { throw error }
        told.append(choice)
        if case .mute = choice { return "parks-key" }
        return nil
    }
}

@MainActor
final class FeedHidesTests: XCTestCase {

    private func newHides(_ chooser: FeedChooser) -> FeedHides {
        FeedHides(choose: chooser.choose, readMuted: { chooser.muted }, deletePost: { _ in })
    }

    /// Of cards a and b from Parks and c from the City, those not hidden.
    private func left(_ hides: FeedHides) -> [String] {
        [("a", "Parks"), ("b", "Parks"), ("c", "City of St. Joseph")]
            .filter { !hides.isHidden(id: $0.0, host: $0.1) }.map(\.0)
    }

    /// A blocked neighbor's posts leave the feed at once, and it reads again though a read from before the block is
    /// still out, whose answer is dropped (BP app backlog 145).
    func testABlockTakesTheirPostsOutAndReadsAgain() async {
        func post(_ id: String, by who: String) -> TownFeedEntry {
            TownFeedEntry(item: .post(TownPost(id: id, poster: .init(id: who, name: who), words: id, posted: .now,
                                               leavesAt: .distantFuture)), leavesAt: .distantFuture)
        }
        let (sams, marys) = (post("p1", by: "sam"), post("p2", by: "mary"))
        var reads = 0
        var early: CheckedContinuation<Void, Never>?
        let feed = TownFeed(read: {
            reads += 1
            if reads == 2 { await withCheckedContinuation { early = $0 } }
            return reads < 3 ? [sams, marys] : [marys]
        })
        await feed.refresh()
        XCTAssertEqual(feed.shown.map(\.id), ["p1", "p2"])
        let before = Task { await feed.refresh() }
        while early == nil { await Task.yield() }
        await feed.blockChanged("sam", true)
        XCTAssertEqual(reads, 3, "its own read, not the one already out")
        XCTAssertEqual(feed.shown.map(\.id), ["p2"])
        early?.resume()
        await before.value
        XCTAssertEqual(feed.shown.map(\.id), ["p2"])
        await feed.blockChanged("sam", false)
        XCTAssertFalse(feed.hides.isHidden(TownPost(id: "p1", poster: .init(id: "sam", name: "sam"), words: "", posted: .now,
                                                    leavesAt: .distantFuture)))
    }

    /// Their Friends Event, which the read after the block no longer has, goes though Town is scrolled down; a card
    /// called off the same moment keeps its place (BP app backlog 145).
    func testABlockTakesTheirFriendsEventOutWhileScrolledDown() async {
        func event(_ id: String, by who: String) -> TownFeedEntry {
            var card = FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                    goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
            card.host = FollowRow(targetType: .profile, targetId: who, name: who, kind: nil, picture: nil, pictureKind: nil)
            return TownFeedEntry(card: card, leavesAt: .distantFuture)
        }
        var list = [event("e1", by: "sam"), event("e2", by: "mary"), event("e3", by: "ann")]
        let feed = TownFeed(read: { list })
        await feed.refresh()
        feed.uncover()
        feed.scrolled(to: 640, at: .now)
        XCTAssertTrue(feed.holding)
        list = [event("e3", by: "ann")]
        await feed.blockChanged("sam", true)
        XCTAssertEqual(feed.entries?.map(\.id), ["e2", "e3"])
    }

    func testNotInterestedFoldsTheCardToItsUndoLineThenItGoesAndIsSent() async {
        let chooser = FeedChooser()
        let hides = newHides(chooser)
        await hides.hide(id: "a", host: "Parks", mute: false)
        XCTAssertEqual(chooser.told, [.notInterested("a")], "sent straight away")
        XCTAssertEqual(hides.undo, FeedHide(id: "a", hostName: "Parks", mute: false))
        XCTAssertEqual(left(hides), ["a", "b", "c"], "a stays in, drawn as its Undo line")
        hides.undoEnded("a")
        XCTAssertNil(hides.undo)
        XCTAssertEqual(left(hides), ["b", "c"])
    }

    func testUndoBringsTheCardBackAndTakesTheChoiceBack() async {
        let chooser = FeedChooser()
        let hides = newHides(chooser)
        await hides.hide(id: "a", host: "Parks", mute: false)
        await hides.undoHide()
        await hides.hide(id: "b", host: "Parks", mute: true)
        await hides.undoHide()
        XCTAssertEqual(chooser.told, [.notInterested("a"), .undoNotInterested("a"), .mute("b"), .unmute("parks-key")])
        XCTAssertNil(hides.undo)
        XCTAssertEqual(left(hides), ["a", "b", "c"])
    }

    /// A hide tells the Event calendar as it is tapped, and again once it reaches the server or fails, so the calendar
    /// reads again (BP app backlog 20).
    func testEachChoiceThatLandsTellsTheCalendar() async {
        let chooser = FeedChooser()
        let hides = newHides(chooser)
        var landed = 0, hid: [FeedHide] = []
        hides.landed = { landed += 1 }
        hides.hid = { hid.append($0) }
        await hides.hide(id: "a", host: "Parks", mute: false)
        XCTAssertEqual(hid, [FeedHide(id: "a", hostName: "Parks", mute: false)], "out at once")
        XCTAssertEqual(landed, 1, "Not interested")
        await hides.undoHide()
        XCTAssertEqual(landed, 2, "its Undo")
        chooser.error = URLError(.notConnectedToInternet)
        await hides.hide(id: "b", host: "Parks", mute: true)
        XCTAssertEqual(landed, 3, "a Mute that didn't go through reads again, so its Events come back")
    }

    // MARK: Report (ticket 22)

    func testReportSendsTheReasonThenTheCardFoldsAndUndoLiftsOnlyTheHide() async throws {
        let chooser = FeedChooser()
        let hides = newHides(chooser)
        try await hides.report(id: "a", .scam)
        XCTAssertEqual(chooser.told, [.report("a", .scam)])
        XCTAssertEqual(left(hides), ["a", "b", "c"], "nothing moves while the sheet is open")
        hides.hideReported(id: "a", host: "Parks")
        XCTAssertEqual(hides.undo, FeedHide(id: "a", hostName: "Parks", mute: false))
        await hides.undoHide()
        XCTAssertEqual(chooser.told, [.report("a", .scam), .undoNotInterested("a")], "the report stays sent")
        XCTAssertEqual(left(hides), ["a", "b", "c"])
    }

    /// Backlog 26: Wrong info's note goes with the report, as the neighbour typed it (the API trims it).
    func testAWrongInfoNoteGoesWithTheReport() async throws {
        let chooser = FeedChooser()
        let hides = newHides(chooser)
        try await hides.report(id: "a", .wrongInfo, note: "Starts at 6 now")
        XCTAssertEqual(chooser.told, [.report("a", .wrongInfo, note: "Starts at 6 now")])
        XCTAssertEqual(left(hides), ["a", "b", "c"], "Wrong info never hides the card")
    }

    /// Backlog 26: a note is trimmed and cut to 150 letters; one with nothing in it is no note.
    func testAReportNoteIsTrimmedCutAndDroppedWhenEmpty() {
        XCTAssertEqual(ReportNote.clean("  Starts at 6 now \n"), "Starts at 6 now")
        XCTAssertEqual(ReportNote.clean(String(repeating: "x", count: 200)), String(repeating: "x", count: 150))
        XCTAssertEqual(ReportNote.clean(String(repeating: "x", count: 149) + "  y"), String(repeating: "x", count: 149))
        XCTAssertNil(ReportNote.clean("   \n "))
        XCTAssertNil(ReportNote.clean(""))
    }

    func testAReportThatFailsThrowsAndHidesNothing() async {
        let chooser = FeedChooser()
        chooser.error = URLError(.notConnectedToInternet)
        let hides = newHides(chooser)
        do {
            try await hides.report(id: "a", .nudity)
            XCTFail("the sheet must hear it failed")
        } catch {}
        XCTAssertEqual(left(hides), ["a", "b", "c"])
        XCTAssertNil(hides.undo)
    }

    func testWrongPhotoOnlyWithASavedPhotoWrongInfoOnlyOnAFoundEventAndNeitherHides() {
        XCTAssertEqual(ReportReason.offered(photo: false, found: false).map(\.label),
                       ["Scam, fraud or spam", "Bullying or unwanted contact", "Violence, hate or exploitation",
                        "Nudity or sexual activity", "Selling or promoting restricted items",
                        "Suicide, self-injury or eating disorders"])
        XCTAssertEqual(ReportReason.offered(photo: true, found: true).prefix(2), [.wrongPhoto, .wrongInfo])
        XCTAssertEqual(ReportReason.allCases.filter { !$0.hides }, [.wrongPhoto, .wrongInfo])
    }

    // MARK: A slow or failing network

    /// A slow network: Undo tapped while the Mute is still on its way waits for it, so the server
    /// gets the Mute first and Undo knows which host to unmute.
    func testUndoWaitsForTheChoiceStillOnItsWay() async {
        let chooser = FeedChooser()
        let hides = newHides(chooser)
        chooser.delay = .milliseconds(200)
        let hiding = Task { await hides.hide(id: "a", host: "Parks", mute: true) }
        while hides.undo == nil { await Task.yield() }
        await hides.undoHide()
        await hiding.value
        XCTAssertEqual(chooser.told, [.mute("a"), .unmute("parks-key")])
        XCTAssertEqual(left(hides), ["a", "b", "c"])
    }

    func testAChoiceThatDoesntGoThroughBringsTheCardBack() async {
        let chooser = FeedChooser()
        chooser.error = URLError(.notConnectedToInternet)
        let hides = newHides(chooser)
        await hides.hide(id: "a", host: "Parks", mute: true)
        XCTAssertNil(hides.undo)
        XCTAssertEqual(left(hides), ["a", "b", "c"])
    }

    func testAFailedUnmuteKeepsTheRowAndCountsAFailure() async {
        let chooser = FeedChooser()
        chooser.muted = [MutedHost(host: "parks-key", name: "Parks")]
        let hides = newHides(chooser)
        await hides.refreshMuted()
        chooser.error = URLError(.notConnectedToInternet)
        let went = await hides.unmute(chooser.muted[0])
        XCTAssertFalse(went, "the feed doesn't read the host back")
        XCTAssertEqual(hides.muted, chooser.muted)
        XCTAssertEqual(hides.unmuteFailures["parks-key"], 1)
    }
}
