//
//  ActivitySeason.swift
//  Block Party — what an activity's page says when nothing is coming (BP app school-feed 03; Jesse, 2026-12-17: "if
//  theres nothing because its out of season we say a message saying check back give a timeframe", then "yes to all" to
//  "Starts Mon, Apr 5" with Sign up, mock phone 6, `references/activity-card/`). It reads `activity_seasons`, what the
//  pre-season checks found (supabase/migrations/20261217194427_activity_seasons.sql).
//

import Foundation

/// An activity's row in `activity_seasons` for one school year.
nonisolated struct ActivitySeason: Decodable, Hashable {
    /// "fall", "winter", "spring", "summer" or "all year".
    let season: String
    /// "2027-04-05": its first practice, rehearsal or meeting.
    let starts: String?
    let signupBy: String?
    let signupUrl: String?
}

/// The empty card's words: a small line over a big one, and Sign up's page.
struct ActivityQuiet: Equatable {
    /// "Off season"; nil says nothing.
    var small: String?
    /// "Check back in the spring", "Starts Mon, Apr 5"; nil leaves the card's plain words.
    var big: String?
    var signUp: URL?

    /// - Parameters:
    ///   - sport: the activity is a sport, whose season `LocalSports` knows from its name.
    ///   - row: its `activity_seasons` row for this school year; its season wins over `LocalSports`'.
    static func make(name: String, sport: Bool, row: ActivitySeason?, now: Date) -> ActivityQuiet {
        let season = row.map { LocalSports.Season(words: $0.season) } ?? (sport ? LocalSports.season(of: name) : nil)
        let out = season.map { $0 != LocalSports.Season.of(now) } ?? false
        let today = { (day: String?) in day.flatMap(Town.midnight).map { Town.days(from: now, to: $0) >= 0 } ?? false }
        if let row, let day = row.starts, today(day), let starts = Town.midnight(day) {
            let open = row.signupBy == nil || today(row.signupBy)
            return ActivityQuiet(small: out ? "Off season" : nil, big: "Starts \(Self.day(starts))",
                                 signUp: open ? row.signupUrl.flatMap(URL.init(string:)) : nil)
        }
        guard out, let season else { return ActivityQuiet() }
        return ActivityQuiet(small: "Off season", big: "Check back \(season.when)")
    }

    /// "Mon, Apr 5", on the Town's clock.
    static func day(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: Locale(identifier: "en_US"), timeZone: Town.timeZone)
            .weekday(.abbreviated).month(.abbreviated).day())
    }

    /// The school year a season is next or now in: "2026-27" until July 1, 2027.
    static func schoolYear(_ now: Date) -> String {
        let c = Town.calendar.dateComponents([.year, .month], from: now)
        let first = (c.year ?? 2026) - ((c.month ?? 1) < 7 ? 1 : 0)
        return String(format: "%d-%02d", first, (first + 1) % 100)
    }
}

extension LocalSports.Season {
    /// A row's season; "summer" and "all year" have no school season, so they are never out of it.
    init?(words: String) {
        switch words {
        case "fall": self = .fall
        case "winter": self = .winter
        case "spring": self = .spring
        default: return nil
        }
    }

    /// When it comes back: "in the fall", "this winter", "in the spring".
    var when: String {
        switch self {
        case .fall: "in the fall"
        case .winter: "this winter"
        case .spring: "in the spring"
        }
    }
}

extension CommunityAPI {
    /// An activity's `activity_seasons` row for this school year, read by anyone; nil with none.
    func activitySeason(_ activity: String, now: Date = .now) async throws -> ActivitySeason? {
        let rows: [ActivitySeason] = try Supabase.decode(await db.rest("activity_seasons", [
            ("select", "season,starts,signup_by,signup_url"),
            ("activity_id", "eq.\(activity)"),
            ("school_year", "eq.\(ActivityQuiet.schoolYear(now))"),
        ], anon: true))
        return rows.first
    }
}
