//
//  SearchOpeningTests.swift
//  Search's All page under the map (BP app backlog 75): who the friends row shows, which Events For you's big cards
//  show, and Popular this weekend's order. November 2026: the 3rd is a Tuesday, the 6th to the 8th a weekend.
//

import XCTest
@testable import BlockParty

final class SearchOpeningTests: XCTestCase {
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Town.gregorian.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func card(_ id: String, day: Int = 3, time: String? = "6 PM", going: Int = 0, friends: [String] = [],
                      photo: Bool = true) -> FeedCardItem {
        var item = FeedCardItem(id: id, title: id, dateChip: "", metaLine: "",
                                image: photo ? .eventPhoto(URL(string: "https://x/\(id).webp")!) : .fallback,
                                recurrence: nil, goingCount: going, goingAvatars: [], likeCount: 0, isLiked: false,
                                isJoined: false, eventDate: String(format: "2026-11-%02d", day), startTime: time,
                                allDay: time == nil, cancelled: false, game: nil, createdAt: nil)
        item.friendsGoing = friends.map { FeedFriend(name: $0, photo: nil) }
        return item
    }

    private func events(_ cards: [FeedCardItem]) -> [DailyEvent] { cards.compactMap { YouCalendar.event(from: $0) } }

    private func order(_ ranks: [String: (Double, Bool)]) -> CalendarOrder {
        CalendarOrder(ranks: ranks.mapValues { CalendarOrder.Rank(points: $0.0, fits: $0.1) })
    }

    // MARK: Friends are going

    /// Each friend once, at their soonest Going, soonest first; nobody Going gives no friends, so Suggested for you
    /// takes the row.
    func testEachFriendOnceAtTheirSoonestPlan() {
        let going = events([card("Bingo", day: 5, time: "7 PM", friends: ["Kate", "Tom"]),
                            card("Lunch", day: 4, time: "12 PM", friends: ["Kate"]),
                            card("Concert", day: 8, time: "2 PM", friends: ["Maya", "Tom"])])
        let plans = SearchOpening.friends(going)
        XCTAssertEqual(plans.map(\.friend.name), ["Kate", "Tom", "Maya"])
        XCTAssertEqual(plans.map(\.event.item.title), ["Lunch", "Bingo", "Concert"], "each at their soonest plan")
        XCTAssertTrue(SearchOpening.friends(events([card("Alone", day: 5)])).isEmpty)
    }

    // MARK: For you

    /// Today's Events that fit you, soonest first, only those with a photo; three or more fit, no others join them.
    func testForYouIsTodaysEventsThatFitSoonestFirst() {
        let cards = [card("Late", time: "8 PM"), card("Noon", time: "12 PM"), card("Two", time: "2 PM"),
                     card("Other", time: "1 PM"), card("NoPhoto", time: "3 PM", photo: false),
                     card("Tomorrow", day: 4, time: "9 AM")]
        let fits = order(["Late": (1, true), "Noon": (2, true), "Two": (3, true), "Other": (9, false),
                          "NoPhoto": (5, true), "Tomorrow": (5, true)])
        XCTAssertEqual(SearchOpening.forYou(cards, order: fits, now: at(3, 10)).map(\.item.title), ["Noon", "Two", "Late"])
    }

    /// Fewer than three fit: the day's others fill in, the reader's best first, and the cards stay soonest first.
    func testForYouFillsToThree() {
        let cards = [card("Fits", time: "10 AM"), card("Good", time: "11 AM"), card("Best", time: "12 PM"),
                     card("Meh", time: "1 PM")]
        let one = order(["Fits": (1, true), "Good": (5, false), "Best": (9, false), "Meh": (1, false)])
        XCTAssertEqual(SearchOpening.forYou(cards, order: one, now: at(3, 9)).map(\.item.title), ["Fits", "Good", "Best"])
        XCTAssertEqual(SearchOpening.forYou(cards, order: nil, now: at(3, 9)).count, 3, "no order read: the day's three")
    }

