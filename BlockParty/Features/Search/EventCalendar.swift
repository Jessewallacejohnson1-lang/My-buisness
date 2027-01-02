//
//  EventCalendar.swift
//  Block Party — the Event calendar (BP app five-tabs 10; made simpler in backlog 91): a year of the Town's public
//  Events, one month at a time (`get_town_calendar`). The month swipes, with three glass buttons on its right (Today,
//  the Interest filter, search); a press on the month's name opens Apple's date picker (BP app backlog 166). Each day
//  from today with Events wears a photo, the picked one ringed. Under a hairline, the picked day's Events as one list,
//  its own and then those Still on from before, swiped day to day; a filter with none that day lists what's coming.
//  As the list scrolls up the month folds to the picked week.
//
//  Reference: Partiful's Discover calendar (BP app `docs/plans/ui-review/assets/34-event-calendar/partiful.jpg`), in
//  the mock Jesse approved (https://claude.ai/artifact/K9QpbWXxVmLBMfmWKFPacE, `references/calendar-simpler/`).
//  Jesse, 2026-12-20: "yes" to the photo on the picked day alone, no arrows and Still on in the list; "add three glass
//  buttons on the top right"; "yes to both" (the filter takes the Interests; search finds every upcoming Event).
//  Jesse, 2026-12-30 (backlog 166, mock https://claude.ai/artifact/6yuZtmgbbYpB888iFwEo3M, BP app
//  `references/calendar-edits/`): "lets you select a date", "pictures show for every date", and for a filter with
//  nothing that day "chronological order of all those events coming up aswell as telling how much"; "yes i agree to
//  all" (the month's name opens the picker, as Partiful's; photos from today; the list runs the whole year).
//

import SwiftUI

/// Sizes from the approved mock (backlog 91), drawn at 1 pt to the CSS pixel.
enum CalendarMetric {
    /// The month's row: "December" and the three glass buttons, 20 pt in from each edge.
    static let monthRow: CGFloat = 46
    static let side: CGFloat = 20
    /// Today, the filter and search: Apple's glass, 38 pt tall, 8 pt apart.
    static let tool: CGFloat = 38
    static let toolGap: CGFloat = 8
    static let todaySide: CGFloat = 15
    static let toolGlyph: CGFloat = 17
    /// The small arrow after the month's name, as Partiful's, and Apple's date picker it opens (the mock's, backlog 166).
    static let monthArrow: CGFloat = 13
    static let monthArrowGap: CGFloat = 6
    static let pickerWidth: CGFloat = 320
    static let pickerPad: CGFloat = 10
    /// "None this day · 95 coming up", over a filter's coming Events.
    static let comingTop: CGFloat = 2
    static let comingBottom: CGFloat = 8
    /// The search field's magnifier, its inset and the gap to Cancel.
    static let fieldIconLead: CGFloat = 12
    static let fieldIconGap: CGFloat = 8
    static let cancelGap: CGFloat = 12
    /// The weekdays and the weeks sit 12 pt in; a week is 46 pt, its day a 38 pt disc in a 44 pt tap.
    static let gridSide: CGFloat = 12
    static let weekdaysBottom: CGFloat = 4
    static let week: CGFloat = 46
    static let disc: CGFloat = 38
    static let dayTap: CGFloat = 44
    /// The picked day's ring: 2 pt of the page, then 2 pt of ink, outside its disc.
    static let ring: CGFloat = 2
    /// The dark wash over the picked day's photo.
    static let photoWash: Double = 0.34
    /// How far the day's list scrolls before the month folds to its week; back at 0 it opens.
    static let foldAt: CGFloat = 6
    /// The hairline under the month, and the day's line under it.
    static let hairlineTop: CGFloat = 6
    static let dayLineTop: CGFloat = 14
    static let dayLineBottom: CGFloat = 6
    static let emptyTop: CGFloat = 40
    /// The rows: Partiful's in BP's words, the photo 20 pt in and the heart's circle 18 pt from the edge.
    static let rowPhoto: CGFloat = 56
    static let rowGap: CGFloat = 14
    static let rowLead: CGFloat = 16
    static let rowTrail: CGFloat = 6
    static let listTrail: CGFloat = 11
    static let rowVertical: CGFloat = 8
    static let rowLines: CGFloat = 3
    static let heartCircle: CGFloat = 30
    static let heart: CGFloat = 15
    static let skeletonRows = 2
}

/// The reader's order for the calendar's next 14 Town days (BP app feed-learns 24, `get_calendar_order`): each Event's
/// care points from the Town feed's recipe and whether it fits them, by Event id, and when it was read.
struct CalendarOrder {
    struct Rank {
        var points: Double
        var fits: Bool
    }
    var ranks: [String: Rank]
    var at = Date.now
}

/// One row of a day's list: the Event and its time line, nil for its own ("6 PM"), "Until Dec 31" or "Last day" for
/// one Still on from before, "Dec 22 · 6 PM" for a search's.
struct CalendarLine: Identifiable {
    let event: DailyEvent
    let time: String?
    var id: String { event.id }
}

/// The calendar's rules: which months, how a month lays out, which day a move lands on, what a day lists. Pure, so the
/// tests drive it with fixed dates.
enum EventCalendar {
    /// A year, one month at a time (Jesse, 2026-11-13): this month and the 11 after it.
    static let monthsShown = 12

    static var calendar: Calendar { YouCalendar.calendar }

