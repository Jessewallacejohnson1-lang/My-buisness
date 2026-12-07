//
//  EventCalendar.swift
//  Block Party — Search's Event calendar (BP app five-tabs 10): a year of the Town's public Events, one month
//  at a time (`get_town_calendar`). The Sports screen's layout in Search's light colours, with Partiful's
//  calendar: the month big with Today and round arrows, every day a disc (You's `YouDay`: a photo when it has
//  Events, a count at 2 or more), and under the month a card for the picked day, arrows either side of its
//  date, its Events as rows of photo, title, time and a heart.
//
//  Reference: Partiful's Discover calendar (BP app `references/event-calendar/partiful-month.jpg`) and the
//  Sports screen's mock, in the mock Jesse approved (https://claude.ai/artifact/1FKG4UjBecKUe1bxJk32Zt,
//  round 4). Jesse: "the whole year but one month at a time", "only show public events no news no groups",
//  "make the ui match the sports screen bubbly", "make it a lighter theme", "give it a grey fade for depth".
//

import SwiftUI

/// Sizes from the approved mock, drawn at 1 pt to the CSS pixel.
enum CalendarMetric {
    static let monthTop: CGFloat = 22
    static let monthLead: CGFloat = 18
    static let monthTrail: CGFloat = 12
    static let toolGap: CGFloat = 6
    /// The Today pill and the round arrows, Partiful's glass buttons in Search's grey.
    static let tool: CGFloat = 36
    static let todaySide: CGFloat = 14
    static let weekdaysTop: CGFloat = 16
    static let gridTop: CGFloat = 12
    /// The grid sits 18.5 pt in, as You's Calendar; the pager already keeps 16.
    static let gridInset: CGFloat = YouMetric.calendarSide - YouMetric.side
    static let cardTop: CGFloat = 12
    static let cardHead: CGFloat = 52
    static let cardHeadSide: CGFloat = 4
    static let cardBottom: CGFloat = 10
    static let rowPhoto: CGFloat = 56
    static let rowGap: CGFloat = 14
    static let rowLead: CGFloat = 16
    static let rowTrail: CGFloat = 6
    static let rowVertical: CGFloat = 8
    static let rowLines: CGFloat = 3
    static let heartCircle: CGFloat = 30
    static let heart: CGFloat = 15
    static let skeletonRows = 2
    /// The rows the picked day's card draws with the pill's tap: two show above the tab bar on an iPhone 16 Pro, a
    /// third under its glass, a fourth on the tallest iPhones (picked). The rest follow with the next step.
    static let firstRows = 4
    /// The "Still on" row on top of a day's card (data-audit 08): Apple Calendar's all-day row, as the mock drew it.
    static let stillTitleTop: CGFloat = 4
    static let stillTitleBottom: CGFloat = 8
    static let stillBottom: CGFloat = 12
    static let chipGap: CGFloat = 10
    static let chipPhoto: CGFloat = 38
    static let chipPhotoRadius: CGFloat = 11
    static let chipRadius: CGFloat = 16
    static let chipInset: CGFloat = 7
    static let chipTrail: CGFloat = 12
    static let chipTextGap: CGFloat = 9
    static let chipText: CGFloat = 180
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

/// The calendar's rules: which months, how a month lays out, which day a move lands on. Pure, so the tests
/// drive it with fixed dates.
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
    /// first, then the rest by points, then the Going count, then the calendar's order; those already over last, in
    /// the calendar's order. A day the order has none of (past days, 15 days on, a failed read) keeps the calendar's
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
        let first = rows.filter { !$0.event.isOver(now) && $0.event.isNow(now) && ranks[$0.event.id]?.fits == true }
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

    /// The day before (`direction` -1) or after (+1) `day` that has Events, among `planned`; nil when none.
    static func step(_ day: Date, by direction: Int, planned: [Date]) -> Date? {
        direction < 0 ? planned.last { $0 < day } : planned.first { $0 > day }
    }

