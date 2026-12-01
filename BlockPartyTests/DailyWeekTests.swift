//
//  DailyWeekTests.swift
//  BlockPartyTests — the week at the top of Daily (BP app daily-tab 16): its seven Town days,
//  the day the page shows, the friends going each day, and the other days' reads.
//

import XCTest
@testable import BlockParty

final class DailyWeekTests: XCTestCase {
    /// 3 PM in St. Joseph on Wednesday, Oct 21 2026.
    private let wednesday = Date(timeIntervalSince1970: 1_792_612_800)

    /// Today and the six days after it, in the Town's time.
    func testTheWeekIsTodayAndTheSixDaysAfter() {
        let days = DailyWeek.days(from: wednesday)
        XCTAssertEqual(days.map(\.id), ["2026-10-21", "2026-10-22", "2026-10-23", "2026-10-24",
                                        "2026-10-25", "2026-10-26", "2026-10-27"])
        XCTAssertEqual(days.map(\.weekday), ["Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue"])
        XCTAssertEqual(days.map(\.number), ["21", "22", "23", "24", "25", "26", "27"])
        XCTAssertEqual(days[0].spokenWeekday, "Wednesday")
        XCTAssertEqual(days[0].start, Date(timeIntervalSince1970: 1_792_558_800), "midnight in St. Joseph")
    }

    /// 10:30 PM in St. Joseph is already Thursday in UTC: the week still starts on the Town's Wednesday.
    func testTheWeekRunsOnTheTownsClock() {
        let late = Date(timeIntervalSince1970: 1_792_639_800)
        XCTAssertEqual(DailyWeek.days(from: late).first?.id, "2026-10-21")
    }

    /// Across the end of daylight time (Nov 1), every day still starts at the Town's midnight.
    func testTheWeekKeepsItsMidnightsAcrossTheClockChange() {
        let days = DailyWeek.days(from: Date(timeIntervalSince1970: 1_793_379_600))
        XCTAssertEqual(days.map(\.id), ["2026-10-30", "2026-10-31", "2026-11-01", "2026-11-02",
                                        "2026-11-03", "2026-11-04", "2026-11-05"])
        XCTAssertEqual(days.map(\.number), ["30", "31", "1", "2", "3", "4", "5"])
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Town.timeZone
        XCTAssertTrue(days.allSatisfy { calendar.component(.hour, from: $0.start) == 0 })
        XCTAssertEqual(days[3].start.timeIntervalSince(days[2].start), 25 * 3600, "Nov 1 is 25 hours long")
    }

    /// The page shows the picked day, or today with none picked or once the picked day has gone by.
    func testThePageShowsThePickedDayUntilItGoesBy() {
        XCTAssertEqual(DailyWeek.shown(picked: nil, today: "2026-10-21"), "2026-10-21")
        XCTAssertEqual(DailyWeek.shown(picked: "2026-10-24", today: "2026-10-21"), "2026-10-24")
        XCTAssertEqual(DailyWeek.shown(picked: "2026-10-21", today: "2026-10-21"), "2026-10-21")
        XCTAssertEqual(DailyWeek.shown(picked: "2026-10-20", today: "2026-10-21"), "2026-10-21",
                       "past midnight, yesterday's pick gives way to today")
    }

