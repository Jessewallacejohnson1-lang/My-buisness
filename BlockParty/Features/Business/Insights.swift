//
//  Insights.swift
//  Block Party — a Place's or Organizer page's Insights, read by the account that runs it (BP app
//  docs/plans/business-accounts, ticket 11): Instagram's professional dashboard (three tabs, the days pill, its
//  numbers in its order) in Block Party's look (Jesse, 2026-12-14, business-accounts 25).
//  The numbers are the server's (`insights`, migration `*_insights.sql`): counts only, never who.
//

import Foundation

/// One read of `insights` for 7, 30 or 90 days.
struct Insights: Decodable, Equatable {
    let days: Int
    /// The period's first and last Town day, "2026-11-08" and "2026-12-07": whole days, ending yesterday.
    let start: String
    let end: String
    let now: Totals
    /// The period before, once it was all counted (from Dec 6, 2026); nil until then, so a change shows "—".
    let before: Totals?
    let byDay: [Day]
    /// The period before's views by day, for the dotted line; nil as `before` is.
    let beforeByDay: [Int]?
    /// Every Event and News on the page seen or acted on in the period, most viewed first.
    let items: [Item]
    let followers: Int
    /// Ages, gender and active times: only once 100 people follow (Instagram's line), else nil.
    let audience: Audience?

    struct Totals: Decodable, Equatable {
        let views, people, eventViews, newsViews, interactions, engaged: Int
        let hearts, comments, shares, going: Int
        let netFollowers, pageVisits, linkTaps, directions: Int
    }

    struct Day: Decodable, Equatable {
        let day: String
        let views, people, interactions, pageVisits: Int
    }

    struct Item: Decodable, Equatable, Hashable, Identifiable {
        let id: String
        /// "event" or "news".
        let kind: String
        let title: String
        /// An Event's day, a News story's.
        let day: String?
        let time: String?
        let image: String?
        /// Views in the period; the rest are all time, as Instagram's post insights.
        let views, viewsAll, peopleAll, hearts, comments, shares, going, opens: Int
        var isEvent: Bool { kind == "event" }
    }

    struct Audience: Decodable, Equatable {
        let follows, unfollows: Int
        /// Follows less unfollows, each day of the period.
        let followsByDay: [Int]
        /// Percent of the followers who gave a birthday: 13-17, 18-24, 25-34, 35-44, 45-54, 55-64, 65+.
        let ages: [Double]
        /// Nil until 100 followers gave a gender.
        let women: Double?
        let men: Double?
        /// Followers' views in eight three-hour parts of the Town day, from midnight.
        let activeTimes: [Int]
        /// The same views by day of the week, Sunday first (business-accounts 20).
        let activeDays: [Int]
    }
}

/// Insights on the shell's stack, from the strip on your own Place or Organizer page (Check-in 1's page, Jesse's yes
/// 2026-12-07), with a back button.
struct InsightsRoute: Hashable {}

/// One Event's or News story's numbers, from a row.
struct InsightsItemRoute: Hashable {
    let item: Insights.Item
}

/// The server call (`insights`).
struct InsightsAPI {
    let db: Supabase

    func read(_ mine: OwnerModel.Mine, days: Int) async throws -> Insights {
        let args: [String: Any] = mine.kind == "page"
            ? ["p_page": mine.target, "p_days": days] : ["p_place": mine.target, "p_days": days]
        return try Supabase.decode(await db.rpc("insights", args))
    }

    /// Only the people reached in the last 30 days, for the strip on your own page (business-accounts 20).
    func reach(_ mine: OwnerModel.Mine) async throws -> Int {
        let args: [String: Any] = mine.kind == "page" ? ["p_page": mine.target] : ["p_place": mine.target]
        return try Supabase.decode(await db.rpc("insights_reach", args))
    }

    /// The server said this account doesn't run it (its Claim dropped): the tab goes back to Daily.
    static func refused(_ error: Error) -> Bool {
        let text = (error as? SupabaseError)?.message ?? ""
        return text.contains("insights_not_yours") || text.contains("insights_no_page")
    }
}

