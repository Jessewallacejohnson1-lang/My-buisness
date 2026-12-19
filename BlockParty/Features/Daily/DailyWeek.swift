//
//  DailyWeek.swift
//  Block Party — today and the six days after it in the Town's time (You's week), the Event calendar's photo rule,
//  and Event of the day's picks for those days. The Week row that sat at the Friends tab's top left for the faces
//  row (BP app friends 21).
//

import SwiftUI

/// One day of the Week, in the Town's time.
nonisolated struct DailyWeekDay: Identifiable, Equatable {
    /// "2026-10-21", the Town day as `club_events.event_date` stores it.
    let id: String
    /// "Wed".
    let weekday: String
    /// "Wednesday", for VoiceOver.
    let spokenWeekday: String
    /// "21".
    let number: String
    /// Midnight that day in the Town: a read for the day asks from there.
    let start: Date
}

enum DailyWeek {
    nonisolated static let length = 7

    /// Today and the six days after it, in the Town's time, whatever the phone's time zone.
    nonisolated static func days(from now: Date) -> [DailyWeekDay] {
        var calendar = Town.gregorian
        calendar.locale = Locale(identifier: "en_US")
        let today = calendar.startOfDay(for: now)
        return (0..<length).compactMap { offset in
            // By calendar day, not 24 hours, so the days stay midnights across a clock change.
            guard let start = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let weekday = calendar.component(.weekday, from: start) - 1
            return DailyWeekDay(id: Town.day(start), weekday: calendar.shortWeekdaySymbols[weekday],
                                spokenWeekday: calendar.weekdaySymbols[weekday],
                                number: String(calendar.component(.day, from: start)), start: start)
        }
    }

    /// Each day's Events with the one whose photo its circle shows first: the day's first Event with a photo no day
    /// before it shows, so a photo repeats only on a day with no other (Jesse, five-tabs 13: "only repeat if thats the
    /// only option"). Walked in the order given, over each month of the Event calendar (`EventCalendar.photoFirst`).
    static func photoFirst(_ days: [Date], in calendar: [Date: [DailyEvent]]) -> [Date: [DailyEvent]] {
        var shown = Set<String>()
        var picked: [Date: [DailyEvent]] = [:]
        for day in days {
            var events = calendar[day] ?? []
            if let fresh = events.firstIndex(where: { $0.photo.map { !shown.contains(photoKey($0)) } ?? false }) {
                events.insert(events.remove(at: fresh), at: 0)
            }
            if let photo = events.lazy.compactMap(\.photo).first { shown.insert(photoKey(photo)) }
            picked[day] = events
        }
        return picked
    }

    /// A photo's own name, the hash our storage ends each file with, so one photo copied into an Event's folder counts
    /// once: Mass's "events/event-cdd9893be1.webp" is the church's "photo-cdd9893be1.webp" (Tuesday and Wednesday showed
    /// the church twice, the run's first frames).
    nonisolated static func photoKey(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent.split(separator: "-").last.map(String.init) ?? url.absoluteString
    }

}

/// Event of the day for the next days, for You's empty day (daily-tab 16, first-look 06). No morning picks are written
/// ahead, so `get_event_of_the_day` asked for a day's midnight gives the Town's top pick there.
/// Kept across tab switches, and read again at most every `EventOfTheDay.rereadAfter`.
@MainActor @Observable
final class DailyDayPicks {
    /// Each day's picks once read; a day not read yet is missing, and shows nothing below the week.
    private(set) var picks: [String: [DailyEvent]] = [:]
    @ObservationIgnored private var readAt: [String: Date] = [:]
    @ObservationIgnored private let read: (DailyWeekDay) async throws -> [DailyEvent]

    init(read: @escaping (DailyWeekDay) async throws -> [DailyEvent]) {
        self.read = read
    }

    /// The live read through `supabase`, the session's one client (`AppSession`), or under DEBUG
    /// `-daily-samples` that day's three samples.
    convenience init(supabase: Supabase) {
        #if DEBUG
        if DailySamples.on {
            self.init(read: { DailyEvent.samples(on: $0.start) })
            return
        }
        #endif
        self.init(read: {
            try await CommunityAPI(supabase).getEventOfTheDay(at: $0.start).compactMap(DailyEvent.init(row:))
        })
    }

    /// `force`: a pull to refresh reads the day again even inside `rereadAfter`.
    func refresh(_ day: DailyWeekDay, now: Date = Date(), force: Bool = false) async {
        if !force, let at = readAt[day.id], now.timeIntervalSince(at) < EventOfTheDay.rereadAfter { return }
        // Marked first, so a second tap on the day while this read is out doesn't send another.
        readAt[day.id] = now
        do {
            picks[day.id] = try await read(day)
        } catch {
            readAt[day.id] = nil
            // Called off (You left mid-read): no answer, so the day still reads as loading.
            guard !Task.isCancelled else { return }
            // A failed read keeps what the day had, or shows nothing for it, and tries again next time.
            if picks[day.id] == nil { picks[day.id] = [] }
        }
    }

    /// A new account gets its own picks: each day reads again when it's next shown.
    func accountChanged() {
        readAt = [:]
    }
}
