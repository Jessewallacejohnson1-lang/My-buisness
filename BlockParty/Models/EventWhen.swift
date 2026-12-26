//
//  EventWhen.swift
//  Block Party — when an event happens, the one rule every screen reads: the Town
//  card, the map, Daily and You (codebase-health 10 in the BP app folder).
//
//  Built from the row's own fields: its Town day (`event_date`), the organizer's
//  free-text start (`start_time`: "7 PM", "7:00 p.m.", "7pm-9pm", "19:00", "noon",
//  "after dark"), `end_at` and `all_day`. All in the Town's time, whatever the phone's.
//

import Foundation
import os

nonisolated struct EventWhen: Hashable {
    /// When it starts; Town midnight when it isn't `timed`.
    let start: Date
    /// `end_at`, else two hours on (three for a game); an untimed one runs to the next
    /// midnight.
    let end: Date
    /// False when it gives no time we can read ("after dark") or runs all day.
    let timed: Bool

    /// Started and not over. An untimed one is on only when it runs over days (the
    /// Johanna Kiln, Oct 16 to 25): a one-day all-day listing gives no hours.
    func isOn(_ now: Date) -> Bool {
        guard start <= now, now < end else { return false }
        return timed || overDays
    }

    /// Runs longer than a day: the Johanna Kiln, an exhibition to Dec 15.
    var overDays: Bool { end > (Town.gregorian.date(byAdding: .day, value: 1, to: start) ?? end) }

    /// Began before today and isn't over: what the map says "Until" for (inside-cards 19).
    func stillOnFromBefore(_ now: Date) -> Bool { Town.days(from: now, to: start) < 0 && now < end }

    /// Its last day: an end before 6 AM counts as the night before (Jesse, 2026-12-05, BP app data-audit 08), never
    /// before its first day. The Event calendar's Still on chip, the Event page and every "Until" read it (data-audit 09).
    var lastDay: Date {
        max(Town.gregorian.startOfDay(for: start), Town.gregorian.startOfDay(for: end.addingTimeInterval(-6 * 3600)))
    }

    /// Its last day as "Until" says it from `now`: the time when that's today, or tonight's small hours ("9 PM",
    /// "1 AM"), the weekday within the week ("Sat"), else the date ("Dec 14").
    func until(_ now: Date) -> String {
        switch Town.days(from: now, to: lastDay) {
        case ...0: Town.clock(end)
        case 1..<7: Town.format(lastDay, "EEE")
        default: Town.format(lastDay, "MMMd")
        }
    }

    /// The hour whose weather an Event page's Location shows (BP app inside-cards 38), on the hour in the Town's time:
    /// the hour now while it's on, else its start's; an all-day one noon on its day, or the hour now once past noon.
    /// nil once over, with no time we can read ("after dark"), or past Apple Weather's 10 days of hours.
    func weatherHour(_ now: Date, allDay: Bool) -> Date? {
        guard now < end else { return nil }
        let at: Date
        if isOn(now) {
            at = now
        } else if timed {
            at = start
        } else if allDay, let noon = Town.gregorian.date(bySettingHour: 12, minute: 0, second: 0, of: start) {
            at = max(noon, now)
        } else {
            return nil
        }
        guard at.timeIntervalSince(now) < 10 * 86400 else { return nil }
        return Town.gregorian.dateInterval(of: .hour, for: at)?.start
    }

    /// "Today", "Tonight" (from 5 PM) or "Tomorrow"; nil any other day.
    func dayWord(_ now: Date) -> String? {
        switch Town.days(from: now, to: start) {
        case 0: return timed && Town.gregorian.component(.hour, from: start) >= 17 ? "Tonight" : "Today"
        case 1: return "Tomorrow"
        default: return nil
        }
    }

    /// `day` as a date, its year when it is more than half a year from `now` (183 days): "Fri, Jul 24",
    /// "Fri, Jul 24, 2027"; `long` for VoiceOver and the Event page's day row, "Friday, July 24". The one year rule.
    static func date(_ day: Date, now: Date, long: Bool = false) -> String {
        let withYear = abs(Town.days(from: now, to: day)) > 183
        return Town.format(day, long ? (withYear ? "EEEEMMMMdyyyy" : "EEEEMMMMd") : (withYear ? "EEEMMMdyyyy" : "EEEMMMd"))
    }
}

/// Main-actor, as `FeedWhenLine`, which it carries.
extension EventWhen {
    /// What a list row says of an Event or a game at a minute, decided once for every list (BP app codebase-health-4
    /// 08). Lists draw it in their own room; none decides it again.
    enum Row: Equatable {
        /// On right now: a game says "Now", any other Event "HAPPENING NOW" (Jesse: "unless it's a sports game").
        /// `until` when it began on an earlier day, for the lists that say how long it runs instead ("Until Sat").
        case on(game: Bool, until: String?)
        /// Began on an earlier day, isn't over and isn't on as a happening: "Until Sat", the Place page's "Still on".
        case stillOn(until: String)
        /// A real happening within the hour before its start: "In 20 min".
        case soon(FeedWhenLine)
        /// Still to come, or today's that isn't on: the list says its day and time.
        case later(EventWhen)