    /// The day picked once `month` comes to rest: the picked day when it's in that month, else today when it
    /// is, else the month's first day with Events, else its 1st. So the card always shows a day of the month
    /// on screen (the plan's review).
    static func settle(_ month: Date, picked: Date, today: Date, planned: [Date]) -> Date {
        let first = self.month(of: month)
        let inMonth = { (day: Date) in self.month(of: day) == first }
        if inMonth(picked) { return picked }
        if inMonth(today) { return today }
        return planned.first(where: inMonth) ?? first
    }

    /// Whether `page` is `current` or within `reach` pages of it in `pages`: the pages a swipe, or two swipes in a
    /// row, can bring in, the only ones worth drawing in full.
    static func near(_ page: Date, _ current: Date, in pages: [Date], reach: Int = 2) -> Bool {
        guard let a = pages.firstIndex(of: page), let b = pages.firstIndex(of: current) else { return page == current }
        return abs(a - b) <= reach
    }

    /// Whether the month pager draws `page`: the month shown, and with a `reach` every month up to that many past
    /// the furthest one shown (`furthest`, an index into `months`, or `shown` when that is further), so every month
    /// a slide can pass is there (tab-lag 02).
    static func drawn(_ page: Date, shown: Date, furthest: Int, reach: Int = 2, in months: [Date]) -> Bool {
        let index = months.firstIndex(of: page) ?? 0, at = months.firstIndex(of: shown) ?? 0
        return index == at || reach > 0 && index <= max(furthest, at) + reach
    }

    /// How far the calendar draws past the month and day on screen as `step` goes from 0 (the tap) to 4 (all), one
    /// part a frame apart, so no frame builds more than a month's grid or two day cards (tab-lag 02).
    static func reach(_ step: Int) -> (months: Int, days: Int) {
        (months: step >= 3 ? 2 : step >= 1 ? 1 : 0, days: step >= 4 ? 2 : step >= 2 ? 1 : 0)
    }

    /// How tall `month`'s grid stands: its weeks of day circles and the gaps between them, so a month drawn as
    /// nothing until it comes near takes the room its grid will (tab-lag 02).
    static func gridHeight(_ month: Date) -> CGFloat {
        let weeks = CGFloat((grid(month).count + 6) / 7)
        return weeks * YouMetric.day + (weeks - 1) * YouMetric.rowGap
    }

    /// The day pager's pages: every one up to `reach` past the last on or before `day`, so a few quick flicks on
    /// never meet a false end. A page for each of the year's ~90 days with Events held the pill's first frame, even
    /// drawn as nothing (BP app tab-lag 02). Only the far end is cut: a page added or taken before the one on
    /// screen shifted the pager under it, and it walked on by itself a day at a time.
    static func window(_ pages: [Date], through day: Date, reach: Int = 6) -> [Date] {
        guard !pages.isEmpty else { return pages }
        let at = pages.lastIndex { $0 <= day } ?? 0
        return Array(pages[...min(at + reach, pages.count - 1)])
    }

    /// Each day's Events with the one whose photo its circle shows first: the week's rule (`DailyWeek.photoFirst`),
    /// a month at a time, so a photo repeats only on a day of that month with no other (Jesse, five-tabs 15: "i dont
    /// want reapeting photos on calender unless its our only option"). A month walks from today, then its earlier
    /// days, so the Block Party tab's week and the calendar show the same photo on the same day.
    static func photoFirst(_ byDay: [Date: [DailyEvent]], today: Date) -> [Date: [DailyEvent]] {
        var months: [Date: [Date]] = [:]
        for day in byDay.keys { months[month(of: day), default: []].append(day) }
        var picked: [Date: [DailyEvent]] = [:]
        for days in months.values {
            let walk = days.filter { $0 >= today }.sorted() + days.filter { $0 < today }.sorted()
            picked.merge(DailyWeek.photoFirst(walk, in: byDay)) { kept, _ in kept }
        }
        return picked
    }