    /// Town midnight on the 1st of the month `date` falls in.
    static func month(of date: Date) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? calendar.startOfDay(for: date)
    }

    /// The 1st of `now`'s month and of each of the 11 after it.
    static func months(now: Date) -> [Date] {
        let first = month(of: now)
        return (0..<monthsShown).compactMap { calendar.date(byAdding: .month, value: $0, to: first) }
    }

    /// The month as the grid lays it out, weeks from Sunday: a blank (nil) for each weekday before the 1st,
    /// then every day.
    static func grid(_ month: Date) -> [Date?] {
        let first = self.month(of: month)
        let lead = calendar.component(.weekday, from: first) - calendar.firstWeekday
        let count = calendar.range(of: .day, in: .month, for: first)?.count ?? 0
        let days: [Date?] = (0..<count).map { calendar.date(byAdding: .day, value: $0, to: first) }
        return Array(repeating: nil, count: (lead + 7) % 7) + days
    }

    /// The grid as its weeks, seven each, the last filled out with blanks: what the fold keeps or folds.
    static func weeks(_ month: Date) -> [[Date?]] {
        let days = grid(month)
        let cells = days + Array(repeating: nil, count: (7 - days.count % 7) % 7)
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }

    /// A week of days, Sunday first: the weekday names over a grid ("Sun" … "Sat").
    static var week: [Date] {
        grid(month(of: Date())).compactMap { $0 }.prefix(7)
            .sorted { calendar.component(.weekday, from: $0) < calendar.component(.weekday, from: $1) }
    }

    /// Every day of the months, in order.
    static func days(_ months: [Date]) -> [Date] {
        months.flatMap { grid($0).compactMap { $0 } }
    }

    /// A day's Events in the reader's order (BP app feed-learns 24; Jesse, 2026-12-05): up to 3 on now that fit them
    /// first (what the Town feed leads with as live, `leadsNow`), then the rest by points, then the Going count, then
    /// the calendar's order; those already over last, in the calendar's order. A day the order has none of (past days, 15 days on, a failed read) keeps the calendar's
    /// order, and an Event it lacks (added since the read) comes after those it has. `now` is the order's read time,
    /// so rows move only with a new read, never under a finger.
    static func forYou(_ events: [DailyEvent], order: CalendarOrder?, now: Date) -> [DailyEvent] {
        guard let ranks = order?.ranks, events.contains(where: { ranks[$0.id] != nil }) else { return events }
        typealias Row = (at: Int, event: DailyEvent, points: Double)
        let rows: [Row] = events.enumerated().map { ($0.offset, $0.element, ranks[$0.element.id]?.points ?? -1) }
        let best = { (a: Row, b: Row) in
            (a.points, a.event.item.goingCount, -a.at) > (b.points, b.event.item.goingCount, -b.at)
        }
        let over = rows.filter { $0.event.isOver(now) }
        let first = rows.filter { !$0.event.isOver(now) && $0.event.leadsNow(now) && ranks[$0.event.id]?.fits == true }
            .sorted(by: best).prefix(3)
        let firstAt = Set(first.map(\.at))
        let rest = rows.filter { !$0.event.isOver(now) && !firstAt.contains($0.at) }.sorted(by: best)
        return (Array(first) + rest + over).map(\.event)
    }

    /// The read's Events in the calendar's order: by day, a day's timed Events soonest first and then its
    /// untimed ones, then by title.
    static func ordered(_ events: [DailyEvent]) -> [DailyEvent] {
        events.sorted {
            (calendar.startOfDay(for: $0.starts), $0.timed ? 0 : 1, $0.starts, $0.item.title)
                < (calendar.startOfDay(for: $1.starts), $1.timed ? 0 : 1, $1.starts, $1.item.title)
        }
    }

    /// The day picked once `month` comes to rest: the picked day when it's in that month, else today when it
    /// is, else the month's first day with Events, else its 1st. So the list always shows a day of the month
    /// on screen (the plan's review).
    static func settle(_ month: Date, picked: Date, today: Date, planned: [Date]) -> Date {
        let first = self.month(of: month)
        let inMonth = { (day: Date) in self.month(of: day) == first }
        if inMonth(picked) { return picked }
        if inMonth(today) { return today }
        return planned.first(where: inMonth) ?? first
    }

    /// The days the list swipes between (backlog 91, as the day card's old arrows stepped): from today, every day
    /// with Events, today and the day picked. A day picked before today (the Friends tab's week) stays a page.
    static func pages(_ planned: [Date], months: [Date], today: Date, day: Date) -> [Date] {
        let has = Set(planned)
        return days(months).filter { ($0 >= today && has.contains($0)) || $0 == today || $0 == day }
    }

    /// Whether the month pager draws `page`: the month shown, and with a `reach` every month up to that many past
    /// the furthest one shown (`furthest`, an index into `months`, or `shown` when that is further), so every month
    /// a slide can pass is there (tab-lag 02).
    static func drawn(_ page: Date, shown: Date, furthest: Int, reach: Int = 2, in months: [Date]) -> Bool {
        let index = months.firstIndex(of: page) ?? 0, at = months.firstIndex(of: shown) ?? 0
        return index == at || reach > 0 && index <= max(furthest, at) + reach
    }

    /// How many months past the one on screen the calendar draws as `step` goes from 0 (the tap) to 4 (all), a part a
    /// frame apart, so no frame builds more than a month's grid (tab-lag 02). The day's list builds lazily.
    static func reach(_ step: Int) -> Int {
        step >= 3 ? 2 : step >= 1 ? 1 : 0
    }

    /// How tall `month`'s grid stands, its weeks of days: a month drawn as nothing until it comes near takes the room
    /// its grid will (tab-lag 02).
    static func gridHeight(_ month: Date) -> CGFloat {
        CGFloat(weeks(month).count) * CalendarMetric.week
    }

    /// The Events still on each day after their first, from `first` up to `monthsShown` months on (data-audit 08,
    /// APP-03; Jesse, 2026-12-05). Each day's own Events, and its photo, stay its own.
    static func stillOn(_ events: [DailyEvent], from first: Date) -> [Date: [DailyEvent]] {
        let end = calendar.date(byAdding: .month, value: monthsShown, to: first) ?? first
        var days: [Date: [DailyEvent]] = [:]
        for event in events {
            guard let when = event.when else { continue }
            let last = min(when.lastDay, end)
            var day = max(calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: when.start)) ?? last, first)
            while day <= last {
                days[day, default: []].append(event)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        return days
    }

    /// A day's list (backlog 91): its own Events as they come, then those Still on from before, "Until Dec 31", or
    /// "Last day" on their last (`EventWhen.lastDay`; the database's `get_town_calendar` counts it the same way).
    static func lines(_ own: [DailyEvent], still: [DailyEvent], on day: Date) -> [CalendarLine] {
        own.map { CalendarLine(event: $0, time: nil) } + still.map { event in
            let last = event.when?.lastDay
            return CalendarLine(event: event, time: last == day ? "Last day" : last.map { "Until " + Town.format($0, "MMMd") })
        }
    }

    /// Whether `event` fits the filter's pick: its Interest is one the pick saves (Jesse, 2026-12-20: the Interests a
    /// person picks in onboarding). No pick: all Events.
    static func fits(_ event: DailyEvent, _ pick: InterestPick?) -> Bool {
        guard let pick else { return true }
        return Interests.ofEvent([event.item.interest].compactMap { $0 }).contains(where: pick.ids.contains)
    }

    /// The filter's picks for `month`: the onboarding step's Interest circles, in its order, that at least one of the
    /// month's own Events fits.
    static func picks(_ events: [DailyEvent], in month: Date) -> [InterestPick] {
        let first = self.month(of: month)
        let shown = events.filter { self.month(of: $0.starts) == first }
        return Interests.circles.filter { pick in shown.contains { fits($0, pick) } }
    }

    /// Search (Jesse, 2026-12-20: "every upcoming Event"): each Event from today on whose title holds the words, at
    /// its own day only (never a Still on repeat), soonest first; none for no words.
    static func search(_ events: [DailyEvent], for words: String, today: Date, now: Date) -> [CalendarLine] {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return [] }
        return upcoming(events.filter { $0.item.title.localizedStandardContains(words) }, today: today, now: now)
    }

    /// What a filter's pick shows on a day with none of its Events (BP app backlog 166; Jesse, 2026-12-30:
    /// "chronological order of all those events coming up"): every Event from today on that fits the pick, through the
    /// whole year, at its own day only, soonest first, timed as search's.
    static func coming(_ events: [DailyEvent], pick: InterestPick, today: Date, now: Date) -> [CalendarLine] {
        upcoming(events.filter { fits($0, pick) }, today: today, now: now)
    }

    /// Those of `events` from today on that aren't over, in their order, each with its day and time ("Jan 6 · 9 AM").
    private static func upcoming(_ events: [DailyEvent], today: Date, now: Date) -> [CalendarLine] {
        events.filter { $0.starts >= today && !$0.isOver(now) }
            .map { CalendarLine(event: $0, time: $0.ownWhen.listDay(now) + " · " + $0.startTime(now: now)) }
    }

    /// How many are coming, after "None this day · " (Jesse, 2026-12-30: "telling how much of those events are coming
    /// up"): "95 coming up".
    static func comingUp(_ count: Int) -> String { "\(count) coming up" }

    /// The photo each day from `today` wears (BP app backlog 166; Jesse, 2026-12-30: "pictures show for every date"):
    /// the day's first Event, in its list's order (`forYou`, so the picked day wears its top row's photo), with a photo
    /// no earlier day of that month shows, so a photo repeats only on a day with no other (Jesse, five-tabs 15: "i dont
    /// want reapeting photos on calender unless its our only option"). Each month walks from today and starts fresh. A
    /// day before today, or with no photo, has none; a place's cover is no photo of an Event (Jesse, 2027-01-01, town-feed
    /// 111), so a day with only those keeps its number alone.
    static func dayPhotos(_ byDay: [Date: [DailyEvent]], today: Date, order: CalendarOrder? = nil) -> [Date: URL] {
        var shown: [Date: Set<String>] = [:]
        var photos: [Date: URL] = [:]
        for day in byDay.keys.filter({ $0 >= today }).sorted() {
            let month = self.month(of: day)
            let own = forYou(byDay[day] ?? [], order: order, now: order?.at ?? today).compactMap(\.squarePhoto)
            guard let photo = own.first(where: { !shown[month, default: []].contains(photoKey($0)) }) ?? own.first
            else { continue }
            shown[month, default: []].insert(photoKey(photo))
            photos[day] = photo
        }
        return photos
    }

    /// A photo's own name, the hash our storage ends each file with, so one photo copied into an Event's folder counts
    /// once: Mass's "events/event-cdd9893be1.webp" is the church's "photo-cdd9893be1.webp". A name without such a hash
    /// (8 or more hex letters after its last "-") is its whole address, so "a/cover.webp" and "b/cover.webp" stay two.
    static func photoKey(_ url: URL) -> String {
        let hash = url.deletingPathExtension().lastPathComponent.split(separator: "-").last.map(String.init) ?? ""
        return hash.count >= 8 && hash.allSatisfy(\.isHexDigit) ? hash : url.absoluteString
    }

    /// Whether `page` is the month shown or the one before or after it: the months whose days ask for their photos
    /// (a year of them at once kept the month on screen waiting behind the rest, five-tabs 15).
    static func near(_ page: Date, _ shown: Date, in months: [Date]) -> Bool {
        guard let a = months.firstIndex(of: page), let b = months.firstIndex(of: shown) else { return page == shown }
        return abs(a - b) <= 1
    }

    /// The days Apple's date picker offers: today to the last day of the year shown.
    static func pickable(_ months: [Date], today: Date) -> ClosedRange<Date> {
        today...max(days(months).last ?? today, today)
    }

    /// "Friday, November 13, 3 Events"; "Today, …" for today. No count before the read is in (nil).
    static func spoken(_ date: Date, events: Int?, today: Bool) -> String {
        let name = (today ? "Today, " : "") + Town.format(date, "EEEEMMMMd")
        guard let events else { return name }
        return name + ", " + (events == 0 ? "nothing on" : events == 1 ? "1 Event" : "\(events) Events")
    }
}

