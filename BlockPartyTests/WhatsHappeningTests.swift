//
//  WhatsHappeningTests.swift
//  BlockPartyTests — the Town page's list (BP app backlog 102): the next 7 Town days, each its top 3 Events by the
//  Event calendar's order, shown by time; today's over Events dropped; a day with none left out; the day line's words.
//

import XCTest
@testable import BlockParty

@MainActor
final class WhatsHappeningTests: XCTestCase {
    private func town(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Town.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    private func day(_ text: String) -> Date { town("\(text) 00:00") }

    private func event(_ id: String, _ date: String, _ time: String?) -> DailyEvent {
        YouCalendar.event(from: UpcomingEvent(id: id, title: id, eventDate: date, startTime: time, location: "Klinefelter Park",
                                              goingCount: 0, createdAt: ""))!
    }

    private func calendar(_ events: [DailyEvent]) -> [Date: [DailyEvent]] {
        Dictionary(grouping: EventCalendar.ordered(events)) { EventCalendar.calendar.startOfDay(for: $0.starts) }
    }

    /// A day's top 3 by points, shown by time, untimed last; a fourth with fewer points stays off.
    func testEachDayShowsItsTopThreeByTime() {
        let events = [event("late", "2026-12-23", "9 PM"), event("early", "2026-12-23", "9 AM"),
                      event("noon", "2026-12-23", "12 PM"), event("allday", "2026-12-23", nil)]
        let order = CalendarOrder(ranks: ["late": .init(points: 5, fits: false), "early": .init(points: 1, fits: false),
                                          "noon": .init(points: 2, fits: false), "allday": .init(points: 9, fits: false)])
        let days = WhatsHappening.pick(calendar(events), order: order, now: town("2026-12-22 10:00"))
        XCTAssertEqual(days.map(\.day), [day("2026-12-23")], "today has none: left out")
        XCTAssertEqual(days.first?.events.map(\.id), ["noon", "late", "allday"], "early has the fewest points")
    }

    /// Today keeps only what isn't over; once all of it is, today goes.
    func testTodayDropsWhatIsOver() {
        let events = [event("morning", "2026-12-22", "9 AM"), event("evening", "2026-12-22", "7 PM")]
        let afternoon = WhatsHappening.pick(calendar(events), order: nil, now: town("2026-12-22 15:00"))
        XCTAssertEqual(afternoon.first?.events.map(\.id), ["evening"])
        XCTAssertTrue(WhatsHappening.pick(calendar(events), order: nil, now: town("2026-12-22 23:30")).isEmpty)
    }

    /// Seven Town days, today the first: the eighth stays off.
    func testSevenDays() {
        let events = (22...29).map { event("d\($0)", "2026-12-\($0)", "6 PM") }
        let days = WhatsHappening.pick(calendar(events), order: nil, now: town("2026-12-22 08:00"))
        XCTAssertEqual(days.flatMap { $0.events.map(\.id) }, (22...28).map { "d\($0)" })
    }

    /// A row under a dated day line says the time alone, whatever its day; Today's rows keep a dated line.
    func testRowsUnderADayLineSayTheTimeAlone() {
        let line = { (text: String, spoken: String) in
            TodaySection.timeAlone(FeedWhenLine(text: text, spoken: spoken), anyDay: true)
        }
        XCTAssertEqual(line("Sat, Dec 26 · 5 PM", "Saturday, December 26 at 5 PM"), FeedWhenLine(text: "5 PM", spoken: "5 PM"))
        XCTAssertEqual(line("Tomorrow · 5 PM · Kids", "Tomorrow at 5 PM, Kids").text, "5 PM · Kids")
        XCTAssertEqual(line("Today · 1 PM", "Today at 1 PM").text, "1 PM")
        XCTAssertEqual(line("Sat, Dec 26", "Saturday, December 26").text, "All day", "a day with no time, as the mock")
        XCTAssertEqual(line("Today", "Today").text, "Today")
        XCTAssertEqual(TodaySection.timeAlone(FeedWhenLine(text: "Sat, Dec 26 · 5 PM", spoken: "")).text, "Sat, Dec 26 · 5 PM")
    }

    /// "Today / Tuesday", "Tomorrow / Wednesday", then "Thursday / Dec 24".
    func testDayLineWords() {
        let now = town("2026-12-22 08:00")
        XCTAssertTrue(WhatsHappening.title(day("2026-12-22"), now: now) == ("Today", "Tuesday"))
        XCTAssertTrue(WhatsHappening.title(day("2026-12-23"), now: now) == ("Tomorrow", "Wednesday"))
        XCTAssertTrue(WhatsHappening.title(day("2026-12-24"), now: now) == ("Thursday", "Dec 24"))
    }
}