    /// The last day an Event is on: the day its end falls on, an end before 6 AM counting as the night before, so a
    /// show to midnight Dec 15 ends Dec 14 and a band until 1 AM stays one day (data-audit 08; the database's
    /// `get_town_calendar` counts it the same way).
    static func lastDay(of when: EventWhen) -> Date {
        max(calendar.startOfDay(for: when.start), calendar.startOfDay(for: when.end.addingTimeInterval(-6 * 3600)))
    }

    /// The Events still on each day after their first, from `first` up to `monthsShown` months on: the day card's
    /// "Still on" row (data-audit 08, APP-03; Jesse, 2026-12-05). Each day's own Events, its photo and count, stay
    /// its own.
    static func stillOn(_ events: [DailyEvent], from first: Date) -> [Date: [DailyEvent]] {
        let end = calendar.date(byAdding: .month, value: monthsShown, to: first) ?? first
        var days: [Date: [DailyEvent]] = [:]
        for event in events {
            guard let when = event.when else { continue }
            let last = min(lastDay(of: when), end)
            var day = max(calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: when.start)) ?? last, first)
            while day <= last {
                days[day, default: []].append(event)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        return days
    }

    /// "Friday, November 13, 3 Events"; "Today, …" for today. No count before the read is in (nil).
    static func spoken(_ date: Date, events: Int?, today: Bool) -> String {
        let name = (today ? "Today, " : "") + Town.format(date, "EEEEMMMMd")
        guard let events else { return name }
        return name + ", " + (events == 0 ? "nothing on" : events == 1 ? "1 Event" : "\(events) Events")
    }
}

/// The Event calendar on its own page from the Block Party tab's week (five-tabs 13): over the tab bar as every page
/// the app opens, its back chevron on the calendar's grey fade, no search field or pills, open on the week's day.
struct EventCalendarPage: View {
    let day: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView(showsIndicators: false) {
            EventCalendarView(start: day)
                .padding(.bottom, YouMetric.emptyLine)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                BackButton { dismiss() }
                Spacer()
            }
            .padding(.leading, PageMetric.backLead)
            .frame(height: PageMetric.bar)
            // The bar keeps its own touches: the fade behind it is only a picture now (five-tabs 14), and a tap here
            // fell through to a row scrolled under the bar's grey. Behind the arrow, so VoiceOver's arrow stays its own
            // size (a shape on the bar itself stretched it across the bar).
            .background { Color.clear.contentShape(Rectangle()) }
            // The fade's own top slice, drawn from the screen's top as the page's is, so the two meet unseen.
            .background { SportsFade.calendar.ignoresSafeArea(edges: .top) }
        }
        .background { SportsFade.calendar.ignoresSafeArea() }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// The Event calendar's page, under Search's header, or on its own (`EventCalendarPage`).
struct EventCalendarView: View {
    @Environment(SearchModel.self) private var model
    @Environment(RealLifeActions.self) private var actions
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The month on screen and the day picked; nil is this month and today.
    @State private var shown: Date?
    @State private var picked: Date?
    /// The furthest month shown so far, as an index into the months: they stay drawn.
    @State private var furthest = 0
    /// The furthest day picked so far: the day pager runs on past it, and never shrinks under a move, which left
    /// it between two cards when Today came back from five months on.
    @State private var furthestDay: Date?
    /// The tap draws this month and the picked day's card; once the page has come in, the months and days one and
    /// two swipes away follow a part at a time (`EventCalendar.reach`), so the pill's first frame waits on less
    /// (tab-lag 02). Any move draws them all at once.
    @State private var step = 0
    @Namespace private var ring