    /// Once today's last Event has started, tomorrow's.
    func testForYouTurnsToTomorrowOnceTodaysLastHasStarted() {
        let cards = [card("Six", time: "6 PM"), card("HalfSix", time: "6:30 PM"),
                     card("Morning", day: 4, time: "9 AM"), card("Brunch", day: 4, time: "10 AM"),
                     card("Friday", day: 6, time: "9 AM")]
        XCTAssertEqual(SearchOpening.forYou(cards, order: nil, now: at(3, 17)).map(\.item.title), ["Six", "HalfSix"])
        XCTAssertEqual(SearchOpening.forYou(cards, order: nil, now: at(3, 19)).map(\.item.title), ["Morning", "Brunch"])
    }

    /// An Event on now stays among today's while a later one is still to start; ten cards at most.
    func testForYouKeepsWhatIsOnNowAndShowsTenAtMost() {
        var on = card("On", time: "9 AM")
        on.endAt = at(3, 12)
        let cards = [on] + (0..<12).map { card("E\($0)", time: "\(1 + $0 % 9) PM") }
        let all = order(Dictionary(uniqueKeysWithValues: cards.map { ($0.id, (1.0, true)) }))
        let shown = SearchOpening.forYou(cards, order: all, now: at(3, 10))
        XCTAssertEqual(shown.first?.item.title, "On", "on now, so soonest")
        XCTAssertEqual(shown.count, SearchOpening.rowMost)
    }

    /// Nothing today or tomorrow, or nothing this weekend: the row goes, and the next moves up.
    func testEmptyDaysLeaveNoCards() {
        let later = [card("Next week", day: 10, time: "6 PM", going: 9)]
        XCTAssertTrue(SearchOpening.forYou(later, order: nil, now: at(3, 10)).isEmpty)
        XCTAssertTrue(SearchOpening.popular(later, without: [], now: at(3, 10)).isEmpty)
    }

    // MARK: Popular this weekend

    /// This weekend, Friday to Sunday's end; Monday to Thursday, the coming one.
    func testTheWeekend() {
        XCTAssertEqual(SearchOpening.weekend(at(3, 10)), at(6, 0) ..< at(9, 0), "Tuesday: the coming weekend")
        XCTAssertEqual(SearchOpening.weekend(at(6, 8)), at(6, 0) ..< at(9, 0), "Friday")
        XCTAssertEqual(SearchOpening.weekend(at(7, 15)), at(6, 0) ..< at(9, 0), "Saturday")
        XCTAssertEqual(SearchOpening.weekend(at(8, 9)), at(6, 0) ..< at(9, 0), "Sunday")
        XCTAssertEqual(SearchOpening.weekend(at(9, 9)), at(13, 0) ..< at(16, 0), "Monday: next weekend")
    }

    /// Most Going first, ties soonest first; never one For you shows, one with no photo, one outside the weekend, one
    /// that began before it or one that's over.
    func testPopularIsMostGoingFirst() {
        let cards = [card("Fri", day: 6, time: "6 PM", going: 5), card("Kiss", day: 7, time: "1 PM", going: 38),
                     card("Sun", day: 8, time: "2 PM", going: 24), card("SatAM", day: 7, time: "9 AM", going: 24),
                     card("Monday", day: 9, time: "6 PM", going: 100), card("Thursday", day: 5, time: "6 PM", going: 50),
                     card("Flyerless", day: 7, time: "6 PM", going: 70, photo: false)]
        XCTAssertEqual(SearchOpening.popular(cards, without: [], now: at(3, 10)).map(\.item.title),
                       ["Kiss", "SatAM", "Sun", "Fri"])
        XCTAssertEqual(SearchOpening.popular(cards, without: ["Kiss"], now: at(3, 10)).map(\.item.title),
                       ["SatAM", "Sun", "Fri"], "never one For you already shows")
        var session = card("Session", day: 2, time: "9 AM", going: 90)
        session.endAt = at(20, 17)
        XCTAssertFalse(SearchOpening.popular(cards + [session], without: [], now: at(7, 10)).contains { $0.item.title == "Session" },
                       "on all weekend, but it began on Monday")
        XCTAssertEqual(SearchOpening.popular(cards, without: [], now: at(7, 14)).map(\.item.title), ["Kiss", "Sun"],
                       "Saturday afternoon: Friday's and the morning's are over")
    }
}