/// The Event calendar on its own page (five-tabs 13): over the tab bar as every page the app opens, its back chevron
/// on the page's white, open on the day it was given.
struct EventCalendarPage: View {
    /// The day it opens on; nil is today.
    var day: Date? = nil
    /// Its title in the bar: Search's tile gives one (BP app backlog 89); the Town bar's button, none.
    var title: String? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        EventCalendarView(start: day)
            .safeAreaInset(edge: .top, spacing: 0) {
                Group {
                    if let title {
                        PageBar(title: title) { dismiss() }
                    } else {
                        HStack {
                            BackButton { dismiss() }
                            Spacer()
                        }
                        .padding(.leading, PageMetric.backLead)
                    }
                }
                .frame(height: PageMetric.bar)
                // The bar keeps its own touches, behind the arrow, so VoiceOver's arrow stays its own size.
                .background { Color.clear.contentShape(Rectangle()) }
                .background { Hue.paper.ignoresSafeArea(edges: .top) }
            }
            .background { Hue.paper.ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
    }
}

/// The Event calendar: the month on top, the picked day's list under it.
struct EventCalendarView: View {
    @Environment(EventCalendarModel.self) private var model
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The month on screen and the day picked; nil is this month and today.
    @State private var shown: Date?
    @State private var picked: Date?
    /// The furthest month shown so far, as an index into the months: they stay drawn.
    @State private var furthest = 0
    /// The tap draws this month; once the page has come in, the months one and two swipes away follow a part at a time
    /// (`EventCalendar.reach`), so the first frame waits on less (tab-lag 02). Any move draws them all at once.
    @State private var step = 0
    /// The month folded to the picked week, as the day's list scrolls up (the mock's, Partiful's sheet).
    @State private var folded = false
    /// The day the list's pager rests on: where a swipe lands before it picks the day.
    @State private var listDay: Date?
    /// The filter's pick, by its words; nil is All Events.
    @State private var filter: String?
    @State private var searching = false
    /// Apple's date picker is up, from the month's name.
    @State private var picking = false
    @State private var words = ""
    @FocusState private var fieldFocused: Bool
    @Namespace private var ring

