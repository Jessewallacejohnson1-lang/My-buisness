//
//  DailyPageTests.swift
//  BlockPartyTests — the Event of the day, Friends are going, and the phone's tilt that Search's logo shine reads.
//

import UIKit
import XCTest
@testable import BlockParty

final class DailyPageTests: XCTestCase {
    /// The lean is measured from the way the phone is held, stops at a full lean, and the
    /// rest creeps toward the hand so a new grip reads as level again.
    func testTiltLeansFromTheRestAndTheRestFollows() {
        var rest = (x: 0.0, z: -0.5)
        let lean = PhoneTilt.lean(gravity: (x: 0.6, z: -0.65), rest: &rest)
        XCTAssertEqual(lean.x, 1, accuracy: 0.001, "a lean past the range stops at a full lean")
        XCTAssertEqual(lean.y, -0.5, accuracy: 0.001)
        XCTAssertGreaterThan(rest.x, 0)
        XCTAssertLessThan(rest.x, 0.6)

        for _ in 0..<600 { _ = PhoneTilt.lean(gravity: (x: 0.6, z: -0.65), rest: &rest) }
        let settled = PhoneTilt.lean(gravity: (x: 0.6, z: -0.65), rest: &rest)
        XCTAssertEqual(settled.x, 0, accuracy: 0.01, "held still for 10 s, the grip reads as level")
    }

    #if DEBUG
    // MARK: Event of the day

    /// 2026-10-01 in St. Joseph; the samples sit at 8–12, 16–17 and 19–21 Town time.
    private let day = Date(timeIntervalSince1970: 1_790_857_800)