        /// Began on an earlier day and still runs, on or not: "Until Sat", as the map says it.
        var until: String? {
            switch self {
            case .on(_, let until): until.map { "Until \($0)" }
            case .stillOn(let until): "Until \(until)"
            default: nil
            }
        }

        /// A text row's words, shown and spoken: "Now", "Until Sat", "In 20 min"; nil when it is `later`, where each
        /// list says its own day and time in its own room.
        var words: FeedWhenLine? {
            switch self {
            case .on: FeedWhenLine.now
            case .stillOn(let until): FeedWhenLine(text: "Until \(until)", spoken: "Until \(until)")
            case .soon(let soon): soon
            case .later: nil
            }
        }
    }
}

extension EventWhen {
    /// nil when `date` isn't a "YYYY-MM-DD" day.
    init?(date: String?, time: String?, endAt: Date?, allDay: Bool = false, game: Bool = false) {
        guard let date, let day = Town.midnight(date) else { return nil }
        if !allDay, let minutes = Self.minutes(time),
           let start = Town.gregorian.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) {
            self.init(start: start, end: endAt ?? start.addingTimeInterval((game ? 3 : 2) * 3600), timed: true)
        } else {
            let next = Town.gregorian.date(byAdding: .day, value: 1, to: day) ?? day
            self.init(start: day, end: endAt ?? next, timed: false)
        }
    }

    /// The organizer's free-text time → minutes after midnight; nil when it can't be read.
    /// A 12-hour clock first, wherever it sits ("7pm-9pm" is 7 PM, "7 PM - midnight" too);
    /// then a 24-hour one, only with two hour digits or past 12 ("19:00", "07:30", not a
    /// bare "7:00", which could be either); then "noon" or "midnight". A word before any
    /// digit wins over all of them.
    nonisolated static func minutes(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        if let known = read.withLock({ $0[raw] }) { return known }
        let minutes = reading(raw)
        read.withLock { kept in
            if kept.count >= 2000 { kept.removeAll() }
            kept[raw] = minutes
        }
        return minutes
    }

    /// Each start already read, and what it read as: a year of Events has the same few dozen, and the patterns
    /// below took half the Event calendar's read of its year on the main thread (BP app tab-lag 02).
    private nonisolated static let read = OSAllocatedUnfairLock(initialState: [String: Int?]())

    private nonisolated static func reading(_ raw: String) -> Int? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty
        else { return nil }
        // A word ahead of any digit starts it: "noon-2pm" is noon, "midnight to 2 AM" midnight.
        let firstDigit = text.firstIndex(where: \.isNumber) ?? text.endIndex
        for (word, minutes) in [("noon", 12 * 60), ("midnight", 0)] {
            if let found = text.range(of: word), found.lowerBound < firstDigit { return minutes }
        }
        if let m = text.firstMatch(of: #/(\d{1,2})(?::(\d{2}))?\s*([ap])\.?\s*m?\.?(?![a-z])/#) {
            guard var hour = Int(m.1), (1...12).contains(hour) else { return nil }
            let minute = m.2.flatMap { Int($0) } ?? 0
            guard minute < 60 else { return nil }
            if m.3 == "p", hour < 12 { hour += 12 }
            if m.3 == "a", hour == 12 { hour = 0 }
            return hour * 60 + minute
        }
        if let m = text.wholeMatch(of: #/(\d{1,2}):(\d{2})(?::\d{2})?/#),
           let hour = Int(m.1), let minute = Int(m.2),
           m.1.count == 2 || hour > 12, hour < 24, minute < 60 {
            return hour * 60 + minute
        }
        if text.contains("noon") { return 12 * 60 }
        if text.contains("midnight") { return 0 }
        return nil
    }
}

extension EventWhen {
    /// The bell's short when (Jesse, 2026-10-28: "i want shorter"): "Tonight 7 PM", "Tomorrow 6 PM",
    /// "Fri 6 PM" within the week, else the date alone, "Nov 20". nil when `date` isn't a day. The
    /// bell's rows and the Friends tab's Groups to join read it.
    static func short(date: String?, time: String?, now: Date) -> String? {
        guard let when = EventWhen(date: date, time: time, endAt: nil) else { return nil }
        let days = Town.days(from: now, to: when.start)
        guard days < 7 else { return Town.format(when.start, "MMMd") }
        let day = when.dayWord(now) ?? Town.format(when.start, "EEE")
        return minutes(time).map { "\(day) \(Town.clock(minutes: $0))" } ?? day
    }

    /// How a list says a day a week or more away in `listLine`.
    enum Far {
        /// "Jan 14 · 4 PM": Search's rows (BP app break-it 30).
        case date
        /// "Jan 14": the Friends tab's cards, whose room holds no time.
        case dateAlone
        /// "Thu · 4 PM": the Plan bubble and Daily's poster, whose week above names the date (BP app break-it 57 waits).
        case weekday
    }