    /// `start`: the day it opens on; nil is today.
    @MainActor init(start: Date? = nil) {
        _shown = State(initialValue: start.map(EventCalendar.month(of:)))
        _picked = State(initialValue: start)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = context.date
            let today = EventCalendar.calendar.startOfDay(for: now)
            let months = EventCalendar.months(now: now)
            let month = shown.flatMap { months.contains($0) ? $0 : nil } ?? months[0]
            let events = model.events
            // By day once per read (`EventCalendarModel.days`), not on every redraw (the run's review).
            let byDay = model.days ?? [:]
            let planned = byDay.keys.sorted()
            let day = picked.flatMap { EventCalendar.days(months).contains($0) ? $0 : nil } ?? today
            let reach = EventCalendar.reach(step)
            let kind = filter.flatMap { words in Interests.circles.first { $0.label == words } }
            let results = searching && !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let lines = dayLines(day, byDay: byDay, now: now)
            VStack(spacing: 0) {
                topRow(month, months: months, today: today, day: day,
                       picks: EventCalendar.picks(events ?? [], in: month), kind: kind)
                weekdays
                AgendaPager(pages: months, day: month, pick: { go(to: $0, today: today, day: day, planned: planned) },
                            jump: reduceMotion ? nil : Motion.smooth) { page in
                    // Drawn up to two months past the furthest one shown, so every month one or two slides can
                    // pass is there: the year at once held the first frame for half a second (BP app tab-lag 02).
                    if EventCalendar.drawn(page, shown: month, furthest: furthest, reach: reach, in: months) {
                        // Only the month shown and its neighbours ask for their days' photos.
                        grid(page, has: Set(planned), today: today, day: day,
                             photos: EventCalendar.near(page, month, in: months) ? model.dayPhotos : [:],
                             photo: lines.lazy.compactMap(\.event.squarePhoto).first, loaded: events != nil, byDay: byDay)
                            .padding(.horizontal, CalendarMetric.gridSide - YouMetric.side)
                    } else {
                        Color.clear.frame(height: EventCalendar.gridHeight(page))
                    }
                }
                // Folded to a week, the month holds still: the list's swipe moves the day.
                .scrollDisabled(folded)
                Rectangle()
                    .fill(Hue.hairline)
                    .frame(height: 1)
                    .padding(.top, CalendarMetric.hairlineTop)
                dayLine(day, today: today, kind: kind, results: results)
                if results, events != nil {
                    list(EventCalendar.search(events ?? [], for: words, today: today, now: now), now: now,
                         empty: "No Events match", fold: true)
                } else {
                    // Before the read lands, search waits on it with the day's skeleton or retry.
                    dayPager(events, byDay: byDay, months: months, today: today, day: day, now: now, kind: kind,
                             planned: planned)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .onChange(of: shown) { _, month in
            if let month, let index = EventCalendar.months(now: .now).firstIndex(of: month) { furthest = max(furthest, index) }
            step = 4
            // A month with none of the pick's Events doesn't offer it: the filter goes back to All Events.
            if let filter, let month,
               !EventCalendar.picks(model.events ?? [], in: month).contains(where: { $0.label == filter }) { self.filter = nil }
        }
        .onChange(of: picked) { step = 4 }
        // On a visit and a new account; the list on screen stays meanwhile. A read Search made under a minute ago is the
        // one on screen (BP app launch-ready 32).
        .task(id: auth.accountKey) { await model.load(fresh: EventCalendarModel.fresh) }
        .task {
            for next in 1...4 {
                guard (try? await Task.sleep(for: .milliseconds(next == 1 ? 350 : 100))) != nil else { return }
                step = max(step, next)
            }
        }
    }

    /// A day's list in the reader's order, then its Still on.
    private func dayLines(_ day: Date, byDay: [Date: [DailyEvent]], now: Date) -> [CalendarLine] {
        let order = model.order
        return EventCalendar.lines(EventCalendar.forYou(byDay[day] ?? [], order: order, now: order?.at ?? now),
                                   still: model.stillOn[day] ?? [], on: day)
    }

    // MARK: The month

    /// "December" and the three glass buttons; searching, the search field and Cancel in their place.
    private func topRow(_ month: Date, months: [Date], today: Date, day: Date, picks: [InterestPick],
                        kind: InterestPick?) -> some View {
        HStack(spacing: CalendarMetric.toolGap) {
            if searching {
                searchField
                Button(action: closeSearch) {
                    Text("Cancel")
                        .font(.sans(16))
                        .foregroundStyle(Hue.ink)
                        .frame(height: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .padding(.leading, CalendarMetric.cancelGap - CalendarMetric.toolGap)
            } else {
                // A press on the month's name, with Partiful's small arrow, opens Apple's date picker (backlog 166);
                // Today stays the one tap back to today.
                Button { picking = true } label: {
                    HStack(spacing: CalendarMetric.monthArrowGap) {
                        monthName(month, thisYear: months[0])
                        Image(systemName: "chevron.down")
                            .font(.glyph(CalendarMetric.monthArrow, weight: .bold))
                            .foregroundStyle(Hue.ink)
                            .accessibilityHidden(true)
                    }
                    .frame(height: PageMetric.tapMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .accessibilityHint("Picks a date")
                .popover(isPresented: $picking, arrowEdge: .top) { datePicker(day, today: today, months: months) }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    withAnimation(reduceMotion ? nil : Motion.select) {
                        shown = months[0]
                        picked = today
                        folded = false
                    }
                } label: {
                    Text("Today")
                        .font(.displaySemi(15))
                        .foregroundStyle(Hue.ink)
                        .padding(.horizontal, CalendarMetric.todaySide)
                        .frame(height: CalendarMetric.tool)
                        .glassEffect(.regular, in: Capsule())
                        .contentShape(Rectangle().inset(by: (CalendarMetric.tool - PageMetric.tapMin) / 2))
                }
                .buttonStyle(.press(.squish))
                filterMenu(picks, kind: kind)
                Button(action: openSearch) {
                    toolGlyph("magnifyingglass", on: false)
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Search Events")
            }
        }
        .frame(height: CalendarMetric.monthRow)
        .padding(.horizontal, CalendarMetric.side)
    }

    /// Apple's date picker in its popover, from today to the year's last day, in the Town's days: a pick closes it and
    /// takes the month and the day's list there.
    private func datePicker(_ day: Date, today: Date, months: [Date]) -> some View {
        let date = Binding<Date>(get: { max(day, today) }, set: { chosen in
            picking = false
            pick(EventCalendar.calendar.startOfDay(for: chosen), from: day)
        })
        return DatePicker("Pick a date", selection: date, in: EventCalendar.pickable(months, today: today),
                          displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Hue.ink)
            .environment(\.calendar, EventCalendar.calendar)
            .environment(\.timeZone, Town.timeZone)
            .frame(width: CalendarMetric.pickerWidth)
            .padding(CalendarMetric.pickerPad)
            .presentationCompactAdaptation(.popover)
    }

    /// "December", with its year after it in grey when it isn't this year's ("January 2027").
    private func monthName(_ month: Date, thisYear: Date) -> some View {
        let year = EventCalendar.calendar.component(.year, from: month)
        let other = year != EventCalendar.calendar.component(.year, from: thisYear)
        let name = Text(Town.format(month, "MMMM")).foregroundStyle(Hue.ink)
        let yearText = Text(other ? " \(String(year))" : "").foregroundStyle(Hue.inkSecondary)
        return Text("\(name)\(yearText)")
            .font(.display(26))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .accessibilityAddTraits(.isHeader)
            .contentTransition(.opacity)
    }

    /// A round glass button's glyph: ink on the glass, white on ink while it is on.
    private func toolGlyph(_ symbol: String, on: Bool) -> some View {
        Image(systemName: symbol)
            .font(.glyph(CalendarMetric.toolGlyph, weight: .semibold))
            .foregroundStyle(on ? Hue.paper : Hue.ink)
            .frame(width: CalendarMetric.tool, height: CalendarMetric.tool)
            .glassEffect(on ? .regular.tint(Hue.ink) : .regular, in: Circle())
            .contentShape(Rectangle().inset(by: (CalendarMetric.tool - PageMetric.tapMin) / 2))
    }

    /// Apple's pull-down menu: All Events, then the month's Interest picks, the one on checked.
    private func filterMenu(_ picks: [InterestPick], kind: InterestPick?) -> some View {
        Menu {
            Picker("Filter", selection: $filter.animation(reduceMotion ? nil : Motion.smooth)) {
                Text("All Events").tag(String?.none)
                ForEach(picks) { Text($0.label).tag(String?.some($0.label)) }
            }
        } label: {
            toolGlyph("line.3.horizontal.decrease", on: kind != nil)
        }
        .menuStyle(.button)
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Filter")
        .accessibilityValue(kind?.label ?? "All Events")
    }

    /// The Search tab's field (`SearchPage.field`) at the row's height, "Events" in it, the keyboard up.
    private var searchField: some View {
        HStack(spacing: 0) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(SearchMetric.sportsFieldGlyph, weight: .medium))
                .foregroundStyle(Hue.searchFaint)
                .padding(.leading, CalendarMetric.fieldIconLead)
                .padding(.trailing, CalendarMetric.fieldIconGap)
                .accessibilityHidden(true)
            TextField("Search Events", text: $words, prompt: Text("Events").foregroundStyle(Hue.searchFaint))
                .font(.sans(SearchMetric.sportsFieldGlyph))
                .foregroundStyle(Hue.ink)
                .focused($fieldFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onAppear { fieldFocused = true }
            if !words.isEmpty {
                Button {
                    words = ""
                    fieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Hue.surface, Hue.searchClear)
                        .font(.glyph(17))
                        .frame(width: SearchMetric.clearSide, height: CalendarMetric.tool)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel("Clear")
            }
        }
        .frame(height: CalendarMetric.tool)
        .contentShape(Capsule())
        .onTapGesture { fieldFocused = true }
        .glassEffect(.regular.tint(Hue.ink.opacity(SearchMetric.sportsFieldGlass)), in: Capsule())
    }

    private var weekdays: some View {
        HStack(spacing: 0) {
            ForEach(EventCalendar.week, id: \.self) { weekday in
                Text(Town.format(weekday, "EEE"))
                    .font(.sansMedium(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, CalendarMetric.gridSide)
        .padding(.bottom, CalendarMetric.weekdaysBottom)
        .accessibilityHidden(true)
    }

    /// A month's weeks; folded, every week but the picked day's goes to nothing and fades.
    /// `photos`: each day's photo (`EventCalendar.dayPhotos`); `photo`: the picked day's own list's, for a day with
    /// none there (a past day, or one with only Events Still on). Today keeps its black disc until it is picked.
    private func grid(_ month: Date, has: Set<Date>, today: Date, day: Date, photos: [Date: URL], photo: URL?,
                      loaded: Bool, byDay: [Date: [DailyEvent]]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(EventCalendar.weeks(month).enumerated()), id: \.offset) { _, week in
                let open = !folded || week.contains(day)
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, date in
                        if let date {
                            let past = date < today
                            Button { pick(date, from: day) } label: {
                                CalendarDay(date: date, isToday: date == today, off: past || !has.contains(date),
                                            isPicked: date == day,
                                            photo: date == day ? photos[date] ?? photo : date == today ? nil : photos[date],
                                            ring: ring)
                            }
                            .buttonStyle(.press(.squish))
                            .disabled(past)
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel(EventCalendar.spoken(date, events: loaded ? byDay[date]?.count ?? 0 : nil,
                                                                     today: date == today))
                            .accessibilityAddTraits(date == day ? .isSelected : [])
                        } else {
                            Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
                        }
                    }
                }
                .frame(height: open ? CalendarMetric.week : 0, alignment: .top)
                .opacity(open ? 1 : 0)
                .clipped()
                .accessibilityHidden(!open)
            }
        }
        // The ring travels to the picked day; nothing else in the grid moves.
        .animation(reduceMotion ? nil : Motion.select, value: day)
    }

    // MARK: The day

    /// "Today Sunday, Dec 20", "Tuesday Dec 22", with the filter's pick after; "Results" while search lists.
    private func dayLine(_ day: Date, today: Date, kind: InterestPick?, results: Bool) -> some View {
        let head = results ? "Results" : day == today ? "Today" : Town.format(day, "EEEE")
        let date = results ? "" : " " + Town.format(day, day == today ? "EEEEMMMd" : "MMMd")
        let soft = date + (results ? "" : kind.map { " · " + $0.label } ?? "")
        return Text("\(Text(head).foregroundStyle(Hue.ink))\(Text(soft).foregroundStyle(Hue.inkSecondary))")
            .font(.displaySemi(20))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CalendarMetric.side)
            .padding(.top, CalendarMetric.dayLineTop)
            .padding(.bottom, CalendarMetric.dayLineBottom)
            .accessibilityAddTraits(.isHeader)
    }

    /// The day's list, swiped sideways to the day before or after with Events (Apple's paging scroll, so it follows the
    /// finger and can be caught mid-slide). Before the read, its skeleton or the retry.
    @ViewBuilder
    private func dayPager(_ events: [DailyEvent]?, byDay: [Date: [DailyEvent]], months: [Date], today: Date, day: Date,
                          now: Date, kind: InterestPick?, planned: [Date]) -> some View {
        if events != nil {
            let pages = EventCalendar.pages(planned, months: months, today: today, day: day)
            // The filter's coming Events, for each day with none of its own (backlog 166).
            let coming = kind.map { EventCalendar.coming(events ?? [], pick: $0, today: today, now: now) } ?? []
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(pages, id: \.self) { page in
                        let fit = dayLines(page, byDay: byDay, now: now).filter { EventCalendar.fits($0.event, kind) }
                        let none = fit.isEmpty && !coming.isEmpty
                        list(none ? coming : fit, now: now,
                             empty: kind == nil ? PageNoteCopy.nothingPlanned : "No Events match", fold: page == day,
                             coming: none)
                            .containerRelativeFrame(.horizontal)
                            // VoiceOver reads the day shown; the month takes it to another.
                            .accessibilityHidden(page != day)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $listDay)
            // Only where it comes to rest: the ring follows the settled day, never a page passing under the finger.
            .onScrollPhaseChange { _, phase in
                guard phase == .idle, let settled = listDay, settled != day else { return }
                pick(settled, from: day)
            }
            .onAppear { listDay = day }
            .onChange(of: day) { _, day in
                guard let from = listDay, from != day else { return }
                // The next page slides in; a farther one lands at once rather than slide through every day between.
                let near = abs((pages.firstIndex(of: from) ?? 0) - (pages.firstIndex(of: day) ?? 0)) <= 1
                withAnimation(reduceMotion || !near ? nil : Motion.smooth) { listDay = day }
            }
        } else if model.failed {
            SectionFailedLine { await model.load() }
                .padding(.vertical, YouMetric.emptyLine)
            Spacer(minLength: 0)
        } else {
            skeleton
            Spacer(minLength: 0)
        }
    }

    /// Rows down a scroll; `fold`: this list's scroll folds and opens the month; `coming`: the rows are a filter's coming
    /// Events on a day with none, under "None this day · 95 coming up".
    private func list(_ lines: [CalendarLine], now: Date, empty: String, fold: Bool, coming: Bool = false) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0) {
                if coming {
                    let count = Text(EventCalendar.comingUp(lines.count)).font(.displaySemi(15)).foregroundStyle(Hue.ink)
                    Text("\(Text("None this day · ").foregroundStyle(Hue.inkSecondary))\(count)")
                        .font(.sans(15))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CalendarMetric.side)
                        .padding(.top, CalendarMetric.comingTop)
                        .padding(.bottom, CalendarMetric.comingBottom)
                }
                if lines.isEmpty {
                    // Working words; Jesse writes the final ones.
                    Text(empty)
                        .font(.sans(16))
                        .foregroundStyle(Hue.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CalendarMetric.emptyTop)
                }
                ForEach(lines) { line in
                    CalendarRow(event: line.event, now: now, time: line.time, lead: CalendarMetric.side,
                                trail: CalendarMetric.listTrail)
                }
            }
            .padding(.bottom, YouMetric.emptyLine)
            // A newer order (an Event gone Over, a friend's Going) slides the rows to their places, never a snap.
            .animation(reduceMotion ? nil : Motion.smooth, value: model.order?.at)
        }
        .scrollDismissesKeyboard(.immediately)
        .onScrollGeometryChange(for: [CGFloat].self) { geometry in
            [geometry.contentOffset.y + geometry.contentInsets.top, geometry.contentSize.height - geometry.visibleRect.height]
        } action: { _, scroll in
            guard fold, scroll.count == 2 else { return }
            let top = scroll[0], fits = scroll[1] <= 0
            // Back at the top it opens; a short day that fits once folded rests at the top by itself, so it opens only
            // on a pull past it (the run's review: it opened and folded again).
            if top > CalendarMetric.foldAt, !folded { unfold(false) } else if folded, top < 0 || (top <= 0 && !fits) { unfold(true) }
        }
    }

    private var skeleton: some View {
        VStack(spacing: 0) {
            ForEach(0..<CalendarMetric.skeletonRows, id: \.self) { _ in
                HStack(spacing: CalendarMetric.rowGap) {
                    SkeletonBlock(cornerRadius: Radius.tile)
                        .frame(width: CalendarMetric.rowPhoto, height: CalendarMetric.rowPhoto)
                    VStack(alignment: .leading, spacing: CalendarMetric.rowLines) {
                        SkeletonLine(widthFraction: 0.7)
                        SkeletonLine(widthFraction: 0.25)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, CalendarMetric.side)
                .padding(.vertical, CalendarMetric.rowVertical)
            }
        }
        .shimmering()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading the calendar")
    }

    // MARK: Moving

    private func pick(_ date: Date, from current: Date) {
        guard date != current else { return }
        Haptics.selection()
        picked = date
        shown = EventCalendar.month(of: date)
    }

    /// A month the swipe brought: the list follows to a day of it.
    private func go(to month: Date, today: Date, day: Date, planned: [Date]) {
        let next = EventCalendar.settle(month, picked: day, today: today, planned: planned)
        if month != shown { Haptics.selection() }
        shown = month
        picked = next
    }

    /// Opens (`true`) or folds the month on a spring a scroll or a tap can turn back halfway.
    private func unfold(_ open: Bool) {
        guard folded == open else { return }
        withAnimation(reduceMotion ? nil : Motion.bentoExpand) { folded = !open }
    }

    private func openSearch() {
        withAnimation(reduceMotion ? nil : Motion.smooth) { searching = true }
    }

    private func closeSearch() {
        fieldFocused = false
        withAnimation(reduceMotion ? nil : Motion.smooth) {
            words = ""
            searching = false
            folded = false
        }
    }
}

