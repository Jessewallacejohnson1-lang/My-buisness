//
//  EventCalendarTests.swift
//  BlockPartyTests — Search's Event calendar (BP app five-tabs 10): a year one month at a time, how a month lays
//  out under its weekdays, the day order, the day card's arrows, which day a month lands on, and the model
//  keeping its list through a failed read.
//

import XCTest
@testable import BlockParty

@MainActor
final class EventCalendarTests: XCTestCase {
    /// A Town wall-clock moment, "2026-11-13 12:00".
    private func town(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Town.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    private func day(_ text: String) -> Date { town("\(text) 00:00") }

    private func row(_ id: String, _ date: String, _ time: String?, title: String? = nil) -> UpcomingEvent {
        UpcomingEvent(id: id, title: title ?? id, eventDate: date, startTime: time, location: "Klinefelter Park",
                      goingCount: 0, createdAt: "")
    }

    // MARK: Still on (data-audit 08)

    /// A show that runs many days is "Still on" each day after its first, to its last: an end at midnight is the day
    /// before, a band until 1 AM stays one day, and a show that began last month starts on the 1st. A day keeps its
    /// own Events apart.
    func testAShowIsStillOnEachDayAfterItsFirst() throws {
        func event(_ id: String, _ date: String, _ time: String?, until end: String, allDay: Bool = false) throws -> DailyEvent {
            var item = row(id, date, time)
            item.endAt = town(end)
            item.isAllDay = allDay
            return try XCTUnwrap(YouCalendar.event(from: item))
        }
        let drawings = try event("drawings", "2026-10-28", nil, until: "2026-12-15 00:00", allDay: true)
        let band = try event("band", "2026-12-05", "8:30 PM", until: "2026-12-06 01:00")
        let sale = try event("sale", "2026-12-05", nil, until: "2026-12-07 17:00", allDay: true)
        let mass = try event("mass", "2026-12-10", "8:30 AM", until: "2026-12-10 09:30")
        let still = EventCalendar.stillOn([drawings, band, sale, mass], from: day("2026-12-01"))
        XCTAssertEqual(try XCTUnwrap(drawings.when).lastDay, day("2026-12-14"))
        XCTAssertEqual(still[day("2026-12-01")]?.map(\.id), ["drawings"], "began last month: on from the 1st")
        XCTAssertEqual(still[day("2026-12-14")]?.map(\.id), ["drawings"])
        XCTAssertNil(still[day("2026-12-15")], "ends at midnight: the day before is its last")
        XCTAssertEqual(still[day("2026-12-06")]?.map(\.id), ["drawings", "sale"], "a band until 1 AM is one day")
        XCTAssertEqual(still[day("2026-12-07")]?.map(\.id), ["drawings", "sale"])
        XCTAssertNil(still[day("2026-12-05")]?.first { $0.id == "sale" }, "its first day is its own, not still on")
        XCTAssertEqual(still[day("2026-12-10")]?.map(\.id), ["drawings"], "a one-day Event is never still on")
        XCTAssertEqual(still.keys.count, 14)
    }

    /// The chip, the Event page and every "Until" give one last day (data-audit 09): a show to midnight Dec 15 is on to
    /// Dec 14, and a band until 1 AM is that night's.
    func testEveryUntilReadsOneLastDay() {
        let show = EventWhen(start: town("2026-10-28 10:00"), end: town("2026-12-15 00:00"), timed: true)
        XCTAssertEqual(show.lastDay, day("2026-12-14"))
        XCTAssertEqual(show.until(town("2026-12-06 12:00")), "Dec 14")
        XCTAssertEqual(show.until(town("2026-12-10 12:00")), "Mon")
        let band = EventWhen(start: town("2026-12-05 20:30"), end: town("2026-12-06 01:00"), timed: true)
        XCTAssertEqual(band.lastDay, day("2026-12-05"))
        XCTAssertEqual(band.until(band.start), "1 AM", "tonight's small hours, not tomorrow")
        XCTAssertEqual(band.until(town("2026-12-06 00:30")), "1 AM", "still tonight after midnight")
    }

    // MARK: The months

    /// This month and the 11 after it, each its 1st at Town midnight, across the new year.
    func testAYearFromThisMonth() {
        let months = EventCalendar.months(now: town("2026-11-13 12:00"))
        XCTAssertEqual(months.count, 12)
        XCTAssertEqual(months.first.map(Town.day), "2026-11-01")
        XCTAssertEqual(months.map(Town.day)[2], "2027-01-01")
        XCTAssertEqual(months.last.map(Town.day), "2027-10-01")
        // Late on the last night of a month is still that month in the Town.
        XCTAssertEqual(EventCalendar.months(now: town("2026-11-30 23:59")).first.map(Town.day), "2026-11-01")
    }

    /// The 1st sits under its weekday, weeks from Sunday: Nov 1 2026 is a Sunday, Jan 1 2027 a Friday.
    func testAMonthSitsUnderItsWeekdays() {
        let november = EventCalendar.grid(day("2026-11-01"))
        XCTAssertEqual(november.count, 30)
        XCTAssertEqual(november.first.flatMap { $0 }.map(Town.day), "2026-11-01")
        let january = EventCalendar.grid(day("2027-01-01"))
        XCTAssertEqual(january.prefix(5).filter { $0 == nil }.count, 5)
        XCTAssertEqual(january[5].map(Town.day), "2027-01-01")
        XCTAssertEqual(january.compactMap { $0 }.count, 31)
        // February 2027 has 28 days, the day the clocks change in March is one day.
        XCTAssertEqual(EventCalendar.grid(day("2027-02-01")).compactMap { $0 }.count, 28)
        XCTAssertEqual(EventCalendar.grid(day("2027-03-01")).compactMap { $0 }.map(Town.day)[13], "2027-03-14")
        XCTAssertEqual(EventCalendar.days(EventCalendar.months(now: town("2026-11-13 12:00"))).count, 365)
    }

    // MARK: The days

    /// By day, a day's timed Events soonest first, then its untimed ones, then by title.
    func testADaysEventsInOrder() {
        let events = EventCalendar.ordered([
            row("supper", "2026-11-14", "5 PM"), row("fair", "2026-11-14", nil),
            row("bingo", "2026-11-13", "7 PM"), row("coffee", "2026-11-14", "8 AM"),
            row("auction", "2026-11-14", "5 PM"),
        ].compactMap(YouCalendar.event(from:)))
        XCTAssertEqual(events.map(\.id), ["bingo", "coffee", "auction", "supper", "fair"])
    }

    // MARK: The day, ordered for you (BP app feed-learns 24)

    /// Saturday at 4:40 PM: one on now that fits you leads; one on now that doesn't ranks with the rest; the rest go by
    /// points, then the Going count; those already over go last, in the calendar's order.
    func testADayOrderedForYou() {
        var popular = row("popular", "2026-12-05", "8 PM")
        popular.goingCount = 9
        let events = EventCalendar.ordered([
            row("over-big", "2026-12-05", "9 AM"), row("over-small", "2026-12-05", "8 AM"),
            row("live-yours", "2026-12-05", "4 PM"), row("live-not", "2026-12-05", "3:30 PM"),
            row("tie", "2026-12-05", "7 PM"), popular, row("best", "2026-12-05", "9 PM"),
        ].compactMap(YouCalendar.event(from:)))
        let order = CalendarOrder(ranks: [
            "over-big": .init(points: 9, fits: true), "over-small": .init(points: 1, fits: false),
            "live-yours": .init(points: 2, fits: true), "live-not": .init(points: 3, fits: false),
            "tie": .init(points: 4, fits: false), "popular": .init(points: 4, fits: false),
            "best": .init(points: 8, fits: true),
        ], at: town("2026-12-05 16:40"))
        XCTAssertEqual(EventCalendar.forYou(events, order: order, now: order.at).map(\.id),
                       ["live-yours", "best", "popular", "tie", "live-not", "over-small", "over-big"])
    }

    /// At most three on now go first, the best of them; the others rank with the rest.
    func testAtMostThreeOnNowGoFirst() {
        let events = (1...4).map { row("live-\($0)", "2026-12-05", "4 PM") } + [row("evening", "2026-12-05", "8 PM")]
        let order = CalendarOrder(ranks: [
            "live-1": .init(points: 1, fits: true), "live-2": .init(points: 2, fits: true),
            "live-3": .init(points: 3, fits: true), "live-4": .init(points: 4, fits: true),
            "evening": .init(points: 5, fits: true),
        ], at: town("2026-12-05 16:30"))
        let days = events.compactMap(YouCalendar.event(from:))
        XCTAssertEqual(EventCalendar.forYou(days, order: order, now: order.at).map(\.id),
                       ["live-4", "live-3", "live-2", "evening", "live-1"])
    }

    /// Only what the Town feed leads with as live goes first (codebase-health-4 09; town-feed 41, 56): a timed Event
    /// that runs under 12 hours. A fair from 9 AM to 9 PM is on now, but ranks with the rest.
    func testOnlyWhatRunsUnderTwelveHoursGoesFirst() throws {
        func event(_ id: String, _ time: String, until end: String? = nil) throws -> DailyEvent {
            var item = row(id, "2026-12-05", time)
            item.endAt = end.map(town)
            return try XCTUnwrap(YouCalendar.event(from: item))
        }
        let events = [try event("fair", "9 AM", until: "2026-12-05 21:00"), try event("live", "4 PM"),
                      try event("evening", "8 PM")]
        let order = CalendarOrder(ranks: [
            "fair": .init(points: 0.5, fits: true), "live": .init(points: 2, fits: true),
            "evening": .init(points: 5, fits: true),
        ], at: town("2026-12-05 16:30"))
        XCTAssertTrue(events[0].isNow(order.at), "the fair is on now")
        XCTAssertEqual(EventCalendar.forYou(events, order: order, now: order.at).map(\.id), ["live", "evening", "fair"])
    }

    /// A day the order has none of (a past day, 15 days on, no read) keeps the calendar's order; an Event the order
    /// lacks comes after those it has; and the order's clock decides what is on and over, not the minute on screen.
    func testADayTheOrderDoesntCoverKeepsTheCalendarsOrder() {
        let events = EventCalendar.ordered([
            row("morning", "2026-12-05", "9 AM"), row("noon", "2026-12-05", "12 PM"), row("night", "2026-12-05", "8 PM"),
        ].compactMap(YouCalendar.event(from:)))
        let at = town("2026-12-05 08:00")
        XCTAssertEqual(EventCalendar.forYou(events, order: nil, now: at).map(\.id), ["morning", "noon", "night"])
        let other = CalendarOrder(ranks: ["elsewhere": .init(points: 9, fits: true)], at: at)
        XCTAssertEqual(EventCalendar.forYou(events, order: other, now: at).map(\.id), ["morning", "noon", "night"])
        let partial = CalendarOrder(ranks: ["night": .init(points: 2, fits: false), "noon": .init(points: 1, fits: false)],
                                    at: at)
        XCTAssertEqual(EventCalendar.forYou(events, order: partial, now: at).map(\.id), ["night", "noon", "morning"],
                       "morning, added since the read, comes after")
        XCTAssertEqual(EventCalendar.forYou(events, order: partial, now: town("2026-12-05 23:00")).map(\.id),
                       ["morning", "noon", "night"], "at 11 PM all three are over: the calendar's order")
    }

    /// A month at rest keeps the picked day when it's in it, else today, else its first day with Events, else its 1st.
    func testAMonthLandsOnOneOfItsDays() {
        let today = day("2026-11-13")
        let planned = ["2026-11-19", "2026-12-04", "2027-01-15"].map(day)
        func land(_ month: String, picked: String) -> String {
            Town.day(EventCalendar.settle(day(month), picked: day(picked), today: today, planned: planned))
        }
        XCTAssertEqual(land("2026-11-01", picked: "2026-11-19"), "2026-11-19")
        XCTAssertEqual(land("2026-11-01", picked: "2026-12-04"), "2026-11-13")
        XCTAssertEqual(land("2026-12-01", picked: "2026-11-19"), "2026-12-04")
        XCTAssertEqual(land("2027-03-01", picked: "2027-01-15"), "2027-03-01")
    }

    /// The pill opens with this month drawn, then the next two, not the year; a month once shown stays drawn, and so
    /// does every month a slide back to it passes (BP app tab-lag 02).
    func testOnlyMonthsASlideCanReachAreDrawn() {
        let months = EventCalendar.months(now: town("2026-11-13 12:00"))
        func drawn(_ shown: Int, _ furthest: Int, _ reach: Int = 2) -> [Date] {
            months.filter { EventCalendar.drawn($0, shown: months[shown], furthest: furthest, reach: reach, in: months) }
        }
        XCTAssertEqual(drawn(0, 0, 0), [months[0]])
        XCTAssertEqual(drawn(0, 0, 1), Array(months[0...1]))
        XCTAssertEqual(drawn(0, 0), Array(months[0...2]))
        XCTAssertEqual(drawn(4, 0), Array(months[0...6]))
        XCTAssertEqual(drawn(0, 6), Array(months[0...8]))
        XCTAssertTrue(EventCalendar.drawn(months[11], shown: months[11], furthest: 0, in: months))
    }

    /// The months drawn after the tap, a frame apart: the next month, then a second.
    func testTheCalendarDrawsItsReachInSteps() {
        XCTAssertEqual((0...4).map(EventCalendar.reach), [0, 1, 1, 2, 2])
    }

    /// A month not yet drawn stands in at its grid's height: five weeks for November 2026, six for May 2027, each a
    /// row of seven, the last filled out with blanks (what the fold keeps or folds, backlog 91).
    func testAMonthsStandInIsItsGridsHeight() {
        XCTAssertEqual(EventCalendar.gridHeight(day("2026-11-01")), 5 * CalendarMetric.week)
        XCTAssertEqual(EventCalendar.gridHeight(day("2027-05-01")), 6 * CalendarMetric.week)
        let december = EventCalendar.weeks(day("2026-12-01"))
        XCTAssertEqual(december.map(\.count), [7, 7, 7, 7, 7])
        XCTAssertEqual(december[3].compactMap { $0 }.map(Town.day).first, "2026-12-20", "the week of the 20th, from Sunday")
        XCTAssertEqual(december[4].compactMap { $0 }.count, 5, "Dec 27 to 31, then blanks")
    }

    // MARK: The day's list (backlog 91)

    private func event(_ id: String, _ date: String, _ time: String?, until end: String? = nil, interest: String? = nil,
                       title: String? = nil) throws -> DailyEvent {
        var item = row(id, date, time, title: title)
        item.endAt = end.map(town)
        item.interest = interest
        return try XCTUnwrap(YouCalendar.event(from: item))
    }

    /// A day lists its own Events first, then those Still on from before, "Until Dec 31", and "Last day" on its last.
    func testStillOnFollowsTheDaysOwnEvents() throws {
        let lights = try event("lights", "2026-11-27", "5 PM", until: "2026-12-31 22:00")
        let fair = try event("fair", "2026-12-18", "10 AM", until: "2026-12-20 16:00")
        let mass = try event("mass", "2026-12-20", "10 AM")
        let still = EventCalendar.stillOn([lights, fair, mass], from: day("2026-12-01"))
        let lines = EventCalendar.lines([mass], still: still[day("2026-12-20")] ?? [], on: day("2026-12-20"))
        XCTAssertEqual(lines.map(\.id), ["mass", "lights", "fair"])
        XCTAssertEqual(lines.map(\.time), [nil, "Until Dec 31", "Last day"])
        XCTAssertEqual(EventCalendar.lines([], still: [lights], on: day("2026-12-31")).map(\.time), ["Last day"])
    }

    /// A filter pick keeps only the Events its Interests take: Arts & music holds live music, never a Mass; no pick
    /// keeps all; the month's picks are the onboarding step's, in its order, each with an Event that month.
    func testAFilterPickKeepsOnlyItsInterests() throws {
        let band = try event("band", "2026-12-20", "8 PM", interest: "live_music")
        let mass = try event("mass", "2026-12-20", "10 AM", interest: "faith")
        let game = try event("game", "2027-01-08", "7 PM", interest: "watch_sports")
        let untagged = try event("plain", "2026-12-21", "9 AM")
        let arts = try XCTUnwrap(Interests.circles.first { $0.label == "Arts & music" })
        XCTAssertEqual([band, mass, untagged].filter { EventCalendar.fits($0, arts) }.map(\.id), ["band"])
        XCTAssertEqual([band, mass, untagged].filter { EventCalendar.fits($0, nil) }.count, 3)
        XCTAssertEqual(EventCalendar.picks([band, mass, game, untagged], in: day("2026-12-01")).map(\.label),
                       ["Faith & church", "Arts & music"], "the step's order; the January game isn't December's")
    }

    /// Search finds an Event in a later month and lists a show Still on for weeks once, at its own day, with its date.
    func testSearchFindsEveryUpcomingEventOnce() throws {
        let now = town("2026-12-20 12:00")
        let lights = try event("lights", "2026-12-22", "5 PM", until: "2027-01-31 22:00", title: "Sartell Lights")
        let skate = try event("skate", "2027-02-14", "6 PM", title: "Valentine Skate Night")
        let gone = try event("gone", "2026-12-12", "6 PM", title: "Skate with Santa")
        let all = EventCalendar.ordered([lights, skate, gone])
        let found = EventCalendar.search(all, for: " skate ", today: day("2026-12-20"), now: now)
        XCTAssertEqual(found.map(\.id), ["skate"], "the past one is gone")
        XCTAssertEqual(found.first?.time, "Feb 14 · 6 PM")
        let near = EventCalendar.search(all, for: "skate", today: day("2027-02-13"), now: town("2027-02-13 12:00"))
        XCTAssertEqual(near.first?.time, "Tomorrow · 6 PM", "the day's word, as every list (BP app break-it 43)")
        XCTAssertEqual(EventCalendar.search(all, for: "lights", today: day("2026-12-20"), now: now).map(\.id), ["lights"])
        XCTAssertEqual(EventCalendar.search(all, for: "  ", today: day("2026-12-20"), now: now).count, 0)
    }

    // MARK: The three edits (backlog 166)

    /// A filter on a day with none of its Events lists every one coming, soonest first, once at its own day with its
    /// day and time: one over, one that began before today and another kind's are left out. The count's words follow.
    func testAFilterWithNoneThatDayListsWhatsComing() throws {
        let now = town("2026-12-30 12:00")
        let band = try event("band", "2027-01-08", "8 PM", interest: "live_music")
        let craft = try event("craft", "2026-12-31", "1 PM", interest: "crafts")
        let show = try event("show", "2026-12-28", "9 AM", until: "2027-01-31 17:00", interest: "art_theater")
        let early = try event("early", "2026-12-30", "8 AM", until: "2026-12-30 09:00", interest: "live_music")
        let mass = try event("mass", "2026-12-31", "10 AM", interest: "faith")
        let arts = try XCTUnwrap(Interests.circles.first { $0.label == "Arts & music" })
        let coming = EventCalendar.coming(EventCalendar.ordered([band, craft, show, early, mass]), pick: arts,
                                          today: day("2026-12-30"), now: now)
        XCTAssertEqual(coming.map(\.id), ["craft", "band"])
        XCTAssertEqual(coming.map(\.time), ["Tomorrow · 1 PM", "Jan 8 · 8 PM"])
        XCTAssertEqual(EventCalendar.comingUp(coming.count), "2 coming up")
        let faith = try XCTUnwrap(Interests.circles.first { $0.label == "Faith & church" })
        XCTAssertEqual(EventCalendar.coming([band, craft], pick: faith, today: day("2026-12-30"), now: now).count, 0)
    }

    /// Each day from today wears its first photo no earlier day of that month shows: Mass's church photo repeats only
    /// on a day with no other, a photo saved under two names counts once, and a new month starts fresh. A day before
    /// today, or with no photo, wears none.
    func testEveryDayWearsAPhotoThatRepeatsOnlyWithNoOther() throws {
        func event(_ id: String, _ date: String, _ photo: String?) throws -> DailyEvent {
            var item = row(id, date, "8:30 AM")
            item.imageUrl = photo.map { "https://example.com/places/st-joseph/\($0).webp" }
            return try XCTUnwrap(YouCalendar.event(from: item))
        }
        let mass = "events/event-cdd9893be1", church = "church-jospehs-st/photo-cdd9893be1"
        let byDay: [Date: [DailyEvent]] = [
            day("2026-12-01"): [try event("past-mass", "2026-12-01", mass), try event("past-fair", "2026-12-01", "fair-1a")],
            day("2026-12-02"): [try event("today-mass", "2026-12-02", mass), try event("today-bingo", "2026-12-02", "bingo-2b")],
            day("2026-12-03"): [try event("mass-3", "2026-12-03", church), try event("choir", "2026-12-03", "choir-3c")],
            day("2026-12-04"): [try event("mass-4", "2026-12-04", mass), try event("no-photo", "2026-12-04", nil)],
            day("2026-12-05"): [try event("plain", "2026-12-05", nil)],
            day("2027-01-01"): [try event("jan-mass", "2027-01-01", mass), try event("jan-skate", "2027-01-01", "skate-4d")],
        ]
        let photos = EventCalendar.dayPhotos(byDay, today: day("2026-12-02"))
        func name(_ date: String) -> String? { photos[day(date)]?.deletingPathExtension().lastPathComponent }
        XCTAssertEqual(name("2026-12-02"), "event-cdd9893be1", "today walks first: nothing is shown yet, its first photo")
        XCTAssertEqual(name("2026-12-03"), "choir-3c", "the church under its other name is Mass: the choir shows")
        XCTAssertEqual(name("2026-12-04"), "event-cdd9893be1", "Mass is the day's only photo: it repeats")
        XCTAssertNil(photos[day("2026-12-05")], "a day with no photo wears none")
        XCTAssertNil(photos[day("2026-12-01")], "a day before today wears none")
        XCTAssertEqual(name("2027-01-01"), "event-cdd9893be1", "a new month starts fresh")
    }

    /// Apple's date picker offers today to the last day of the year shown, and only the month shown and the one
    /// before or after it ask for their days' photos.
    func testADayWearsItsListsTopPhoto() throws {
        func event(_ id: String, _ time: String, _ photo: String) throws -> DailyEvent {
            var item = row(id, "2026-12-31", time)
            item.imageUrl = "https://example.com/places/st-joseph/\(photo).webp"
            return try XCTUnwrap(YouCalendar.event(from: item))
        }
        let byDay = [day("2026-12-31"): [try event("mass", "8:30 AM", "church/photo-cdd9893be1"),
                                         try event("party", "10 PM", "events/event-ab12cd34ef")]]
        let order = CalendarOrder(ranks: ["mass": .init(points: 1, fits: false), "party": .init(points: 9, fits: true)],
                                  at: town("2026-12-31 08:00"))
        func name(_ order: CalendarOrder?) -> String? {
            EventCalendar.dayPhotos(byDay, today: day("2026-12-31"), order: order)[day("2026-12-31")]?
                .deletingPathExtension().lastPathComponent
        }
        XCTAssertEqual(name(nil), "photo-cdd9893be1", "no order: the calendar's first")
        XCTAssertEqual(name(order), "event-ab12cd34ef", "the reader's order puts the party on top: its photo")
        let a = try XCTUnwrap(URL(string: "https://x.com/a/cover.webp")), b = try XCTUnwrap(URL(string: "https://x.com/b/cover.webp"))
        XCTAssertNotEqual(EventCalendar.photoKey(a), EventCalendar.photoKey(b), "a name with no hash is its whole address")
    }

    func testThePickerRunsFromTodayToTheYearsEnd() {
        let months = EventCalendar.months(now: town("2026-12-30 12:00"))
        let range = EventCalendar.pickable(months, today: day("2026-12-30"))
        XCTAssertEqual(Town.day(range.lowerBound), "2026-12-30")
        XCTAssertEqual(Town.day(range.upperBound), "2027-11-30")
        XCTAssertTrue(EventCalendar.near(months[1], months[0], in: months))
        XCTAssertFalse(EventCalendar.near(months[2], months[0], in: months))
    }

    /// The list swipes to the next or last day with Events from today on, today and the picked day always among them.
    func testTheListSwipesBetweenDaysWithEvents() {
        let months = EventCalendar.months(now: town("2026-12-20 12:00"))
        let planned = ["2026-12-03", "2026-12-22", "2027-01-05"].map(day)
        let pages = EventCalendar.pages(planned, months: months, today: day("2026-12-20"), day: day("2026-12-24"))
        XCTAssertEqual(pages.map(Town.day), ["2026-12-20", "2026-12-22", "2026-12-24", "2027-01-05"])
    }

    /// What VoiceOver reads on a day, in Search's own words.
    func testSpokenDays() {
        XCTAssertEqual(EventCalendar.spoken(day("2026-11-13"), events: 3, today: true), "Today, Friday, November 13, 3 Events")
        XCTAssertEqual(EventCalendar.spoken(day("2026-11-14"), events: 1, today: false), "Saturday, November 14, 1 Event")
        XCTAssertEqual(EventCalendar.spoken(day("2026-11-15"), events: 0, today: false), "Sunday, November 15, nothing on")
        XCTAssertEqual(EventCalendar.spoken(day("2026-11-15"), events: nil, today: false), "Sunday, November 15")
    }

    /// The pill sits right after All, opens on Events when typed into, and the calendar's read decodes as cards.
    func testThePillAndItsRead() throws {
        XCTAssertEqual(SearchChip.allCases.prefix(2), [.all, .calendar])
        XCTAssertEqual(SearchChip.calendar.title, "Event calendar")
        XCTAssertEqual(SearchChip.calendar.resultKinds, [.event])
        let data = Data(#"[{"card": {"id": "a", "title": "Bingo night", "event_date": "2026-11-17", "start_time": "7 PM", "going_count": 2, "created_at": ""}}, {"card": null}]"#.utf8)
        let rows = try CommunityAPI.myGoingRows(from: data)
        XCTAssertEqual(rows.map(\.title), ["Bingo night"])
    }

    /// The calendar reads on past a full page (data-audit 08): one request answers at most 1,000 rows, and past that
    /// the latest dates went missing. A card that doesn't decode still counts as a row, so the next page starts after it.
    func testTheCalendarReadsEveryPage() async throws {
        var offsets: [String] = []
        let send = Supabase.Send { @MainActor request in
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let offset = Int(query.first { $0.name == "offset" }?.value ?? "") ?? 0
            offsets.append("\(offset)")
            let rows = (0..<5).dropFirst(offset).prefix(2).map {
                $0 == 1 ? #"{"card": null}"#
                    : #"{"card": {"id": "e\#($0)", "title": "E\#($0)", "event_date": "2026-12-1\#($0)", "start_time": null, "going_count": 0, "created_at": ""}}"#
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data("[\(rows.joined(separator: ","))]".utf8), response)
        }
        let events = try await CommunityAPI(Supabase(auth: FakeTokenProvider(), send: send)).getTownCalendar(page: 2)
        XCTAssertEqual(events.map(\.id), ["e0", "e2", "e3", "e4"])
        XCTAssertEqual(offsets, ["0", "2", "4"], "a short page is the last")
    }
}