/// The words and numbers the screens show, worked out once here so the tests can hold them.
enum InsightsWords {
    static let ages = ["13-17", "18-24", "25-34", "35-44", "45-54", "55-64", "65+"]
    static let periods = [7, 30, 90]

    private static let town = TimeZone(identifier: "America/Chicago") ?? .current
    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = town
        f.dateFormat = format
        return f
    }
    private static let iso = formatter("yyyy-MM-dd")
    private static let short = formatter("MMM d")
    private static let weekday = formatter("EEE, MMM d")

    static func date(_ day: String) -> Date? { iso.date(from: String(day.prefix(10))) }

    /// "Nov 28".
    static func day(_ day: String?) -> String { day.flatMap { date($0) }.map { short.string(from: $0) } ?? "" }
    /// "Nov 28", in Town time.
    static func day(_ date: Date) -> String { short.string(from: date) }

    /// "Nov 8 – Dec 7", the range beside the days pill.
    static func range(_ insights: Insights) -> String { "\(day(insights.start)) – \(day(insights.end))" }

    /// "Oct 9 – Nov 7", the period before: as many days, ending the day before this one began. Noon, so a clock
    /// change never moves a day.
    static func before(_ insights: Insights) -> String {
        guard let start = date(insights.start) else { return "" }
        let noon = start.addingTimeInterval(43_200)
        return "\(day(noon.addingTimeInterval(-Double(insights.days) * 86_400))) – \(day(noon.addingTimeInterval(-86_400)))"
    }

    /// An Event's dated form, "Sat, Nov 28 · 1 PM" (`EventWhen.dated`, BP app break-it 43); a News story's day.
    static func when(_ item: Insights.Item) -> String {
        guard let day = item.day else { return item.isEvent ? item.time ?? "" : "" }
        guard item.isEvent else { return date(day).map { weekday.string(from: $0) } ?? "" }
        let line = EventWhen.dated(date: String(day.prefix(10)), time: item.time)
        // A time it can't read stays as written.
        guard let time = item.time, !time.isEmpty, EventWhen.minutes(time) == nil else { return line }
        return line.isEmpty ? time : "\(line) · \(time)"
    }

    /// The change from the period before, as Instagram shows it: nil ("—") until there is a period before with
    /// something in it, else the whole percent, up or down.
    static func change(_ now: Int, _ before: Int?) -> Int? {
        guard let before, before > 0 else { return nil }
        return Int((Double(now - before) / Double(before) * 100).rounded())
    }

    /// Followers' change on Audience, as Instagram counts it (business-accounts 26): the total now against the total
    /// when the period began (now less the period's net followers), in percent; nil ("—") when it began at none.
    static func followerChange(_ followers: Int, net: Int) -> Double? {
        let start = followers - net
        guard start > 0 else { return nil }
        return Double(net) / Double(start) * 100
    }

    /// A percent without its sign: "9.2%" under 10, "25%" from 10 up (Jesse, 2026-12-14, business-accounts 26).
    static func percent(_ p: Double) -> String {
        let tenth = (abs(p) * 10).rounded() / 10
        return tenth < 10 ? "\(tenth.formatted(.number.precision(.fractionLength(1))))%" : "\(Int(abs(p).rounded()))%"
    }

    /// "+1", "0", "-2": a follower count that moved.
    static func signed(_ n: Int) -> String { n > 0 ? "+\(n)" : "\(n)" }

    /// The busiest days and three-hour part, Instagram's "Fri and Sat, 6 to 9 PM"; nil when nobody looked. Days come
    /// Sunday first from the server and read Monday first, so a weekend is "Sat and Sun"; a lone day with views is
    /// named alone, and a tie keeps the earlier day.
    static func busiest(_ parts: [Int], days: [Int] = []) -> String? {
        guard let top = parts.indices.max(by: { parts[$0] < parts[$1] }), parts[top] > 0 else { return nil }
        func hour(_ h: Int) -> (Int, String) { (h % 12 == 0 ? 12 : h % 12, h < 12 || h == 24 ? "AM" : "PM") }
        let (a, am) = hour(top * 3), (b, bm) = hour(top * 3 + 3)
        let hours = am == bm ? "\(a) to \(b) \(bm)" : "\(a) \(am) to \(b) \(bm)"
        let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let week = days.count == 7 ? Array(days[1...] + days[..<1]) : []
        let picked = week.indices.filter { week[$0] > 0 }
            .sorted { (week[$0], -$0) > (week[$1], -$1) }.prefix(2).sorted()
        guard !picked.isEmpty else { return hours }
        return "\(picked.map { names[$0] }.joined(separator: " and ")), \(hours)"
    }

    /// A running total of follows less unfollows, from the followers before the period, for the growth line.
    static func growth(_ audience: Insights.Audience, followers: Int) -> [Int] {
        var total = followers - audience.followsByDay.reduce(0, +)
        return audience.followsByDay.map { total += $0; return total }
    }
}

