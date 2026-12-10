//
//  DailyPageTests.swift
//  BlockPartyTests — the Daily tab, and the phone's tilt that Search's logo shine reads.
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

    // MARK: Suggestions

    /// Soonest first, ten at most, and never one a section above already shows. The
    /// samples run from 7:30 in the morning to 8:30 at night.
    @MainActor
    func testSuggestionsLeaveOutWhatIsAboveAndStopAtTen() {
        let samples = DailyEvent.suggestionSamples(on: day)
        XCTAssertEqual(DailyEvent.showing(samples.reversed(), now: town(8), without: [samples[2]], limit: 10).map(\.id),
                       ["daily-s1", "daily-s2", "daily-s4", "daily-s5", "daily-s6", "daily-s7"])
        XCTAssertEqual(DailyEvent.showing(samples, now: town(9), limit: 10).first?.id, "daily-s2")

        let many = (0..<12).map { i in
            DailyEvent.sample(id: "many-\(i)", title: "Event \(i)", host: "", photo: "", place: "Here",
                              starts: town(9 + Double(i) / 2), ends: town(10 + Double(i) / 2),
                              category: .other, description: "")
        }
        XCTAssertEqual(DailyEvent.showing(many, now: town(8), limit: 10).map(\.id),
                       (0..<10).map { "many-\($0)" })
    }

    // MARK: Following

    /// Today's events still on or to come, soonest first. The samples: 9–13, 15–16 and 17:30–18:30.
    @MainActor
    func testFollowingPutsTodaysEventsSoonestFirst() {
        let samples = DailyFollowing.samples(on: day)
        XCTAssertEqual(DailyFollowing.showing(samples.reversed(), now: town(12), limit: 10).map(\.id),
                       ["follow-1", "follow-2", "follow-3", "follow-4", "follow-5", "follow-6"])
        // At 14 the porch sale is over.
        XCTAssertEqual(DailyFollowing.showing(samples, now: town(14), limit: 10).map(\.id),
                       ["follow-2", "follow-3", "follow-4", "follow-5", "follow-6"])
        // Not one a section above shows, and no more than the limit.
        XCTAssertEqual(DailyFollowing.showing(samples, now: town(12), without: [samples[1].event], limit: 1).map(\.id),
                       ["follow-1"])
    }

    /// Today's page also shows the week's coming Events from what you follow (BP app first-look 02): today's first,
    /// then up to 3 later ones, soonest first; a later row says its day short, "Fri · 7 PM".
    @MainActor
    func testFollowingAddsTheWeeksComingEventsAfterTodays() {
        func followed(_ title: String, day: String, at time: String) -> FeedCardItem {
            var card = dayCard(title, day: day, at: time)
            card.followed = "Sal's Bar & Grill"
            return card
        }
        let now = town(21.9), week = DailyWeek.days(from: now)
        let cards = [followed("Bingo", day: week[6].id, at: "6:30 PM"), followed("Raffle", day: week[2].id, at: "5 PM"),
                     followed("Melody Band", day: week[4].id, at: "2 PM"), followed("Trivia", day: week[5].id, at: "7 PM"),
                     followed("Tonight", day: week[0].id, at: "10:30 PM"), followed("Next week", day: "2026-10-20", at: "7 PM")]
        let rows = DailyFollowing.showing(
            DailyFollowing.today(from: cards, day: week[0].id, later: Set(week.dropFirst().map(\.id)), now: now),
            now: now, limit: 10)
        XCTAssertEqual(rows.map(\.event.item.title), ["Tonight", "Raffle", "Melody Band", "Trivia"])
        XCTAssertTrue(rows[1].time(now: now).hasPrefix(Town.format(rows[1].event.starts, "EEE") + "\u{00A0}·\u{00A0}"), "one unbroken phrase")
        // Another day picked in the week keeps that day's rows alone.
        XCTAssertEqual(DailyFollowing.today(from: cards, day: week[2].id, now: now).map(\.event.item.title), ["Raffle"])
    }

    /// A row says when its event starts, "Now" once it has.
    @MainActor
    func testFollowingTimeIsTheStart() {
        let samples = DailyFollowing.samples(on: day)
        func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ") }
        XCTAssertEqual(plain(samples[2].time(now: town(12))), "5:30 PM")
        XCTAssertEqual(samples[0].time(now: town(12)), "Now")
    }

    /// The samples under the rows: the Town feed's two posts and two News, newest first (daily-tab 23).
    @MainActor
    func testFollowingSampleCardsAreTheTownFeedsPostsAndNews() {
        XCTAssertEqual(DailyFollowingCard.samples(now: day).map(\.id), ["post-sample-post-2", "post-sample-post-1", "news-n1", "news-n2"])
    }
    #endif

    private func post(_ id: String, hoursAgo: Double, followed: Bool) -> TownPost {
        TownPost(id: id, poster: .init(id: "person-\(id)", name: "Kay"), words: "Hi", posted: day.addingTimeInterval(-hoursAgo * 3600),
                 leavesAt: .distantFuture, followed: followed)
    }

    private func news(_ id: String, hoursAgo: Double) -> TownNews {
        TownNews(id: id, place: "The House", words: "Soup's on.", post: URL(string: "https://www.instagram.com/p/x/")!,
                 leavesAt: .distantFuture, published: day.addingTimeInterval(-hoursAgo * 3600))
    }

    /// Under the rows (daily-tab 23): the posts the feed says are from who you follow and the followed
    /// places' News, newest first, as many as the rows leave of the section's 10.
    func testFollowingCardsAreFollowedPostsAndNewsNewestFirstUnderTheRows() {
        let posts = [post("stranger", hoursAgo: 0.5, followed: false), post("kay", hoursAgo: 3, followed: true),
                     post("sam", hoursAgo: 1, followed: true)]
        let stories = [news("house", hoursAgo: 2), news("milk", hoursAgo: 30)]
        XCTAssertEqual(DailyFollowingCard.showing(posts: posts, news: stories, rows: 2, limit: 10).map(\.id),
                       ["post-sam", "news-house", "post-kay", "news-milk"])
        XCTAssertEqual(DailyFollowingCard.showing(posts: posts, news: stories, rows: 9, limit: 10).map(\.id), ["post-sam"])
        XCTAssertTrue(DailyFollowingCard.showing(posts: posts, news: stories, rows: 10, limit: 10).isEmpty)
    }

    /// The cards are today's page's under Best of alone: a topic, or another day in the week, shows the
    /// rows alone, and with cards and no rows the section still shows (Jesse at daily-tab 23's Check-in 1).
    @MainActor
    func testFollowingCardsShowOnTodaysPageUnderBestOfOnly() {
        let days = DailyWeek.days(from: day)
        func lists(day picked: DailyWeekDay, topic: String?) -> DailyLists {
            DailyLists.make(day: picked, week: days, now: day, picks: [], cards: [],
                            posts: [post("kay", hoursAgo: 1, followed: true)], news: [news("house", hoursAgo: 2)],
                            interests: [], topic: topic, isGoing: { _ in false }, isHearted: { _ in false })
        }
        let today = lists(day: days[0], topic: nil)
        XCTAssertEqual(today.followingCards.map(\.id), ["post-kay", "news-house"])
        XCTAssertTrue(today.following.isEmpty && today.items.isEmpty, "the cards alone still show the section")
        XCTAssertTrue(lists(day: days[0], topic: "dining").followingCards.isEmpty, "a topic")
        XCTAssertTrue(lists(day: days[1], topic: nil).followingCards.isEmpty, "another day")
    }

    /// What you follow (school-activities 03): the Town feed's cards it lifts for a follow, on the
    /// day, as rows naming the activity, who a game is against, and the school's logo.
    @MainActor
    func testFollowingIsTheDaysCardsLiftedForAFollow() throws {
        func row(_ id: String, _ title: String, day: String, reason: String, name: String?,
                 game: Any = NSNull()) -> [String: Any] {
            ["id": id, "recurrence": NSNull(), "leaves_at": "2026-10-02T03:00:00+00:00",
             "reason": reason, "reason_name": name ?? NSNull(),
             "card": ["id": id, "title": title, "event_date": day, "start_time": "7 PM",
                      "location": "Cathedral High School", "image_url": NSNull(), "category": "watch_sports",
                      "club_name": NSNull(), "source_name": "Cathedral High School", "end_at": NSNull(),
                      "all_day": false, "created_at": "2026-10-01T12:00:00+00:00", "going_count": 0,
                      "going": false, "game": game] as [String: Any]]
        }
        let teams = [["name": "Cathedral", "short": "Cathedral", "logo": "https://x/cathedral.png"],
                     ["name": "Sartell", "short": "Sartell", "logo": "https://x/sartell.png"]]
        let rows = try CommunityAPI.townFeedRows(from: JSONSerialization.data(withJSONObject: [
            row("11111111-0000-0000-0000-000000000001", "Cathedral Volleyball vs Sartell", day: "2026-10-01",
                reason: "follow", name: "Cathedral Volleyball (girls)", game: ["sport": "Volleyball", "teams": teams]),
            row("11111111-0000-0000-0000-000000000002", "Fall Choir Concert", day: "2026-10-01",
                reason: "follow", name: "Cathedral Choir"),
            row("11111111-0000-0000-0000-000000000003", "Fall fair", day: "2026-10-01", reason: "today", name: nil),
            row("11111111-0000-0000-0000-000000000004", "Cathedral Football vs Tech", day: "2026-10-02",
                reason: "follow", name: "Cathedral Football")]))
        let cards = rows.map(TownFeed.card)
        XCTAssertEqual(cards.map(\.followed), ["Cathedral Volleyball (girls)", "Cathedral Choir", nil, "Cathedral Football"])
        let following = DailyFollowing.today(from: cards, day: "2026-10-01", now: town(8))
        XCTAssertEqual(following.map { "\($0.name) \($0.what)" },
                       ["Cathedral Volleyball (girls) vs Sartell.", "Cathedral Choir Fall Choir Concert."])
        XCTAssertEqual(following.first?.avatar, URL(string: "https://x/cathedral.png"))
        XCTAssertEqual(following.first?.event.item.title, "Cathedral Volleyball vs Sartell", "a tap opens its Event page")
    }

    /// A co-op's game names your side by `game.mine` (daily-tab 27): Cathedral swims as Apollo-Cathedral, so the
    /// row says who it's against and shows the co-op's logo. A title that starts with the followed name drops it.
    @MainActor
    func testFollowingRowsNameACoopsGameAndDropARepeatedName() throws {
        func row(_ n: Int, _ title: String, name: String, host: String = "Cathedral High School",
                 game: Any = NSNull()) -> [String: Any] {
            let id = "11111111-0000-0000-0000-00000000000\(n)"
            return ["id": id, "recurrence": NSNull(), "leaves_at": "2026-10-02T03:00:00+00:00",
                    "reason": "follow", "reason_name": name,
                    "card": ["id": id, "title": title, "event_date": "2026-10-01", "start_time": "\(n) PM",
                             "location": NSNull(), "image_url": NSNull(), "category": NSNull(), "club_name": NSNull(),
                             "source_name": host, "end_at": NSNull(), "all_day": false,
                             "created_at": "2026-10-01T12:00:00+00:00", "going_count": 0, "going": false,
                             "game": game] as [String: Any]]
        }
        let teams = [["name": "Apollo-Cathedral", "short": "Apollo-Cathedral", "logo": "https://x/ac.png", "id": "u-ac"],
                     ["name": "ROCORI", "short": "ROCORI", "logo": "https://x/rocori.png", "id": "u-rocori"]]
        let rows = try CommunityAPI.townFeedRows(from: JSONSerialization.data(withJSONObject: [
            row(1, "Apollo-Cathedral Girls Swim vs ROCORI", name: "Cathedral",
                game: ["sport": "Girls Swim", "teams": teams, "mine": "u-ac"]),
            row(2, "Apollo-Cathedral Girls Swim vs ROCORI", name: "Cathedral", game: ["sport": "Girls Swim", "teams": teams]),
            row(3, "City Council Meeting", name: "City Council", host: Town.cityPage),
            row(4, "City Council Work Session", name: "City Council", host: Town.cityPage),
            row(5, "Planning Commission", name: "Planning Commission", host: Town.cityPage),
            row(6, "Stitch and Sip", name: "Stitch and Sip", host: "Stitch and Sip"),
            row(7, "Joetown Fall Fest", name: "Joe", host: "Joetown"),
            row(8, "Bad Habit Brewing: Trivia night", name: "Bad Habit Brewing", host: "Bad Habit Brewing"),
            row(9, "City Council's budget hearing", name: "City Council", host: Town.cityPage)]))
        let following = DailyFollowing.today(from: rows.map(TownFeed.card), day: "2026-10-01", now: town(8))
        XCTAssertEqual(following.map { "\($0.name) · \($0.what)" }, [
            "Cathedral · vs ROCORI.",
            "Cathedral · Apollo-Cathedral Girls Swim vs ROCORI.",
            "City Council · Meeting.",
            "City Council · Work Session.",
            "Planning Commission · Meeting.",
            "Stitch and Sip · Stitch and Sip.",
            "Joe · Joetown Fall Fest.",
            "Bad Habit Brewing · Trivia night.",
            "City Council · City Council's budget hearing."])
        XCTAssertEqual(following.first?.avatar, URL(string: "https://x/ac.png"), "the co-op's logo")
    }

    /// A logo sits whole on a white disc and a photo fills its circle (Jesse, 2026-11-19: River Lakes' wordmark
    /// showed "iver La"): a game's school logo and a place's logo are logos; a place's photo is not.
    @MainActor
    func testFollowingRowsKnowALogoFromAPhoto() throws {
        func row(_ n: Int, name: String, picture: Any = NSNull(), game: Any = NSNull()) -> [String: Any] {
            let id = "11111111-0000-0000-0000-00000000000\(n)"
            return ["id": id, "recurrence": NSNull(), "leaves_at": "2026-10-02T03:00:00+00:00",
                    "reason": "follow", "reason_name": name,
                    "card": ["id": id, "title": "\(name) night", "event_date": "2026-10-01", "start_time": "\(n) PM",
                             "location": NSNull(), "image_url": NSNull(), "category": NSNull(), "club_name": NSNull(),
                             "source_name": name, "end_at": NSNull(), "all_day": false,
                             "created_at": "2026-10-01T12:00:00+00:00", "going_count": 0, "going": false,
                             "host_picture": picture, "game": game] as [String: Any]]
        }
        let teams = [["name": "ROCORI", "short": "ROCORI", "logo": "https://x/rocori.png"],
                     ["name": "Sartell", "short": "Sartell", "logo": "https://x/sartell.png"]]
        let rows = try CommunityAPI.townFeedRows(from: JSONSerialization.data(withJSONObject: [
            row(1, name: "ROCORI", game: ["sport": "Hockey", "teams": teams]),
            row(2, name: "Bad Habit Brewing", picture: ["url": "https://x/bad-habit-logo.png", "kind": "logo"]),
            row(3, name: "The Local Blend", picture: ["url": "https://x/local-blend.jpg", "kind": "photo"])]))
        let following = DailyFollowing.today(from: rows.map(TownFeed.card), day: "2026-10-01", now: town(8))
        XCTAssertEqual(following.map(\.avatar), ["https://x/rocori.png", "https://x/bad-habit-logo.png",
                                                 "https://x/local-blend.jpg"].map(URL.init(string:)))
        XCTAssertEqual(following.map(\.logo), [true, true, false])
    }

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

    // MARK: Topics (daily-tab 19)

    private func topicCard(_ title: String, host: String = "") -> FeedCardItem {
        var card = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        card.hostName = host
        return card
    }

    /// Your own interests come first, in your order, and only those the day has something for.
    @MainActor
    func testTopicsAreYourInterestsThatTheDayHas() {
        let day = [topicCard("Live jazz", host: "Krewe"), topicCard("Latte art class", host: "Local Blend")]
        XCTAssertEqual(DailyTopic.topics(for: day, mine: ["coffee", "lakes_biking", "live_music"]), ["coffee", "live_music"])
    }

    /// With no interests picked (signed out), the day's busiest interests lead.
    @MainActor
    func testWithNoInterestsTheBusiestTopicsLead() {
        let day = [topicCard("Yoga in the park"), topicCard("Park cleanup"), topicCard("Open mic")]
        let topics = DailyTopic.topics(for: day, mine: [])
        XCTAssertEqual(topics.first, "outdoors")
        XCTAssertTrue(topics.contains("live_music"))
        XCTAssertFalse(topics.contains("lakes_biking"))
        XCTAssertLessThanOrEqual(DailyTopic.topics(for: day, mine: [], limit: 1).count, 1)
    }

    /// A topic keeps the events that match it, by the words "Suggested for you" reads.
    @MainActor
    func testATopicMatchesItsEvents() {
        XCTAssertTrue(DailyTopic.matches(topicCard("Beer and trivia", host: "Bad Habit"), "bars"))
        XCTAssertFalse(DailyTopic.matches(topicCard("Story time"), "bars"))
        // Whole words only: "art" isn't in "Block Party", "park" isn't in "parking".
        XCTAssertFalse(DailyTopic.matches(topicCard("Block Party"), "art_theater"))
        XCTAssertTrue(DailyTopic.matches(topicCard("Student art show"), "art_theater"))
        XCTAssertTrue(DailyTopic.matches(topicCard("Two parks cleanup"), "outdoors"))
        XCTAssertFalse(DailyTopic.matches(topicCard("Market in the church parking lot"), "outdoors"))
        XCTAssertEqual(DailyTopic.label("live_music"), "Live music")
    }

    // MARK: Friends are going and Suggestions from the Town feed (daily-tab 20, 21)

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
        XCTAssertEqual(FriendsHomePage.going(cards, now: dayStart).map(\.item.title),
                       ["One, Thursday", "Three, Friday", "Day 20"])
    }

    /// The day's events that match your interests, in the feed's order; with none, the day's all.
    @MainActor
    func testSuggestionsAreTheDaysEventsForYourInterestsInFeedOrder() {
        let cards = [dayCard("Live jazz", day: "2026-10-22", at: "7 PM"),
                     dayCard("Live band", day: "2026-10-23", at: "7 PM"),
                     dayCard("Book club", day: "2026-10-22", at: "6 PM"),
                     dayCard("Latte art", day: "2026-10-22", at: "9 AM")]
        func titles(_ interests: [String], without: [DailyEvent] = [], left: (FeedCardItem) -> Bool = { _ in true }) -> [String] {
            DailyEvent.suggestions(from: cards, day: "2026-10-22", interests: interests, now: dayStart,
                                   without: without, left: left).map(\.item.title)
        }
        XCTAssertEqual(titles(["live_music", "coffee"]), ["Live jazz", "Latte art"])
        XCTAssertEqual(titles([]), ["Live jazz", "Book club", "Latte art"])
        XCTAssertEqual(titles(["live_music", "coffee"], left: { $0.title != "Latte art" }), ["Live jazz"])
        let shown = DailyEvent.suggestions(from: [cards[0]], day: "2026-10-22", interests: [], now: dayStart,
                                           without: [], left: { _ in true })
        XCTAssertEqual(titles(["live_music", "coffee"], without: shown), ["Latte art"])
    }

    /// Most friends first, then soonest; only the days asked for, only events with friends.
    @MainActor
    func testFriendsAreGoingLeadsWithMostFriendsThenSoonest() {
        let cards = [dayCard("Two friends", day: "2026-10-22", at: "7 PM", friends: ["Kim", "Tom"]),
                     dayCard("Three, Thursday", day: "2026-10-22", at: "9 AM", friends: ["Kim", "Tom", "Joe"]),
                     dayCard("Three, Friday", day: "2026-10-23", at: "8 AM", friends: ["Ana", "Ben", "Sam"]),
                     dayCard("Nobody", day: "2026-10-22", at: "8 AM")]
        let week = DailyEvent.friendsGoing(from: cards, days: ["2026-10-22", "2026-10-23"], now: dayStart, without: [])
        XCTAssertEqual(week.map(\.item.title), ["Three, Thursday", "Three, Friday", "Two friends"])
        var off = dayCard("Called off", day: "2026-10-22", at: "6 PM", friends: ["Kim", "Tom", "Joe", "Ana"])
        off.cancelled = true
        XCTAssertFalse(DailyEvent.friendsGoing(from: cards + [off], days: ["2026-10-22"], now: dayStart, without: [])
            .contains { $0.item.title == "Called off" })
        XCTAssertTrue(DailyEvent.suggestions(from: [off], day: "2026-10-22", interests: [], now: dayStart,
                                             without: [], left: { _ in true }).isEmpty)
        let friday = DailyEvent.friendsGoing(from: cards, days: ["2026-10-23"], now: dayStart, without: [])
        XCTAssertEqual(friday.map(\.item.title), ["Three, Friday"])
    }

    // MARK: The page's sections (`DailyLists.make`)

    /// Thursday's cards: Latte art is from a place you follow, and Live jazz, Latte art and Trivia
    /// night have friends going.
    private func thursday() -> [FeedCardItem] {
        var latte = dayCard("Latte art", day: "2026-10-22", at: "9 AM", friends: ["Kim"])
        latte.followed = "Local Blend"
        return [dayCard("Live jazz", day: "2026-10-22", at: "7 PM", friends: ["Kim"]), latte,
                dayCard("Trivia night", day: "2026-10-22", at: "6 PM", friends: ["Ana", "Ben"]),
                dayCard("Live band", day: "2026-10-22", at: "8 PM"),
                dayCard("Book club", day: "2026-10-22", at: "6 PM")]
    }

    /// The page for the week's `day` (0 today), `picks` its Event of the day, for live music and coffee.
    @MainActor
    private func page(_ cards: [FeedCardItem], at now: Date, day: Int = 0, picks: [String],
                      topic: String? = nil, hearted: Set<String> = []) -> DailyLists {
        let week = DailyWeek.days(from: now)
        return DailyLists.make(day: week[day], week: week, now: now,
                               picks: cards.filter { picks.contains($0.id) }.compactMap { YouCalendar.event(from: $0) },
                               cards: cards, interests: ["live_music", "coffee"], topic: topic,
                               isGoing: { _ in false }, isHearted: { hearted.contains($0.id) })
    }

    /// The lists hold the minute the page came on screen, so a card ending mid-read doesn't move the page; a new
    /// Town day, or none held, makes them at now (first-look 10).
    @MainActor
    func testTheListsHoldStillWhileYouRead() {
        XCTAssertEqual(DailyPage.listsAt(held: town(21.75), now: town(22.5)), town(21.75))
        XCTAssertEqual(DailyPage.listsAt(held: town(21.75) + 30, now: town(21.75)), town(21.75), "mid-minute: the minute's start")
        XCTAssertEqual(DailyPage.listsAt(held: town(21.75) + 30, now: town(22.5)), town(21.75))
        XCTAssertEqual(DailyPage.listsAt(held: nil, now: town(22.5)), town(22.5))
        XCTAssertEqual(DailyPage.listsAt(held: town(23.9), now: town(24.5)), town(24), "a new day: from its midnight")
    }

    /// In the evening today's page looks to tomorrow (BP app first-look 01, 11): from 5 PM, once today's Event of the
    /// day is over, tomorrow's shows in its place; before 5 PM, or while today's is still on, nothing of tomorrow's.
    @MainActor
    func testTomorrowsPickTakesTheTopFromFivePMOnceTodaysIsOver() {
        let late = dayCard("Late show", day: "2026-10-01", at: "10 PM")
        let jazz = dayCard("Jazz Ensemble", day: "2026-10-02", at: "7:30 PM")
        func lists(at hour: Double, today: [FeedCardItem]) -> DailyLists {
            let now = town(hour), week = DailyWeek.days(from: now)
            return DailyLists.make(day: week[0], week: week, now: now,
                                   picks: today.compactMap { YouCalendar.event(from: $0) },
                                   tomorrowPicks: [jazz].compactMap { YouCalendar.event(from: $0) },
                                   cards: [], interests: [], topic: nil,
                                   isGoing: { _ in false }, isHearted: { _ in false })
        }
        XCTAssertEqual(lists(at: 21.5, today: []).tomorrow.map(\.item.title), ["Jazz Ensemble"])
        XCTAssertEqual(lists(at: 17.5, today: []).tomorrow.map(\.item.title), ["Jazz Ensemble"])
        XCTAssertEqual(lists(at: 16.5, today: []).tomorrow.map(\.item.title), [])
        XCTAssertEqual(lists(at: 21.5, today: [late]).tomorrow.map(\.item.title), [])
        XCTAssertEqual(lists(at: 21.5, today: [late]).events.map(\.item.title), ["Late show"])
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

    // MARK: For you (daily-tab 25)

    private func entry(_ card: FeedCardItem) -> TownFeedEntry { TownFeedEntry(card: card, leavesAt: .distantFuture) }

    private func story(_ id: String, _ headline: String, interest: String? = nil) -> TownFeedEntry {
        TownFeedEntry(item: .news(TownNews(id: id, place: "Hemker Zoo", words: headline, post: URL(string: "https://x/\(id)")!,
                                           leavesAt: .distantFuture, title: headline, interest: interest)),
                      leavesAt: .distantFuture)
    }

    /// Today's Events lead; the rest keep the Town feed's order, a card sharing an interest counting as if
    /// twice as high: "Latte art" (4th) passes "Book club" (3rd) and ties "Zoo news" (2nd), 2/4 = 1/2, which
    /// goes to the higher card; "Cider pour" (6th, its interest from the feed) ties "Book club", 2/6 = 1/3.
    @MainActor
    func testForYouLeadsWithTodayThenTheFeedLiftedForYourInterests() {
        let week = DailyWeek.days(from: dayStart).map(\.id)
        let feed = [entry(dayCard("Book fair", day: "2026-10-25", at: "1 PM")), story("zoo", "Zoo news"),
                    entry(dayCard("Book club", day: "2026-10-23", at: "6 PM")),
                    entry(dayCard("Latte art", day: "2026-10-24", at: "9 AM")),
                    entry(dayCard("Trivia", day: "2026-10-22", at: "7 PM")),
                    story("milk", "Cider pour", interest: "bars")]
        func titles(_ interests: [String]) -> [String] {
            DailyForYou.picks(from: feed, days: week, interests: interests, shown: [], now: dayStart).map(\.id)
        }
        XCTAssertEqual(titles([]), ["Trivia", "Book fair", "zoo", "Book club", "Latte art", "milk"])
        XCTAssertEqual(titles(["coffee", "bars"]), ["Trivia", "Book fair", "zoo", "Latte art", "Book club", "milk"])
    }

    /// Nothing the page shows above, nothing past the week, called off or already left (the feed holds its
    /// list while Town is scrolled down); what you're Going to stays, as on Town, so Attend answers in place.
    @MainActor
    func testForYouLeavesOutWhatThePageShowsAndWhatsOutOfTheWeek() {
        let week = DailyWeek.days(from: dayStart).map(\.id)
        var off = dayCard("Called off", day: "2026-10-23", at: "6 PM")
        off.cancelled = true
        let feed = [entry(dayCard("Shown", day: "2026-10-22", at: "7 PM")), entry(dayCard("Next week", day: "2026-10-29", at: "7 PM")),
                    entry(off), TownFeedEntry(card: dayCard("Over", day: "2026-10-22", at: "6 AM"), leavesAt: dayStart),
                    entry(dayCard("Going", day: "2026-10-23", at: "7 PM")),
                    entry(dayCard("Kept", day: "2026-10-28", at: "7 PM")), story("n", "News")]
        let picks = DailyForYou.picks(from: feed, days: week, interests: [], shown: ["Shown"],
                                      now: dayStart.addingTimeInterval(8 * 3600))
        XCTAssertEqual(picks.map(\.id), ["Going", "Kept", "n"])
    }

    /// For you is today's page's under Best of alone, and takes in Suggestions' row there: a topic, or
    /// another day, keeps the row and has no list. Following's cards stay out of it.
    @MainActor
    func testForYouShowsOnTodaysBestOfOnlyAndFoldsSuggestionsIn() {
        let now = dayStart.addingTimeInterval(8 * 3600)
        let week = DailyWeek.days(from: now)
        let cards = thursday()
        let kay = TownPost(id: "kay", poster: .init(id: "person-kay", name: "Kay"), words: "Hi", posted: now,
                           leavesAt: .distantFuture, followed: true)
        let feed = cards.map(entry) + [TownFeedEntry(item: .post(kay), leavesAt: .distantFuture)]
        func lists(day: Int, topic: String?) -> DailyLists {
            DailyLists.make(day: week[day], week: week, now: now,
                            picks: cards.filter { $0.id == "Live jazz" }.compactMap { YouCalendar.event(from: $0) },
                            cards: cards, posts: [kay], feed: feed, interests: ["live_music", "coffee"], topic: topic,
                            isGoing: { _ in false }, isHearted: { _ in false })
        }
        let today = lists(day: 0, topic: nil)
        // Live jazz is Event of the day, Latte art Following's row, Trivia night Friends are going, Kay Following's card.
        XCTAssertEqual(today.forYou.map(\.id), ["Live band", "Book club"])
        XCTAssertFalse(today.showsSuggestions, "the row folds in")
        XCTAssertEqual(today.suggestions.map(\.id), ["Live band"], "still read, for the topics")
        XCTAssertTrue(lists(day: 0, topic: "live_music").forYou.isEmpty, "a topic")
        XCTAssertTrue(lists(day: 0, topic: "live_music").showsSuggestions)
        XCTAssertTrue(lists(day: 1, topic: nil).forYou.isEmpty, "another day")
    }

    /// Games leave the Town feed unless you follow one of their teams (BP app game-card 38): a Sports pick gets the
    /// shown day's back from the Event calendar, after the feed's own, in For you today and in Suggestions on another
    /// day, a swim meet with no Sports word too. A game the feed has isn't doubled; nobody else gets them.
    @MainActor
    func testASportsPickGetsTheDaysGamesFromTheCalendar() throws {
        let now = dayStart.addingTimeInterval(8 * 3600)
        let week = DailyWeek.days(from: now)
        let teams = try JSONDecoder().decode(Game.self, from: Data(
            #"{"sport":"Swimming","teams":[{"name":"ROCORI"},{"name":"Sartell"}]}"#.utf8))
        func game(_ title: String, day: String = "2026-10-22") -> FeedCardItem {
            var card = dayCard(title, day: day, at: "7 PM")
            card.game = teams
            return card
        }
        let cards = [dayCard("Live band", day: "2026-10-22", at: "8 PM"), game("Cathedral Hockey vs Sartell")]
        let calendar = [game("ROCORI Swimming vs Sartell"), game("Friday swim", day: "2026-10-23"),
                        game("Cathedral Hockey vs Sartell"), dayCard("Craft fair", day: "2026-10-22", at: "9 PM")]
            .compactMap { YouCalendar.event(from: $0) }
        func lists(day: Int, _ interests: [String]) -> DailyLists {
            DailyLists.make(day: week[day], week: week, now: now, picks: [], cards: cards, feed: cards.map(entry),
                            games: calendar, interests: interests, topic: nil,
                            isGoing: { _ in false }, isHearted: { _ in false })
        }
        XCTAssertEqual(lists(day: 0, ["watch_sports"]).forYou.map(\.id),
                       ["Live band", "Cathedral Hockey vs Sartell", "ROCORI Swimming vs Sartell"])
        XCTAssertEqual(lists(day: 0, ["live_music"]).forYou.map(\.id), ["Live band", "Cathedral Hockey vs Sartell"])
        XCTAssertEqual(lists(day: 1, ["watch_sports"]).suggestions.map(\.id), ["Friday swim"])
        XCTAssertEqual(lists(day: 1, ["live_music"]).suggestions.map(\.id), [])
    }

    /// A game a friend is Going to that you don't follow and isn't Big comes back to Friends are going from the Event
    /// calendar, though the Town feed leaves it out (BP app game-card 42): the Friends tab, the Block Party tab's row
    /// and its week's faces, each once. Never one the feed has, one that's over, one you hid, or one no friend goes to.
    @MainActor
    func testAFriendsGameComesBackToFriendsAreGoing() throws {
        let now = dayStart.addingTimeInterval(8 * 3600)
        let teams = try JSONDecoder().decode(Game.self, from: Data(
            #"{"sport":"Hockey","teams":[{"name":"ROCORI"},{"name":"Sartell"}]}"#.utf8))
        func game(_ title: String, day: String = "2026-10-22", at time: String = "7 PM",
                  friends: [String] = ["Kim"]) -> FeedCardItem {
            var card = dayCard(title, day: day, at: time, friends: friends)
            card.game = teams
            return card
        }
        let cards = [dayCard("Live band", day: "2026-10-22", at: "8 PM"), game("In the feed", at: "6 PM")]
        let calendar = [game("Kim's game"), game("In the feed", at: "6 PM"), game("Over", day: "2026-10-21"),
                        game("Hidden"), game("Nobody's game", friends: []),
                        dayCard("Craft fair", day: "2026-10-22", at: "9 PM", friends: ["Kim"])]
            .compactMap { YouCalendar.event(from: $0) }
        let games = DailyEvent.friendGames(calendar, feed: cards, now: now, hidden: { $0.title == "Hidden" })
        XCTAssertEqual(games.map(\.title), ["Kim's game"])

        XCTAssertEqual(FriendsHomePage.going(cards + games, now: now).map(\.item.title), ["In the feed", "Kim's game"])
        let week = DailyWeek.days(from: now)
        let lists = DailyLists.make(day: week[0], week: week, now: now, picks: [], cards: cards,
                                    feed: cards.map(entry), friendGames: games, interests: ["watch_sports"],
                                    topic: nil, isGoing: { _ in false }, isHearted: { _ in false })
        XCTAssertEqual(lists.friendsGoing.map(\.id), ["In the feed", "Kim's game"])
        XCTAssertFalse(lists.suggestions.contains { $0.id == "Kim's game" }, "not twice on the page")
        XCTAssertFalse(lists.forYou.contains { $0.id == "Kim's game" }, "not twice on the page")
        XCTAssertEqual(DailyWeek.friendsGoing(in: cards + games)["2026-10-22"]?.map(\.name), ["Kim"], "her face once")
    }

    /// Each section leaves out what one above it shows, and what you follow is Following's alone,
    /// so nothing is on the page twice (SPEC.md, school-activities 03).
    @MainActor
    func testNothingShowsTwiceOnOnePage() {
        let lists = page(thursday(), at: dayStart.addingTimeInterval(8 * 3600), picks: ["Live jazz"])
        XCTAssertEqual(lists.events.map(\.id), ["Live jazz"])
        XCTAssertEqual(lists.following.compactMap(\.event.id), ["Latte art"])
        XCTAssertEqual(lists.friendsGoing.map(\.id), ["Trivia night"])
        XCTAssertEqual(lists.suggestions.map(\.id), ["Live band"])
        XCTAssertEqual(Set(lists.items.map(\.id)).count, lists.items.count)
    }

    /// Suggestions never offer what you hearted, as they never offer what you're Going to: a heart is
    /// a save (BP app inside-cards 16).
    @MainActor
    func testSuggestionsLeaveOutWhatYouHearted() {
        let now = dayStart.addingTimeInterval(8 * 3600)
        XCTAssertEqual(page(thursday(), at: now, picks: ["Live jazz"]).suggestions.map(\.id), ["Live band"])
        XCTAssertEqual(page(thursday(), at: now, picks: ["Live jazz"], hearted: ["Live band"]).suggestions.map(\.id), [])
    }

    /// A topic keeps only its own, in every section (daily-tab 19).
    @MainActor
    func testATopicKeepsOnlyItsOwn() {
        let now = dayStart.addingTimeInterval(8 * 3600)
        XCTAssertTrue(page(thursday(), at: now, picks: ["Live jazz"]).items.contains { !DailyTopic.matches($0, "live_music") })
        let music = page(thursday(), at: now, picks: ["Live jazz"], topic: "live_music")
        XCTAssertEqual(music.items.map(\.id), ["Live jazz", "Live band"])
        XCTAssertTrue(music.following.isEmpty)
    }

    /// A day picked in the week reads from its midnight: at 3 PM Thursday, Saturday's 9 AM is still to
    /// come in every section, and only Saturday's friends are going (daily-tab 21).
    @MainActor
    func testPickingSaturdayHidesNothingOfSaturday() {
        var club = dayCard("Run club", day: "2026-10-24", at: "9 AM")
        club.followed = "Run club"
        let cards = [dayCard("Market", day: "2026-10-24", at: "9 AM", friends: ["Kim"]),
                     dayCard("Jazz brunch", day: "2026-10-24", at: "10 AM"),
                     dayCard("Coffee tasting", day: "2026-10-24", at: "9 AM"), club,
                     dayCard("Trivia night", day: "2026-10-22", at: "6 PM", friends: ["Ana"])]
        let saturday = page(cards, at: dayStart.addingTimeInterval(15 * 3600), day: 2, picks: ["Jazz brunch"])
        XCTAssertEqual(saturday.events.map(\.id), ["Jazz brunch"])
        XCTAssertEqual(saturday.following.compactMap(\.event.id), ["Run club"])
        XCTAssertEqual(saturday.friendsGoing.map(\.id), ["Market"])
        XCTAssertEqual(saturday.suggestions.map(\.id), ["Coffee tasting"])
    }
}