    /// The week's photo circles (five-tabs 13): each day's first Event with a photo no day before it shows comes first,
    /// so a photo repeats only on a day with no other, one photo in two folders counting once; every Event stays, for
    /// the count; a day with none is empty; and before the calendar's read there is nothing.
    @MainActor
    func testEachDayShowsAPhotoTheWeekHasNotShownYet() throws {
        let days = Array(DailyWeek.days(from: wednesday).prefix(4))
        func event(_ id: String, _ day: DailyWeekDay, photo: String?) throws -> DailyEvent {
            var row = UpcomingEvent(id: id, title: id, eventDate: day.id, startTime: "9 AM", location: nil,
                                    goingCount: 0, createdAt: "")
            row.imageUrl = photo.map { "https://example.com/places/st-joseph/\($0).webp" }
            return try XCTUnwrap(YouCalendar.event(from: row))
        }
        let calendar: [Date: [DailyEvent]] = [
            days[0].start: [try event("a1", days[0], photo: "events/event-cdd9893be1"),
                            try event("a2", days[0], photo: "events/flyer-1ef0348726")],
            days[1].start: [try event("b1", days[1], photo: nil),
                            try event("b2", days[1], photo: "church-jospehs-st/photo-cdd9893be1"),
                            try event("b3", days[1], photo: "sals-bar/scene-bingo-night-d226c1a4a8")],
            days[3].start: [try event("d1", days[3], photo: "church-jospehs-st/photo-cdd9893be1"),
                            try event("d2", days[3], photo: nil)],
        ]
        XCTAssertNotNil(calendar[days[0].start]?.first?.photo, "a row's photo reaches the circle")
        let week = try XCTUnwrap(DailyWeek.photoFirst(days, in: calendar))
        XCTAssertEqual(week[days[0].id]?.map(\.id), ["a1", "a2"], "nothing shown yet: the day's first photo")
        XCTAssertEqual(week[days[1].id]?.map(\.id), ["b3", "b1", "b2"], "the church is shown already, from another folder: bingo comes first")
        XCTAssertEqual(week[days[2].id]?.map(\.id), [], "a day with nothing on")
        XCTAssertEqual(week[days[3].id]?.map(\.id), ["d1", "d2"], "the church is its only photo: it repeats")
        XCTAssertNil(DailyWeek.photoFirst(days, in: nil), "nothing before the calendar's read")
    }

    #if DEBUG
    /// Each friend shows once a day, in the Town feed's order; a card with no day adds nobody.
    @MainActor
    func testFriendsGoingIsEachFaceOnceADayInFeedOrder() {
        let sam = FeedFriend(name: "Sam", photo: nil)
        let ana = FeedFriend(name: "Ana", photo: nil)
        let kim = FeedFriend(name: "Kim", photo: nil)
        func card(_ id: String, day: String?, _ friends: [FeedFriend]) -> FeedCardItem {
            var item = event(id).item
            item.eventDate = day
            item.friendsGoing = friends
            return item
        }
        let friends = DailyWeek.friendsGoing(in: [
            card("a", day: "2026-10-24", [sam, ana]),
            card("b", day: "2026-10-24", [ana, kim]),
            card("c", day: "2026-10-25", []),
            card("d", day: nil, [kim]),
        ])
        XCTAssertEqual(friends["2026-10-24"], [sam, ana, kim])
        XCTAssertNil(friends["2026-10-25"])
        XCTAssertEqual(friends.count, 1)
    }

    /// Another day's pick is read once, again only after 10 minutes, and again at once for a new
    /// account; a failed read keeps what the day had, and a day never read shows nothing.
    @MainActor
    func testAnotherDaysPicksReadOnlyWhenItMatters() async {
        let days = DailyWeek.days(from: wednesday)
        let saturday = days[3]
        let pick = event("sat")
        var reads: [String] = []
        var fails = false
        let model = DailyDayPicks(read: { day in
            reads.append(day.id)
            if fails { throw URLError(.notConnectedToInternet) }
            return [pick]
        })
        await model.refresh(saturday, now: wednesday)
        await model.refresh(saturday, now: wednesday.addingTimeInterval(9 * 60))
        XCTAssertEqual(reads, ["2026-10-24"])
        XCTAssertEqual(model.picks["2026-10-24"]?.map(\.id), ["sat"])

        fails = true
        await model.refresh(saturday, now: wednesday.addingTimeInterval(10 * 60))
        XCTAssertEqual(reads.count, 2)
        XCTAssertEqual(model.picks["2026-10-24"]?.map(\.id), ["sat"], "a failed read keeps the pick")

        // Sunday has its own read; failing with nothing read yet, it shows nothing and reads again.
        await model.refresh(days[4], now: wednesday)
        XCTAssertEqual(model.picks["2026-10-25"]?.count, 0)
        fails = false
        await model.refresh(days[4], now: wednesday)
        XCTAssertEqual(model.picks["2026-10-25"]?.map(\.id), ["sat"])

        model.accountChanged()
        await model.refresh(saturday, now: wednesday.addingTimeInterval(11 * 60))
        XCTAssertEqual(reads.count, 5)
    }