/// The Content tab's sort chips, Instagram's: newest first, or most of one number first.
enum InsightsSort: String, CaseIterable, Identifiable {
    case latest = "Latest", views = "Views", hearts = "Hearts", going = "Going", comments = "Comments"
    var id: Self { self }

    func sorted(_ items: [Insights.Item]) -> [Insights.Item] {
        // Ties keep the server's order (most viewed, then newest), so a row never jumps between reads.
        let ranked = Array(items.enumerated())
        func by(_ key: (Insights.Item) -> Int) -> [Insights.Item] {
            ranked.sorted { (key($0.element), -$0.offset) > (key($1.element), -$1.offset) }.map(\.element)
        }
        switch self {
        case .latest:
            return ranked.sorted { ($0.element.day ?? "", -$0.offset) > ($1.element.day ?? "", -$1.offset) }.map(\.element)
        case .views: return by(\.views)
        case .hearts: return by(\.hearts)
        case .going: return by(\.going)
        case .comments: return by(\.comments)
        }
    }
}

/// The Overview's number cards (Instagram's five): the picked one draws the line.
enum InsightsMetric: String, CaseIterable, Identifiable {
    case views = "Views", people = "People reached", interactions = "Interactions",
         netFollowers = "Net followers", pageVisits = "Page visits"
    var id: Self { self }

    func value(_ t: Insights.Totals) -> Int {
        switch self {
        case .views: t.views
        case .people: t.people
        case .interactions: t.interactions
        case .netFollowers: t.netFollowers
        case .pageVisits: t.pageVisits
        }
    }

    func words(_ t: Insights.Totals) -> String {
        self == .netFollowers ? InsightsWords.signed(t.netFollowers) : "\(value(t))"
    }

    /// The line by day. Follows by day wait for 100 followers, as the audience does: one follower could be pointed
    /// at, so under that the line lies flat.
    func series(_ i: Insights) -> [Int] {
        switch self {
        case .views: i.byDay.map(\.views)
        case .people: i.byDay.map(\.people)
        case .interactions: i.byDay.map(\.interactions)
        case .pageVisits: i.byDay.map(\.pageVisits)
        case .netFollowers: i.audience?.followsByDay ?? i.byDay.map { _ in 0 }
        }
    }

    /// The period before's line: views only (the one the server sends by day), else nil.
    func before(_ i: Insights) -> [Int]? { self == .views ? i.beforeByDay : nil }

    /// What the number counts, for the tap on its name.
    var explained: String {
        switch self {
        case .views: "How many times your Events and News were seen. Each person counts once a day."
        case .people: "How many different people saw your Events and News."
        case .interactions: "Hearts, comments, shares and Going on your Events and News."
        case .netFollowers: "People who followed your page, less those who stopped."
        case .pageVisits: "How many times your page was opened. Each person counts once a day."
        }
    }
}