/// One day of the Event calendar's month (backlog 91, 166): a day from today with Events wears its photo under a dark
/// wash (`EventCalendar.dayPhotos`); without one its number alone, grey when past or with no Events of its own; today
/// a black disc until picked; the picked day ringed in the page and then ink. Its own, so You's Calendar (`YouDay`)
/// keeps its look.
struct CalendarDay: View {
    let date: Date
    let isToday: Bool
    /// Past, or no Events of its own: its number in the light grey.
    let off: Bool
    let isPicked: Bool
    /// The day's photo; nil on a past day, on today until it is picked, and on a day with none.
    let photo: URL?
    let ring: Namespace.ID

    var body: some View {
        ZStack {
            if let photo {
                FeedCardURLPhoto(url: photo, loadingFill: Hue.fill)
                    .overlay { Color.black.opacity(CalendarMetric.photoWash) }
            } else if isToday {
                Hue.ink
            }
            Text(Town.format(date, "d"))
                .font(.displaySemi(17))
                .monospacedDigit()
                .foregroundStyle(photo != nil ? .white : isToday ? Hue.paper : off ? Hue.calendarDayOff : Hue.ink)
                .shadow(color: photo != nil ? .black.opacity(0.35) : .clear, radius: 2, y: 1)
        }
        .frame(width: CalendarMetric.disc, height: CalendarMetric.disc)
        .clipShape(Circle())
        .overlay {
            if isPicked {
                Circle()
                    .strokeBorder(Hue.ink, lineWidth: CalendarMetric.ring)
                    .background { Circle().strokeBorder(Hue.paper, lineWidth: CalendarMetric.ring * 2) }
                    .padding(-CalendarMetric.ring * 2)
                    .matchedGeometryEffect(id: "ring", in: ring)
            }
        }
        .frame(width: CalendarMetric.dayTap, height: CalendarMetric.week)
        .contentShape(Rectangle())
    }
}