    /// `start`: the day it opens on, the one the Block Party tab's week shows (five-tabs 13); nil is today.
    @MainActor init(start: Date? = nil) {
        _shown = State(initialValue: start.map(EventCalendar.month(of:)))
        _picked = State(initialValue: start)
        _furthestDay = State(initialValue: start)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = context.date
            let today = EventCalendar.calendar.startOfDay(for: now)
            let months = EventCalendar.months(now: now)
            let month = shown.flatMap { months.contains($0) ? $0 : nil } ?? months[0]
            let events = model.calendar
            // By day once per read (`SearchModel.calendarDays`), not on every redraw (the run's review).
            let byDay = model.calendarDays ?? [:]
            let planned = byDay.keys.sorted()
            let day = picked.flatMap { EventCalendar.days(months).contains($0) ? $0 : nil } ?? today
            let reach = EventCalendar.reach(step)
            VStack(spacing: 0) {
                monthRow(month, months: months, today: today, day: day, planned: planned)
                weekdays
                    .padding(.top, CalendarMetric.weekdaysTop)
                AgendaPager(pages: months, day: month, pick: { go(to: $0, today: today, day: day, planned: planned) },
                            jump: reduceMotion ? nil : Motion.smooth) { page in
                    // Drawn up to two months past the furthest one shown, so every month one or two slides can
                    // pass is there: the year at once held the pill's first frame for half a second (BP app
                    // tab-lag 02). A month past that stands in as its own height. Only the months within reach ask
                    // for their photos: a year of them at once kept the month on screen waiting behind the rest.
                    if EventCalendar.drawn(page, shown: month, furthest: furthest, reach: reach.months, in: months) {
                        let near = EventCalendar.near(page, month, in: months, reach: reach.months)
                        // Each circle's photo without repeats (five-tabs 15), from the read's order; the day card is
                        // the reader's (`forYou`).
                        grid(page, byDay: near ? model.calendarPhotos ?? byDay : [:], today: today, day: day,
                             loaded: events != nil)
                            .padding(.horizontal, CalendarMetric.gridInset)
                    } else {
                        Color.clear.frame(height: EventCalendar.gridHeight(page))
                    }
                }
                .padding(.top, CalendarMetric.gridTop)
                dayCards(events, byDay: byDay, months: months, today: today, day: day, now: now, planned: planned,
                         reach: reach.days)
                    .padding(.top, CalendarMetric.cardTop)
            }
        }
        .onChange(of: shown) { _, month in
            if let month, let index = EventCalendar.months(now: .now).firstIndex(of: month) { furthest = max(furthest, index) }
            step = 4
        }
        .onChange(of: picked) { _, day in
            if let day { furthestDay = max(furthestDay ?? day, day) }
            step = 4
        }
        // On every visit and a new account; the list on screen stays meanwhile.
        .task(id: auth.accountKey) { await model.loadCalendar() }
        .task {
            for next in 1...4 {
                guard (try? await Task.sleep(for: .milliseconds(next == 1 ? 350 : 100))) != nil else { return }
                step = max(step, next)
            }
        }
    }

    // MARK: The month

    private func monthRow(_ month: Date, months: [Date], today: Date, day: Date, planned: [Date]) -> some View {
        let index = months.firstIndex(of: month) ?? 0
        let home = index == 0 && day == today
        return HStack(spacing: CalendarMetric.toolGap) {
            monthName(month, thisYear: months[0])
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                withAnimation(reduceMotion ? nil : Motion.select) { shown = months[0]; picked = today }
            } label: {
                Text("Today")
                    .font(.displaySemi(14))
                    .foregroundStyle(Hue.ink)
                    .padding(.horizontal, CalendarMetric.todaySide)
                    .frame(height: CalendarMetric.tool)
                    .background(Capsule().fill(Hue.surface).strokeBorder(Hue.searchChipEdge, lineWidth: 1))
                    .contentShape(Rectangle().inset(by: (CalendarMetric.tool - PageMetric.tapMin) / 2))
            }
            .buttonStyle(.press(.squish))
            .opacity(home ? 0 : 1)
            .allowsHitTesting(!home)
            .accessibilityHidden(home)
            .animation(reduceMotion ? nil : Motion.smooth, value: home)
            arrow("chevron.left", label: "Previous month", to: index > 0 ? months[index - 1] : nil,
                  today: today, day: day, planned: planned)
            arrow("chevron.right", label: "Next month", to: index + 1 < months.count ? months[index + 1] : nil,
                  today: today, day: day, planned: planned)
        }
        .padding(.leading, CalendarMetric.monthLead)
        .padding(.trailing, CalendarMetric.monthTrail)
        .padding(.top, CalendarMetric.monthTop)
    }

    /// "November", with its year after it in grey when it isn't this year's ("January 2027").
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

    private func arrow(_ symbol: String, label: String, to month: Date?, today: Date, day: Date,
                       planned: [Date]) -> some View {
        Button {
            if let month { go(to: month, today: today, day: day, planned: planned) }
        } label: {
            Image(systemName: symbol)
                .font(.sansSemibold(15))
                .foregroundStyle(Hue.ink)
                .frame(width: CalendarMetric.tool, height: CalendarMetric.tool)
                .background(Circle().fill(Hue.surface).strokeBorder(Hue.searchChipEdge, lineWidth: 1))
                .contentShape(Rectangle().inset(by: (CalendarMetric.tool - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
        .disabled(month == nil)
        .opacity(month == nil ? 0.3 : 1)
        .accessibilityLabel(label)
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
        .padding(.horizontal, YouMetric.calendarSide)
        .accessibilityHidden(true)
    }

    private func grid(_ month: Date, byDay: [Date: [DailyEvent]], today: Date, day: Date, loaded: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: YouMetric.rowGap) {
            ForEach(Array(EventCalendar.grid(month).enumerated()), id: \.offset) { _, date in
                if let date {
                    let events = byDay[date] ?? []
                    Button { pick(date, from: day) } label: {
                        YouDay(date: date, month: nil, events: events, isToday: date == today, isPast: date < today,
                               isPicked: date == day, ring: ring, disc: true)
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel(EventCalendar.spoken(date, events: loaded ? events.count : nil, today: date == today))
                    .accessibilityAddTraits(date == day ? .isSelected : [])
                } else {
                    Color.clear.frame(height: YouMetric.day).accessibilityHidden(true)
                }
            }
        }
        // The ring travels to the picked day; nothing else in the grid moves.
        .animation(reduceMotion ? nil : Motion.select, value: day)
    }

    // MARK: The day

    /// The picked day's card, swiped day to day once the read is in (You's pager): every day with Events,
    /// today and the day picked. Before that, the card with its skeleton or the retry.
    @ViewBuilder
    private func dayCards(_ events: [DailyEvent]?, byDay: [Date: [DailyEvent]], months: [Date], today: Date,
                          day: Date, now: Date, planned: [Date], reach: Int) -> some View {
        if let events {
            let pages = EventCalendar.window(YouCalendar.pages(events, days: EventCalendar.days(months), today: today,
                                                               day: day), through: max(day, furthestDay ?? day))
            AgendaPager(pages: pages, day: day, pick: { pick($0, from: day) }) { page in
                // The picked day with the tap, the two each side a part at a time after (`reach`), as the months.
                if EventCalendar.near(page, day, in: pages, reach: reach) {
                    let order = model.calendarOrder
                    dayCard(page, events: EventCalendar.forYou(byDay[page] ?? [], order: order, now: order?.at ?? now),
                            still: model.calendarStillOn[page] ?? [], today: today, now: now, planned: planned,
                            first: step == 0)
                } else {
                    Color.clear.frame(height: 0)
                }
            }
        } else {
            dayCard(day, events: nil, today: today, now: now, planned: planned)
                .padding(.horizontal, YouMetric.side)
        }
    }

    /// `first`: only its first rows (`CalendarMetric.firstRows`), as the pill's tap draws it: a day of 25 Events
    /// built them all with the first frame (BP app tab-lag 02).
    private func dayCard(_ day: Date, events: [DailyEvent]?, still: [DailyEvent] = [], today: Date, now: Date,
                         planned: [Date], first: Bool = false) -> some View {
        let card = RoundedRectangle(cornerRadius: Radius.dayCard, style: .continuous)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                step("chevron.left", label: "Day before with Events",
                     to: EventCalendar.step(day, by: -1, planned: planned.filter { $0 >= today }), from: day)
                let weekday = Text(day == today ? "Today" : Town.format(day, "EEEE")).font(.displaySemi(17))
                    .foregroundStyle(Hue.ink)
                let date = Text(" " + Town.format(day, day == today ? "MMM d" : "MMMM d")).font(.displaySemi(17))
                    .foregroundStyle(Hue.inkSecondary)
                Text("\(weekday)\(date)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                step("chevron.right", label: "Next day with Events",
                     to: EventCalendar.step(day, by: 1, planned: planned), from: day)
            }
            .padding(.horizontal, CalendarMetric.cardHeadSide)
            .frame(height: CalendarMetric.cardHead)
            if !still.isEmpty { StillOnRow(events: still) }
            rows(events, now: now, first: first, stillOn: !still.isEmpty)
        }
        .padding(.bottom, CalendarMetric.cardBottom)
        .background {
            card.fill(Hue.surface)
                .modifier(CardShadow())
                .overlay { card.strokeBorder(Hue.hairline, lineWidth: 0.5) }
        }
    }

    private func step(_ symbol: String, label: String, to target: Date?, from day: Date) -> some View {
        Button {
            if let target { pick(target, from: day) }
        } label: {
            Image(systemName: symbol)
                .font(.sansSemibold(17))
                .foregroundStyle(Hue.ink)
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .disabled(target == nil)
        .opacity(target == nil ? 0.25 : 1)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func rows(_ events: [DailyEvent]?, now: Date, first: Bool, stillOn: Bool = false) -> some View {
        if let events {
            if events.isEmpty {
                // A day whose only Events are still on from before shows just those.
                if !stillOn {
                // A working line; Jesse writes the final words.
                Text("Nothing on this day")
                    .font(.sans(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, YouMetric.emptyLine)
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(first ? Array(events.prefix(CalendarMetric.firstRows)) : events) {
                        CalendarRow(event: $0, now: now)
                    }
                }
                // A newer order (an Event gone Over, a friend's Going) slides the rows to their places, never a snap.
                .animation(reduceMotion ? nil : Motion.smooth, value: model.calendarOrder?.at)
            }
        } else if model.calendarFailed {
            FeedRetryButton { Task { await model.loadCalendar() } }
                .padding(.vertical, YouMetric.emptyLine)
        } else {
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
                    .padding(.leading, CalendarMetric.rowLead)
                    .padding(.vertical, CalendarMetric.rowVertical)
                }
            }
            .shimmering()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading the calendar")
        }
    }

    // MARK: Moving

    private func pick(_ date: Date, from current: Date) {
        guard date != current else { return }
        Haptics.selection()
        picked = date
        shown = EventCalendar.month(of: date)
    }

    /// A month the swipe or an arrow brought: the card follows to a day of it.
    private func go(to month: Date, today: Date, day: Date, planned: [Date]) {
        let next = EventCalendar.settle(month, picked: day, today: today, planned: planned)
        if month != shown { Haptics.selection() }
        shown = month
        picked = next
    }
}

/// The Events still on from an earlier day, on top of the day's card apart from its own (data-audit 08, APP-03; Jesse,
/// 2026-12-05): a sideways row of chips, each its photo, title and "Until Dec 14". A tap opens its Event page.
struct StillOnRow: View {
    let events: [DailyEvent]
    @Environment(\.openEvent) private var openEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A working line; Jesse writes the final words.
            Text("Still on")
                .font(.sansSemibold(13))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, CalendarMetric.stillTitleTop)
                .padding(.bottom, CalendarMetric.stillTitleBottom)
                .padding(.leading, CalendarMetric.rowLead)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: CalendarMetric.chipGap) {
                    ForEach(events) { event in
                        Group {
                            if let openEvent {
                                Button { openEvent.open(event.item) } label: { chip(event) }
                            } else {
                                NavigationLink(value: event.item) { chip(event) }
                            }
                        }
                        // A chip with a photo takes the Picture press (taste.md 2026-12-02); none, the squish.
                        .buttonStyle(.press(event.photo != nil ? .picture(corner: CalendarMetric.chipRadius) : .squish))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(event.item.title), \(Self.until(event))")
                    }
                }
                .scrollTargetLayout()
            }
            // Snaps to a chip as the mock's; chips that fit leave the swipe to the day pager.
            .scrollTargetBehavior(.viewAligned)
            .scrollBounceBehavior(.basedOnSize)
            // The row cuts off at the card's margin, as the mock's does, not at its edge.
            .padding(.horizontal, CalendarMetric.rowLead)
            .scrollIndicators(.hidden)
            .padding(.bottom, CalendarMetric.stillBottom)
            Rectangle()
                .fill(Hue.hairline)
                .frame(height: 1)
        }
    }

    /// "Until Dec 14": its last day (`EventCalendar.lastDay`), always as a date on a calendar's day.
    static func until(_ event: DailyEvent) -> String {
        guard let when = event.when else { return "" }
        return "Until " + Town.format(EventCalendar.lastDay(of: when), "MMMd")
    }

    private func chip(_ event: DailyEvent) -> some View {
        HStack(spacing: CalendarMetric.chipTextGap) {
            // A shade darker than the chip, as the mock's: a photo still on its way, or none, shows as a square.
            Hue.edge
                .frame(width: CalendarMetric.chipPhoto, height: CalendarMetric.chipPhoto)
                .overlay { if let url = event.photo { FeedCardURLPhoto(url: url, loadingFill: Hue.edge) } }
                .pictureGrows()
                .clipShape(RoundedRectangle(cornerRadius: CalendarMetric.chipPhotoRadius, style: .continuous))
            VStack(alignment: .leading, spacing: CalendarMetric.rowLines) {
                Text(event.item.title)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                Text(Self.until(event))
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: CalendarMetric.chipText, alignment: .leading)
        }
        .padding(.vertical, CalendarMetric.chipInset)
        .padding(.leading, CalendarMetric.chipInset)
        .padding(.trailing, CalendarMetric.chipTrail)
        .background(Hue.fill, in: RoundedRectangle(cornerRadius: CalendarMetric.chipRadius, style: .continuous))
    }
}

