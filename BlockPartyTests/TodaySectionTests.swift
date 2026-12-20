//
//  TodaySectionTests.swift
//  BlockPartyTests — "Today / Sunday ›" on the Town feed (BP app town-feed 96).
//

import XCTest
@testable import BlockParty

@MainActor
final class TodaySectionTests: XCTestCase {
    /// Sunday, Dec 20 2026, 9 AM in the Town.
    private let now = Town.midnight("2026-12-20")!.addingTimeInterval(9 * 3600)

    private func card(_ id: String, day: String = "2026-12-20", time: String? = "1 PM", fits: Bool = true,
                      live: Bool = true) -> FeedCardItem {
        var card = FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        card.eventDate = day
        card.startTime = time
        card.reasonIsYours = fits
        card.liveKind = live
        return card
    }

    /// Today's, with a reason, a real happening, not over and not above: the first five in the list's order, then
    /// soonest first.
    func testPicksTodaysThatBringYouSomethingFiveAtMostSoonestFirst() {
        let cards = [
            card("late", time: "6:30 PM"), card("noon", time: "12 PM"), card("tomorrow", day: "2026-12-21"),
            card("no-reason", fits: false), card("open", live: false), card("over", time: "6 AM"),
            card("poster"), card("a", time: "2 PM"), card("b", time: "1 PM"), card("c", time: "10 AM"),
        ]
        XCTAssertEqual(TodaySection.events(cards, leaving: ["poster"], now: now).map(\.id),
                       ["c", "noon", "b", "a", "late"])
        // A sixth that fits stays out: the reader's own first five, not the soonest five.
        XCTAssertEqual(TodaySection.events(cards + [card("d", time: "9:30 AM")], leaving: ["poster"], now: now).count, 5)
        XCTAssertFalse(TodaySection.events(cards + [card("d", time: "9:30 AM")], leaving: ["poster"], now: now)
            .map(\.id).contains("d"))
        // The calendar's Fits you counts too: a new Event that shares your Interests comes with the reason "new".
        XCTAssertEqual(TodaySection.events([card("new", fits: false)], leaving: [], fits: ["new"], now: now).map(\.id), ["new"])
        // Nothing that brings you anything: no section.
        XCTAssertEqual(TodaySection.events([card("x", fits: false)], leaving: [], now: now).map(\.id), [])
    }

    /// Only the feed's reasons about you count.
    func testOnlyAReasonAboutYouFits() {
        XCTAssertEqual(TodaySection.reasons, ["friend", "follow", "interest", "learned"])
        let row = { (reason: String?) in
            TownFeedRow(event: UpcomingEvent(id: "e", title: "e", eventDate: "2026-12-20", startTime: "1 PM", location: nil,
                                             goingCount: 0, createdAt: "2026-12-19T16:00:00+00:00", rsvpd: false),
                        leavesAt: .distantFuture, reason: reason, reasonName: "x")
        }
        XCTAssertTrue(TownFeed.card(row("interest")).reasonIsYours)
        XCTAssertTrue(TownFeed.card(row("friend")).reasonIsYours)
        XCTAssertFalse(TownFeed.card(row("today")).reasonIsYours)
        XCTAssertFalse(TownFeed.card(row("popular")).reasonIsYours)
        XCTAssertFalse(TownFeed.card(row(nil)).reasonIsYours)
    }

    /// A row under the line says the time alone; a countdown or a day alone keeps its words.
    func testRowsSayTheTimeAlone() {
        let line = { (text: String, spoken: String) in TodaySection.timeAlone(FeedWhenLine(text: text, spoken: spoken)) }
        XCTAssertEqual(line("Today · 1 PM", "Today at 1 PM"), FeedWhenLine(text: "1 PM", spoken: "1 PM"))
        XCTAssertEqual(line("Tonight · 7 PM · 21+", "Tonight at 7 PM, 21+"), FeedWhenLine(text: "7 PM · 21+", spoken: "7 PM, 21+"))
        XCTAssertEqual(line("In 20 min", "Starts in 20 minutes").text, "In 20 min")
        XCTAssertEqual(line("Today", "Today").text, "Today")
        XCTAssertEqual(line("Tue, Dec 22 · 6 PM", "Tuesday, December 22 at 6 PM").text, "Tue, Dec 22 · 6 PM")
    }

    /// The section sits under the poster and Going, and its Events leave the list below.
    func testSitsUnderGoingAndLeavesTheListBelow() {
        let entries = ["a", "b", "c", "d"].map { TownFeedEntry(card: card($0), leavesAt: .distantFuture) }
        XCTAssertEqual(TownFeedItem.town(entries, eventOfTheDay: nil, going: [card("a")], today: [card("c")]).map(\.id),
                       ["going", "today", "event:b", "event:d"])
        XCTAssertEqual(TownFeedItem.town(entries, eventOfTheDay: nil, going: [], today: []).map(\.id),
                       ["event:a", "event:b", "event:c", "event:d"])
    }

    /// The page lists the calendar's day, an over one gone; nil until the calendar is read.
    func testThePageListsTodayLessWhatIsOver() {
        XCTAssertNil(TodayPage.events(nil, now: now))
        let day = EventCalendar.calendar.startOfDay(for: now)
        let events = [card("over", time: "6 AM"), card("later", time: "6 PM")].compactMap { YouCalendar.event(from: $0) }
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(TodayPage.events([day: events], now: now)?.map(\.id), ["later"])
        XCTAssertEqual(TodayPage.events([:], now: now)?.map(\.id), [])
    }
}