/// One Event in a day's list, Partiful's row in BP's words: its photo, title and time, and the heart that keeps it in
/// You's Liked. A tap opens its Event page.
struct CalendarRow: View {
    let event: DailyEvent
    let now: Date
    /// Its time line in place of its start: "Until Dec 31", "Last day", "Dec 22 · 6 PM" (backlog 91).
    var time: String? = nil
    /// Its photo, the gap after it and its insets: the calendar's by default; a place's page draws them smaller to fit
    /// inside its row (place-pages 05).
    var photo: CGFloat = CalendarMetric.rowPhoto
    var photoGap: CGFloat = CalendarMetric.rowGap
    var lead: CGFloat = CalendarMetric.rowLead
    var vertical: CGFloat = CalendarMetric.rowVertical
    var trail: CGFloat = CalendarMetric.rowTrail
    /// The heart's circle: the light grey on white; a darker wash where the row sits on that grey (place-pages 05).
    var heartFill: Color = Hue.fill
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var heartTappedAt = 0
    /// The row's link is down: the shade runs under the heart too.
    @State private var pressed = false

    var body: some View {
        HStack(spacing: 0) {
            NavigationLink(value: event.item) { label }
            .buttonStyle(PressReport(down: $pressed))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(event.item.title), \(time ?? event.startSpoken(now: now))")
            heart
                .padding(.trailing, trail)
        }
        .press(.row, down: pressed)
        // Seen here counts for its Insights (business-accounts 10): the Event calendar and a Place page's month.
        .countsSeen(event.item.id, .event)
    }

