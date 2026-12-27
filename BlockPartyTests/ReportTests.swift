//
//  ReportTests.swift
//  BlockPartyTests — one Report for a chat message, a comment, a person and a Town card (`Reporter`, BP app
//  codebase-health-5 09), against a fake send: one tap sends once, a second tap while it's on its way does nothing,
//  a send that goes thanks, and one that doesn't says so and keeps its reason.
//

import XCTest
@testable import BlockParty

@MainActor
final class ReportTests: XCTestCase {

    private struct Offline: Error {}

    /// Counts its sends, holds each until `release`, and fails when told to.
    @MainActor
    private final class FakeSend {
        var sent: [ReportReason] = []
        var fails = false
        private var waiting: CheckedContinuation<Void, Never>?

        func send(_ reason: ReportReason) async throws {
            sent.append(reason)
            await withCheckedContinuation { waiting = $0 }
            if fails { throw Offline() }
        }

        func release() {
            waiting?.resume()
            waiting = nil
        }
    }

    private let dale = Neighbor(userId: "dale", displayName: "Dale Moore", avatarUrl: nil, since: nil,
                                relation: .stranger, mutualFriends: 0)

    /// Lets the first send reach the fake and park there.
    private func settle() async {
        for _ in 0..<5 { await Task.yield() }
    }

    func testOneTapSendsOnceAndASecondTapWhileSendingDoesNothing() async {
        let fake = FakeSend(), reporter = Reporter()
        let ask = ReportAsk(writer: dale) { try await fake.send($0) }
        let first = Task { await reporter.send(ask, .scam) }
        await settle()
        XCTAssertTrue(reporter.sending)
        let second = await reporter.send(ask, .bullying)
        XCTAssertFalse(second, "a second tap while the first is on its way sends nothing")
        fake.release()
        let went = await first.value
        XCTAssertTrue(went)
        XCTAssertEqual(fake.sent, [.scam], "one tap, one send")
        XCTAssertFalse(reporter.sending)
    }

    func testASendThatGoesThanksWithBlockForTheWriter() async {
        let fake = FakeSend(), reporter = Reporter()
        let ask = ReportAsk(writer: dale) { try await fake.send($0) }
        let sent = Task { await reporter.send(ask, .scam) }
        await settle()
        fake.release()
        _ = await sent.value
        XCTAssertEqual(reporter.thanks?.writer, dale)
        XCTAssertEqual(reporter.thanks?.line, "Nobody is told you reported it.")
        XCTAssertNil(reporter.failed)
    }

    func testAPersonReportedThanksForThemAndAnEventCardHasNoBlock() async {
        let reporter = Reporter()
        await reporter.send(.person(dale) { _ in }, .bullying)
        XCTAssertEqual(reporter.thanks?.line, "Nobody is told you reported them.")
        XCTAssertEqual(reporter.thanks?.writer, dale)
        await reporter.send(ReportAsk { _ in }, .scam)
        XCTAssertNil(reporter.thanks?.writer, "an Event's card: nobody to block")
    }

    func testASendThatFailsSaysSoAndKeepsTheReason() async {
        let fake = FakeSend(), reporter = Reporter()
        fake.fails = true
        let ask = ReportAsk(writer: dale) { try await fake.send($0) }
        let sent = Task { await reporter.send(ask, .violence) }
        await settle()
        fake.release()
        let went = await sent.value
        XCTAssertFalse(went)
        XCTAssertNil(reporter.thanks, "no thanks for a report that didn't go")
        XCTAssertEqual(reporter.failed?.reason, .violence)
        XCTAssertEqual(reporter.failed?.ask.id, ask.id)
        XCTAssertFalse(reporter.sending, "the next tap can send again")
    }

    func testASheetThatClosesThanksOnTheScreenUnderIt() async {
        let below = Reporter(), sheet = Reporter()
        sheet.thanksBelow = below
        await sheet.send(ReportAsk(writer: dale) { _ in }, .scam)
        XCTAssertNil(sheet.thanks)
        XCTAssertEqual(below.thanks?.writer, dale)
    }

    /// break-it 60: a neighbour's own Event gives the thanks a Block, as their post does; a Place's, an Organizer page's,
    /// a found one and your own give none.
    func testAnEventsWriterIsTheNeighbourWhoPostedItAsThemself() {
        func card(_ type: FollowTargetType?, _ id: String = "Dale", found: Bool = false) -> FeedCardItem {
            var card = FeedCardItem(id: "e", title: "Yard sale", dateChip: "", metaLine: "", image: .fallback,
                                    recurrence: nil, goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false,
                                    isJoined: false)
            card.host = type.map { FollowRow(targetType: $0, targetId: id, name: "Dale Moore", kind: nil, picture: nil,
                                             pictureKind: nil) }
            card.found = found
            return card
        }
        let writer = card(.profile).writer(me: "me")
        XCTAssertEqual(writer?.userId, "Dale")
        XCTAssertEqual(writer?.firstName, "Dale")
        XCTAssertNil(card(.place, "entry-1").writer(me: "me"), "a Place's Event")
        XCTAssertNil(card(.page, "page-1").writer(me: "me"), "an Organizer page's Event")
        XCTAssertNil(card(.board, "board-1").writer(me: "me"), "a Group's Event")
        XCTAssertNil(card(.place, "entry-1", found: true).writer(me: "me"), "a found Event")
        XCTAssertNil(card(nil).writer(me: "me"), "no host")
        XCTAssertNil(card(.profile, "ME").writer(me: "me"), "your own Event")
    }
}