    private func town(_ hour: Double) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Town.timeZone
        return calendar.startOfDay(for: day).addingTimeInterval(hour * 3600)
    }

    /// Soonest first, three at most; one that has ended gives its spot to the next, and
    /// with none left nothing shows, so the section goes.
    @MainActor
    func testEventOfTheDayKeepsWhatIsStillOnSoonestFirst() {
        let samples = DailyEvent.samples(on: day)
        let morning = DailyEvent.showing(samples.reversed(), now: town(7), limit: 3)
        XCTAssertEqual(morning.map(\.item.title), ["Farmers Market", "Abbey organ recital", "Music in Millstream Park"])
        XCTAssertEqual(DailyEvent.showing(samples, now: town(12), limit: 3).first?.item.title, "Abbey organ recital")
        XCTAssertEqual(DailyEvent.showing(samples, now: town(20), limit: 3).map(\.item.title), ["Music in Millstream Park"])
        XCTAssertTrue(DailyEvent.showing(samples, now: town(21), limit: 3).isEmpty)

        var four = samples
        four.append(samples[0])
        four[3].starts = town(22)
        four[3].ends = town(23)
        XCTAssertEqual(DailyEvent.showing(four, now: town(7), limit: 3).count, 3)
    }

    /// The pill says how soon, then "Now" once it has started.
    @MainActor
    func testEventOfTheDayPillSaysHowSoon() {
        let recital = DailyEvent.samples(on: day)[1]
        XCTAssertEqual(recital.startsLabel(now: town(14)), "In 2 hours")
        XCTAssertEqual(recital.startsLabel(now: town(16.25)), "Now")
    }

    #endif

    /// One row as `get_event_of_the_day` sends it (the Town feed's row: its card and the feed's own), read by
    /// the feed's decoder.
    private func eventOfTheDayRow(start: String?, allDay: Bool = false, endAt: String? = nil,
                                  leaves: String, picture: [String: Any]? = nil,
                                  game: [String: Any]? = nil, liveKind: Bool? = nil) throws -> TownFeedRow {
        let id = "11111111-2222-3333-4444-555555555555"
        var card: [String: Any] = [
            "id": id, "title": "Sartell Boys Soccer vs ROCORI",
            "event_date": "2026-10-20", "start_time": start ?? NSNull(), "location": "Sartell High School",
            "image_url": NSNull(), "category": "watch_sports", "club_name": NSNull(),
            "source_name": "Sartell High School", "end_at": endAt ?? NSNull(), "all_day": allDay,
            "created_at": "2026-10-01T12:00:00+00:00", "going_count": 2, "going": true]
        card["place_picture"] = picture
        card["game"] = game
        card["live_kind"] = liveKind
        let json: [String: Any] = ["id": id, "recurrence": NSNull(), "leaves_at": leaves, "card": card]
        let rows = try CommunityAPI.townFeedRows(from: JSONSerialization.data(withJSONObject: [json]))
        return try XCTUnwrap(rows.first)
    }

    /// Today's poster takes only a pick with a photo of the Event (BP app town-feed 40). One with
    /// just its place's cover or logo, or nothing, is passed over; another day's read keeps it.
    func testTodaysPosterPassesOverAPickWithNoPhotoOfTheEvent() throws {
        let pictures: [[String: Any]?] = [["url": "https://x/hall.webp", "kind": "photo", "cover": true],
                                          ["url": "https://x/logo.webp", "kind": "logo"],
                                          nil,
                                          ["url": "https://x/scene.webp", "kind": "photo"]]
        let rows = try pictures.map { try eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00", picture: $0) }
        XCTAssertEqual(DailyEvent.todaysPicks(rows).map { $0.item.image.url?.lastPathComponent }, ["scene.webp"])
        XCTAssertEqual(rows.compactMap { DailyEvent(row: $0) }.count, 4, "another day's read keeps its one pick")

        // A game passes over its place's cover too, and keeps a scene.
        let teams: [String: Any] = ["sport": "Football", "teams": [["name": "Saint John's", "short": "Saint John's"],
                                                                   ["name": "Concordia", "short": "Concordia"]]]
        let games = try [pictures[0], pictures[3]].map {
            try eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00", picture: $0, game: teams)
        }
        XCTAssertEqual(DailyEvent.todaysPicks(games).map { $0.item.image.url?.lastPathComponent }, ["scene.webp"])
    }

    /// A pick becomes Daily's poster: it starts at its own time in the Town, stays until it leaves
    /// the feed, shows its place, and keeps its Going.
    func testAnEventOfTheDayRowIsDailysPoster() throws {
        // 7 PM in St. Joseph on Oct 20 is midnight UTC; the feed lets it go two hours on.
        let row = try eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00")
        let event = try XCTUnwrap(DailyEvent(row: row))
        XCTAssertEqual(event.starts, Date(timeIntervalSince1970: 1_792_540_800))
        XCTAssertEqual(event.ends, Date(timeIntervalSince1970: 1_792_548_000))
        XCTAssertTrue(event.timed)
        XCTAssertEqual(event.item.whereLine, "Sartell High School")
        XCTAssertTrue(event.item.isJoined)
    }

    /// All day, it runs from the Town's midnight and its card shows no clock.
    func testAnAllDayPickRunsTheWholeDay() throws {
        let row = try eventOfTheDayRow(start: "9 AM", allDay: true, leaves: "2026-10-21T05:00:00+00:00")
        let event = try XCTUnwrap(DailyEvent(row: row))
        XCTAssertFalse(event.timed)
        XCTAssertEqual(event.starts, Date(timeIntervalSince1970: 1_792_472_400))
        XCTAssertEqual(event.startTime(now: event.starts), "All day")
    }

    /// A listing with no hours, or a run over days, is a place being open, never Now (town-feed 41).
    func testOnlyARealHappeningIsNow() throws {
        let noon = Date(timeIntervalSince1970: 1_792_472_400 + 12 * 3600)
        let oneDay = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(
            start: nil, allDay: true, leaves: "2026-10-22T05:00:00+00:00")))
        XCTAssertEqual(oneDay.startTime(now: noon), "All day")
        let week = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(
            start: nil, allDay: true, endAt: "2026-10-26T05:00:00+00:00", leaves: "2026-10-26T05:00:00+00:00")))
        XCTAssertEqual(week.startTime(now: noon), "All day")
        let talk = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(
            start: "7 AM", endAt: "2026-10-20T23:00:00+00:00", leaves: "2026-10-20T23:00:00+00:00", liveKind: true)))
        XCTAssertTrue(talk.isNow(talk.starts.addingTimeInterval(60)))
        XCTAssertEqual(talk.startTime(now: talk.starts.addingTimeInterval(60)), "Now")
    }

    /// An open's triggers overlap: they share one read (BP app town-feed 48).
    @MainActor
    func testOverlappingEventOfTheDayRefreshesShareOneRead() async throws {
        let pick = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00")))
        final class Gate { var open: (() -> Void)?; var calls = 0 }
        let gate = Gate()
        let model = EventOfTheDay(read: {
            gate.calls += 1
            await withCheckedContinuation { done in gate.open = { done.resume() } }
            return [pick]
        })
        let noon = Date(timeIntervalSince1970: 1_792_515_600)
        let first = Task { await model.refresh(now: noon) }
        while gate.open == nil { await Task.yield() }
        let second = Task { await model.refresh(now: noon) }
        for _ in 0..<5 { await Task.yield() }
        gate.open?()
        await first.value
        await second.value
        XCTAssertEqual(gate.calls, 1)
        XCTAssertEqual(model.events?.map(\.id), [pick.id])
    }

    /// A new account never shares the old account's read, and that read's answer doesn't land.
    @MainActor
    func testANewAccountDoesNotShareTheOldAccountsEventOfTheDayRead() async throws {
        let old = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00")))
        let mine = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(start: "8 PM", leaves: "2026-10-21T03:00:00+00:00")))
        final class Gate { var open: (() -> Void)?; var calls = 0 }
        let gate = Gate()
        let model = EventOfTheDay(read: {
            gate.calls += 1
            if gate.calls == 1 {
                await withCheckedContinuation { done in gate.open = { done.resume() } }
                return [old]
            }
            return [mine]
        })
        let noon = Date(timeIntervalSince1970: 1_792_515_600)
        let first = Task { await model.refresh(now: noon) }
        while gate.open == nil { await Task.yield() }
        model.accountChanged()
        await model.refresh(now: noon)
        XCTAssertEqual(gate.calls, 2)
        gate.open?()
        await first.value
        XCTAssertEqual(model.events?.map(\.starts), [mine.starts])
    }

    /// Daily reads again only after 10 minutes, on a new Town day or once a pick is over, since
    /// each read works the whole Town feed out on the server; a failed read keeps the picks.
    @MainActor
    func testEventOfTheDayReadsAgainOnlyWhenItMatters() async throws {
        let pick = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00")))
        var reads = 0
        var fails = false
        let model = EventOfTheDay(read: {
            reads += 1
            if fails { throw URLError(.notConnectedToInternet) }
            return [pick]
        })
        // Noon in St. Joseph on Oct 20.
        let noon = Date(timeIntervalSince1970: 1_792_515_600)
        await model.refresh(now: noon)
        await model.refresh(now: noon.addingTimeInterval(9 * 60))
        XCTAssertEqual(reads, 1)
        fails = true
        await model.refresh(now: noon.addingTimeInterval(10 * 60))
        XCTAssertEqual(reads, 2)
        XCTAssertEqual(model.events?.map(\.id), [pick.id], "a failed read keeps the picks")
        fails = false
        await model.refresh(now: noon.addingTimeInterval(11 * 60))
        XCTAssertEqual(reads, 3)
        // Over at 9 PM: the next one may take its spot.
        await model.refresh(now: pick.ends)
        XCTAssertEqual(reads, 4)
        // A new account reads again at once, keeping these on screen until its own land.
        model.accountChanged()
        XCTAssertEqual(model.events?.map(\.id), [pick.id])
        XCTAssertTrue(model.needsRead(now: noon))

        // Offline with nothing read yet: none, so Daily shows its placeholder, and it reads again.
        let offline = EventOfTheDay(read: { throw URLError(.notConnectedToInternet) })
        await offline.refresh(now: noon)
        XCTAssertEqual(offline.events?.count, 0)
        XCTAssertTrue(offline.needsRead(now: noon))
    }

    /// Today's kept picks show while the first read is out, so the Town poster lands with the
    /// list (event-card 03); they stay when that read fails; picks that are over never show.
    @MainActor
    func testKeptPicksShowUntilTheReadLands() async throws {
        let pick = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00")))
        let noon = Date(timeIntervalSince1970: 1_792_515_600)
        var shownWhileReading: [String]?
        var model: EventOfTheDay!
        model = EventOfTheDay(read: {
            shownWhileReading = model.events?.map(\.id)
            throw URLError(.notConnectedToInternet)
        }, kept: { [pick] })
        await model.refresh(now: noon)
        XCTAssertEqual(shownWhileReading, [pick.id])
        XCTAssertEqual(model.events?.map(\.id), [pick.id], "a failed read keeps the kept picks")
        XCTAssertTrue(model.needsRead(now: noon), "kept picks are no read")

        // Kept from yesterday: all over, so none, and the read decides.
        let stale = EventOfTheDay(read: { [] }, kept: { [pick] })
        await stale.refresh(now: pick.ends)
        XCTAssertEqual(stale.events?.count, 0)

        // Yesterday's pick that runs on past midnight is still not today's.
        var overnight = pick
        overnight.ends = pick.starts.addingTimeInterval(2 * 86_400)
        let nextDay = EventOfTheDay(read: { throw URLError(.notConnectedToInternet) }, kept: { [overnight] })
        await nextDay.refresh(now: noon.addingTimeInterval(86_400))
        XCTAssertEqual(nextDay.events?.count, 0)
    }

    /// The Town column opens on the Event of the day and leaves its card out below; with none,
    /// it's the cards alone (event-card 03). Town news keeps its place among them (town-feed 35).
    func testTheTownColumnOpensOnTheEventOfTheDay() throws {
        let pick = try XCTUnwrap(DailyEvent(row: eventOfTheDayRow(start: "7 PM", leaves: "2026-10-21T02:00:00+00:00")))
        func card(_ id: String) -> FeedCardItem {
            FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                         goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        }
        let news = TownNews(id: "n", place: "The Wandering Cow", words: "Four scoops for $5 on Fridays.",
                            post: URL(string: "https://www.instagram.com/p/x/")!, leavesAt: .distantFuture)
        func entries(_ cards: [FeedCardItem]) -> [TownFeedEntry] {
            var all = cards.map { TownFeedEntry(card: $0, leavesAt: .distantFuture) }
            all.insert(TownFeedEntry(item: .news(news), leavesAt: .distantFuture), at: 2)
            return all
        }
        let cards = [card("a"), card(pick.id), card("b")]
        XCTAssertEqual(TownFeedItem.town(entries(cards), eventOfTheDay: pick).map(\.id),
                       ["event-of-the-day:\(pick.id)", "event:a", "news:n", "event:b"])
        XCTAssertEqual(TownFeedItem.town(entries(cards), eventOfTheDay: pick).map(\.eventID), [pick.id, "a", nil, "b"])
        XCTAssertEqual(TownFeedItem.town(entries(cards), eventOfTheDay: nil).map(\.id),
                       ["event:a", "event:\(pick.id)", "news:n", "event:b"])
    }

    // MARK: Friends are going, and the You Agenda's empty day

    private func topicCard(_ title: String, host: String = "") -> FeedCardItem {
        var card = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        card.hostName = host
        return card
    }

    private func dayCard(_ title: String, day: String, at time: String, friends: [String] = []) -> FeedCardItem {
        var card = topicCard(title)
        card.eventDate = day
        card.startTime = time
        card.friendsGoing = friends.map { FeedFriend(name: $0, photo: nil) }
        return card
    }

    private var dayStart: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Town.timeZone
        return calendar.date(from: DateComponents(year: 2026, month: 10, day: 22))!
    }

    /// The Friends tab's Friends are going (five-tabs 02): the next three weeks, soonest first
    /// whatever the friend count, nothing from day 21 on, nobody's card left out.
    @MainActor
    func testTheFriendsTabsGoingIsThreeWeeksSoonestFirst() {
        let cards = [dayCard("Three, Friday", day: "2026-10-23", at: "8 AM", friends: ["Ana", "Ben", "Sam"]),
                     dayCard("One, Thursday", day: "2026-10-22", at: "6 PM", friends: ["Kim"]),
                     dayCard("Day 20", day: "2026-11-11", at: "6 PM", friends: ["Kim"]),
                     dayCard("Day 21", day: "2026-11-12", at: "6 PM", friends: ["Kim"]),
                     dayCard("Nobody", day: "2026-10-22", at: "8 AM")]
        XCTAssertEqual(EventCalendarModel.friendsGoing(cards, now: dayStart).map(\.item.title),
                       ["One, Thursday", "Three, Friday", "Day 20"])
    }

    /// The You Agenda's empty day offers the day's top pick still to come; today, once those are over, from 5 PM
    /// tomorrow's, marked tomorrow; a past day, nothing (first-look 06).
    @MainActor
    func testAnEmptyAgendaDayOffersTheDaysPick() {
        let talk = YouCalendar.event(from: dayCard("Talk", day: "2026-10-01", at: "6 PM"))!
        let jazz = YouCalendar.event(from: dayCard("Jazz Ensemble", day: "2026-10-02", at: "7:30 PM"))!
        let today = Town.gregorian.startOfDay(for: town(10)), tomorrow = today.addingTimeInterval(86400)
        func offer(at hour: Double, day: Date = today, todays: [DailyEvent] = [talk]) -> String? {
            YouPage.suggestion(day: day, today: today, now: town(hour), todays: todays,
                               picks: ["2026-10-02": [jazz]]).map { "\($0.event.item.title)\($0.tomorrow ? " (Tomorrow)" : "")" }
        }
        XCTAssertEqual(offer(at: 10), "Talk")
        XCTAssertEqual(offer(at: 21.5), "Jazz Ensemble (Tomorrow)", "today's is over")
        XCTAssertEqual(offer(at: 20.5), "Jazz Ensemble (Tomorrow)", "today's is over, after 5 PM")
        XCTAssertEqual(offer(at: 17.5), "Talk", "today's still to come")
        XCTAssertEqual(offer(at: 10, day: tomorrow), "Jazz Ensemble")
        XCTAssertNil(offer(at: 10, day: today.addingTimeInterval(-86400)))
        let fair = YouCalendar.event(from: dayCard("Winter Fair", day: "2026-10-01", at: "6 PM"))!
        XCTAssertNil(YouPage.suggestion(day: tomorrow, today: today, now: town(10), todays: [],
                                        picks: ["2026-10-02": [fair]]), "begun the day before: never tomorrow's")
    }
}