    private var label: some View {
                HStack(spacing: photoGap) {
                    EventSquare(event: event, size: photo, corner: Radius.tile)
                    VStack(alignment: .leading, spacing: CalendarMetric.rowLines) {
                        Text(event.item.title)
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.ink)
                            .lineLimit(1)
                        Text(time ?? event.startTime(now: now))
                            .font(.sans(13))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.leading, lead)
                .padding(.vertical, vertical)
                .contentShape(Rectangle())
    }

    private var heart: some View {
        let hearted = actions.heart(event.item).isHearted
        let failures = actions.heartFailureCount(event.item.id)
        return Button {
            heartTappedAt = failures
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.5)) {
                actions.toggleHeart(event.item)
            }
        } label: {
            // The Town card's pump.
            HeartPumpGlyph(hearted: hearted, size: CalendarMetric.heart)
                .frame(width: CalendarMetric.heartCircle, height: CalendarMetric.heartCircle)
                .background(Circle().fill(heartFill))
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuPressStyle())
        .turnBackShake(failures: failures, shakes: !reduceMotion && heartTappedAt != failures)
        .accessibilityLabel("Like")
        .accessibilityValue(hearted ? "Liked" : "Not liked")
        .accessibilityAddTraits(hearted ? .isSelected : [])
    }
}