/// One Event on the day's card, Partiful's row in BP's words: its photo, title and time, and the heart that
/// keeps it in You's Liked. A tap opens its Event page.
struct CalendarRow: View {
    let event: DailyEvent
    let now: Date
    /// Its photo, the gap after it and its insets: Search's by default; a place's page draws them smaller to fit
    /// inside its row (place-pages 05).
    var photo: CGFloat = CalendarMetric.rowPhoto
    var photoGap: CGFloat = CalendarMetric.rowGap
    var lead: CGFloat = CalendarMetric.rowLead
    var vertical: CGFloat = CalendarMetric.rowVertical
    var trail: CGFloat = CalendarMetric.rowTrail
    /// The heart's circle: Search's grey on its white card; a darker wash where the row sits on that grey (place-pages 05).
    var heartFill: Color = Hue.fill
    /// Set where the row sits outside a navigation stack (a place's page opened over the whole app): the tap
    /// goes here instead of pushing.
    @Environment(\.openEvent) private var openEvent
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var heartTappedAt = 0

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if let openEvent {
                    Button { openEvent.open(event.item) } label: { label }
                } else {
                    NavigationLink(value: event.item) { label }
                }
            }
            // A row with no photo keeps the row's shade (framed-card 04).
            .buttonStyle(.press(event.photo != nil ? .picture(corner: 0) : .row))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(event.item.title), \(event.startSpoken(now: now))")
            heart
                .padding(.trailing, trail)
        }
        // Seen here counts for its Insights (business-accounts 10): Search's calendar and a Place page's month.
        .countsSeen(event.item.id, .event)
    }

    private var label: some View {
                HStack(spacing: photoGap) {
                    Hue.fill
                        .frame(width: photo, height: photo)
                        .overlay { if let url = event.photo { FeedCardURLPhoto(url: url, loadingFill: Hue.fill) } }
                        .pictureGrows()
                        .clipShape(RoundedRectangle(cornerRadius: Radius.tile, style: .continuous))
                    VStack(alignment: .leading, spacing: CalendarMetric.rowLines) {
                        Text(event.item.title)
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.ink)
                            .lineLimit(1)
                        Text(event.startTime(now: now))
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