    /// A read called off (Daily left mid-read) leaves the day loading, not empty, and it reads again.
    @MainActor
    func testACalledOffReadLeavesTheDayLoading() async {
        let saturday = DailyWeek.days(from: wednesday)[3]
        var reads = 0
        let model = DailyDayPicks(read: { _ in
            reads += 1
            try await Task.sleep(for: .seconds(30))
            return []
        })
        let leaving = Task { await model.refresh(saturday, now: wednesday) }
        leaving.cancel()
        await leaving.value
        XCTAssertNil(model.picks["2026-10-24"], "still loading, so Daily shows paper, not the empty slot")
        let again = Task { await model.refresh(saturday, now: wednesday) }
        again.cancel()
        await again.value
        XCTAssertEqual(reads, 2, "a called-off read doesn't count as read")
    }

    /// Another day's chip counts calendar days from now, as people do; today's still counts hours.
    @MainActor
    func testAnotherDaysChipCountsDays() {
        let days = DailyWeek.days(from: wednesday)
        func at(_ day: Int, _ hour: Double) -> DailyEvent {
            DailyEvent.sample(id: "e", title: "Plant Bingo", host: "Milk & Honey Ciders", photo: "farmers-market",
                              place: "Milk & Honey Ciders", starts: days[day].start.addingTimeInterval(hour * 3600),
                              ends: days[day].start.addingTimeInterval((hour + 1) * 3600), category: .food, description: "")
        }
        XCTAssertEqual(at(0, 19).startsLabel(now: wednesday), "In 4 hours")
        XCTAssertEqual(at(1, 9).startsLabel(now: wednesday), "Tomorrow", "Thursday 9 AM, 18 hours away")
        XCTAssertEqual(at(3, 16).startsLabel(now: wednesday), "In 3 days", "Saturday 4 PM")
    }

    /// Another day's poster says its day short, the week above naming the date (Jesse at daily-tab
    /// 18's Check-in 1); today's keeps the Town feed's words.
    @MainActor
    func testAnotherDaysPosterSaysItsDayShort() {
        let days = DailyWeek.days(from: wednesday)
        func at(_ day: Int, _ hour: Double) -> DailyEvent {
            DailyEvent.sample(id: "e", title: "Plant Bingo", host: "Milk & Honey Ciders", photo: "farmers-market",
                              place: "Milk & Honey Ciders", starts: days[day].start.addingTimeInterval(hour * 3600),
                              ends: days[day].start.addingTimeInterval((hour + 1) * 3600), category: .food, description: "")
        }
        // Foundation puts a narrow no-break space before AM and PM.
        func line(_ event: DailyEvent) -> String? { event.dayLine(now: wednesday)?.replacingOccurrences(of: "\u{202F}", with: " ") }
        XCTAssertNil(line(at(0, 19)), "today's says Tonight · 7 PM, as on Town")
        XCTAssertEqual(line(at(1, 9.5)), "Thu · 9:30 AM", "tomorrow is named by its day too")
        XCTAssertEqual(line(at(3, 16)), "Sat · 4 PM")
        var allDay = at(3, 0)
        allDay.timed = false
        XCTAssertEqual(line(allDay), "Saturday", "no clock: the whole day's name")
    }

    private func event(_ id: String) -> DailyEvent {
        DailyEvent.sample(id: id, title: "Plant Bingo", host: "Milk & Honey Ciders", photo: "farmers-market",
                          place: "Milk & Honey Ciders", starts: wednesday, ends: wednesday.addingTimeInterval(3600),
                          category: .food, description: "")
    }
    #endif
}