    /// A list's day and time, the one form every list row reads (BP app break-it 43, Jesse's pick A): a dot between
    /// them and the day's word: "Today · 10 AM", "Tonight · 7 PM", "Tomorrow · 7 PM", "Fri · 7 PM" within the week,
    /// then as `far` says. The day alone when it has no time (`listDay`).
    func listLine(_ now: Date, far: Far = .date, wholeDay: Bool = false) -> String {
        let day = listDay(now, far: far, wholeDay: wholeDay)
        guard timed, far != .dateAlone || Town.days(from: now, to: start) < 7 else { return day }
        return "\(day) · \(Town.clock(start))"
    }

    /// `listLine`'s day: "Today", "Tonight", "Tomorrow", "Fri", then as `far` says; `wholeDay` writes an untimed one's
    /// in full, "Saturday" (Daily's poster, daily-tab 18). An earlier day reads as today: each list says "Now" or
    /// "Until" first. A place's row says its next Event's day with it (Search).
    func listDay(_ now: Date, far: Far = .date, wholeDay: Bool = false) -> String {
        let days = Town.days(from: now, to: start)
        if let word = dayWord(now) ?? (days <= 0 ? "Today" : nil) { return word }
        if days >= 7, far != .weekday { return Town.format(start, "MMMd") }
        return Town.format(start, !timed && wholeDay ? "EEEE" : "EEE")
    }

    /// The dated form, never "Today" and never a year: "Tue, Oct 28 · 6 PM", the day alone when its time can't be
    /// read. A City board's next meeting and a Group's get-together say it (BP app codebase-health-3 09).
    static func dated(date: String, time: String?) -> String {
        var parts: [String] = []
        if let day = Town.midnight(date) { parts.append(Town.format(day, "EEEMMMd")) }
        if let minutes = minutes(time) { parts.append(Town.clock(minutes: minutes)) }
        return parts.joined(separator: " · ")
    }
}

/// The dated form, relative when it can be: when an Event is as its Town card prints it ("Tonight · 7 PM",
/// "Fri, Jul 24 · 11 AM") and as VoiceOver reads it ("Friday, July 24 at 11 AM"). Its countdown and its "Now" too.
struct FeedWhenLine: Equatable {
    let text: String
    let spoken: String

    /// On right now: "Now", spoken "Happening now", on every screen that says it (BP app codebase-health-3 09).
    static let now = FeedWhenLine(text: "Now", spoken: "Happening now")

    /// "In 20 min" (spoken "Starts in 20 minutes") from 60 minutes before `start` until its start minute; nil
    /// otherwise (happening-now 01). With a part's name, "Artist talk in 20 min" (happening-now 04). The Event page's
    /// Schedule says its next part's the same way (happening-now 06).
    static func countdown(to start: Date, at now: Date, named name: String? = nil) -> FeedWhenLine? {
        let minutes = Int((start.timeIntervalSince(now) / 60).rounded(.up))
        guard (1...60).contains(minutes) else { return nil }
        let unit = "minute\(minutes == 1 ? "" : "s")"
        guard let name else { return FeedWhenLine(text: "In \(minutes) min", spoken: "Starts in \(minutes) \(unit)") }
        return FeedWhenLine(text: "\(name) in \(minutes) min", spoken: "\(name) starts in \(minutes) \(unit)")
    }

    init(text: String, spoken: String) {
        self.text = text
        self.spoken = spoken
    }

    /// `eventDate` is `yyyy-MM-dd`. `startTime` is the free-text display time that
    /// `EventWhen` reads. A time it can't read is shown as written rather
    /// than dropped. `fallbackDate` is the old uppercase chip, used only when the item
    /// has no `eventDate` (fixtures). nil when there is neither a date nor a time. `relative`
    /// false always writes the date, never "Today" or "Tomorrow", for a card whose pill already
    /// says how far off it is (You's next plan, ticket 11). In the Town's time.
    init?(
        eventDate: String?,
        startTime: String?,
        fallbackDate: String = "",
        now: Date = .now,
        relative: Bool = true
    ) {
        let rawTime = startTime?.trimmingCharacters(in: .whitespacesAndNewlines)
        let timeRaw = (rawTime?.isEmpty ?? true) ? nil : rawTime
        let minutes = EventWhen.minutes(timeRaw)
        let timeText = minutes.map { Town.clock(minutes: $0) } ?? timeRaw

        var dayText: String?
        var daySpoken: String?
        if let when = EventWhen(date: eventDate, time: timeRaw, endAt: nil) {
            if relative, let word = when.dayWord(now) {
                dayText = word
            } else {
                dayText = EventWhen.date(when.start, now: now)
                daySpoken = EventWhen.date(when.start, now: now, long: true)
            }
        } else if !fallbackDate.isEmpty {
            dayText = fallbackDate.capitalized
        }
        daySpoken = daySpoken ?? dayText

        guard dayText != nil || timeText != nil else { return nil }
        text = [dayText, timeText].compactMap { $0 }.joined(separator: " · ")
        switch (daySpoken, timeText) {
        case let (day?, time?):
            spoken = minutes != nil ? "\(day) at \(time)" : "\(day), \(time)"
        case let (day?, nil):
            spoken = day
        default:
            spoken = timeText ?? ""
        }
    }
}
