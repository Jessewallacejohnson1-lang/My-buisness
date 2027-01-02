//
//  TeamSeason.swift
//  Block Party — one team's own page inside its school's page (BP app docs/plans/team-pages, ticket 01; Jesse,
//  2026-12-07: "make team pages inside schools, like the Johnny's football team... slide through photos of the team and
//  then like a win-loss record and player stats", then "yes buildall" to the mock,
//  https://claude.ai/artifact/VRoUpKTTfC9XH4MtFaAVmm, `references/team-page/`). A sport's row on a school's page opens
//  it: the team's photos to swipe, its name, the season's record, then Schedule and Players tabs (team-pages 10,
//  mock `references/sports-page/`). What it reads is `team_season` (supabase/migrations/*_team_season*.sql).
//

import SwiftUI

/// What `team_season` answers for one activity.
nonisolated struct TeamSeason: Decodable, Hashable {
    let activity: Activity
    let team: School
    let photos: [Photo]
    let season: Season?
    let next: Next?
    let results: [Result]
    /// A meet sport's duals and meets (team-pages 04); nil for a game sport, and from a server before 04.
    let meets: [Meet]?
    /// How a meet sport is scored, decided once by the morning job's MEETS (codebase-health-4 10): "points" ("563
    /// pts"), "strokes" (golf, bare) or "score" (gymnastics, bare, its best on the record card); nil for a game sport.
    var scoring: String? = nil
    /// Every game and meet of the season, oldest first (team-pages 10; a meet sport's since 11); nil from a server
    /// before 10.
    var schedule: Games? = nil
    let tabs: [Tab]
    let players: [Player]

    struct Activity: Decodable, Hashable { let id: String; let name: String }

    struct School: Decodable, Hashable {
        let id: String?
        /// Its slug (`saint-johns`), what tells a college (`TeamSeasonPage.colleges`); nil from an older read.
        var slug: String? = nil
        let name: String
        let short: String
        let logo: String?
        let colors: [String]?
    }

    struct Photo: Decodable, Hashable { let url: String; let credit: String? }

    struct Season: Decodable, Hashable {
        let season: String
        let wins: Int
        let losses: Int
        let ties: Int
        let conf: String?
        let confWins: Int?
        let confLosses: Int?
        let confTies: Int?
        let pointsFor: Int?
        let pointsAgainst: Int?
    }

    /// The next game, without its Event card (`TeamSeasonModel` reads that apart, as an Event card is read).
    struct Next: Decodable, Hashable {
        let id: String
        let date: String
        let time: String?
        let occasion: String?
        let home: Bool
        let other: Other
        struct Other: Decodable, Hashable { let name: String; let logo: String? }
    }

    /// One row of the schedule: an Event's (its id, so its row opens its page) or one the source read alone. A game,
    /// a meet sport's dual ("dual", gymnastics' decimals kept), or a meet of many teams ("meet", team-pages 11): its
    /// name, its place of how many and its score, a second day as `end`.
    struct Game: Decodable, Hashable {
        let id: String?
        let date: String
        let time: String?
        let home: Bool?
        /// The other team; nil for a meet of many teams.
        var other: Next.Other? = nil
        var us: Double? = nil
        var them: Double? = nil
        var kind: String? = nil
        var name: String? = nil
        var round: String? = nil
        var place: Int? = nil
        var of: Int? = nil
        var score: String? = nil
        var end: String? = nil

        var isMeet: Bool { kind == "meet" }
        /// The other team's name, or the meet's as the mock wrote it: the page already names the school and sport, so
        /// the league's "MSHSL", "1st Annual", sport, gender and "Meet" go ("MSHSL State Swim & Dive Meet" is "State").
        var title: String {
            guard isMeet, let name else { return other?.name ?? "" }
            let short = name
                .replacing(/^(MSHSL|\d+(st|nd|rd|th) Annual)\s+/.ignoresCase(), with: "")
                .replacing(/(\s+(Girls|Boys|Swim(ming)?|Div(e|ing)|&|and|Meet))+$/.ignoresCase(), with: "")
            return short.isEmpty ? name : short
        }
        var mark: String? {
            guard !isMeet, let us, let them else { return nil }
            return us > them ? "W" : us < them ? "L" : "T"
        }
    }

    /// The schedule's rows, each read on its own: one row the app can't read never blanks the page.
    struct Games: Decodable, Hashable {
        let rows: [Game]
        init(rows: [Game]) { self.rows = rows }
        init(from decoder: Decoder) throws {
            var list = try decoder.unkeyedContainer()
            var rows: [Game] = []
            while !list.isAtEnd { if let game = try list.decode(Maybe.self).game { rows.append(game) } }
            self.rows = rows
        }
        private struct Maybe: Decodable {
            let game: Game?
            /// A game with no other team is one the app can't read; a meet has none.
            init(from decoder: Decoder) { game = (try? Game(from: decoder)).flatMap { $0.isMeet || $0.other != nil ? $0 : nil } }
        }
    }

    struct Result: Decodable, Hashable {
        let date: String
        let other: String
        let logo: String?
        let home: Bool?
        let us: Int
        let them: Int
        let round: String?

        var mark: String { us > them ? "W" : us < them ? "L" : "T" }
    }

    /// A meet sport's result as `meets` sends it (team-pages 04, mock https://claude.ai/artifact/Rxt7Jb2z5smuHq86GCz69V):
    /// a dual, both scores with gymnastics' decimals, or a meet of many teams, the team's place, of how many and its
    /// score. The record card reads them, and the Schedule from a server before team-pages 11.
    struct Meet: Decodable, Hashable {
        let kind: String
        let date: String
        var name: String? = nil
        var other: String? = nil
        var logo: String? = nil
        var home: Bool? = nil
        var us: Double? = nil
        var them: Double? = nil
        var round: String? = nil
        var place: Int? = nil
        var of: Int? = nil
        var score: String? = nil
    }

    /// A stat table's tab as the school's page has it: its columns, the one it sorts by, and the Leaders card's lines.
    struct Tab: Decodable, Hashable {
        let name: String
        let cols: [String]
        let sort: String
        let leaders: [Leader]
        struct Leader: Decodable, Hashable {
            let col: String
            let label: String
            let unit: String
            let also: String?
        }
    }

    struct Player: Decodable, Hashable, Identifiable {
        let uni: String?
        let name: String
        let pos: String?
        /// Its lines by tab, each column's value as the school writes it ("4972", ".352", "+3").
        let stats: [String: [String: String]]
        /// Two sisters are both "S. Bauer": the shirt number tells them apart (BP app team-pages 06).
        var id: String { "\(uni ?? "")·\(name)" }
    }
}

/// The page's numbers in words, kept apart from the views so tests read them.
nonisolated enum TeamSeasonWords {
    /// "12–0", "5–3–3".
    static func record(_ wins: Int, _ losses: Int, _ ties: Int?) -> String {
        [wins, losses] .map(String.init).joined(separator: "–") + ((ties ?? 0) > 0 ? "–\(ties!)" : "")
    }

    /// The record card: Overall and the conference's, as many as there are; Last 4 sits beside them (`lastFour`).
    static func blocks(_ season: TeamSeason.Season) -> [(String, String)] {
        var out = [(record(season.wins, season.losses, season.ties), "Overall")]
        if let conf = season.conf, let w = season.confWins, let l = season.confLosses {
            out.append((record(w, l, season.confTies), conf))
        }
        return out
    }

    // MARK: The schedule (team-pages 10)

    /// The Schedule tab's rows, oldest first: `schedule`; else (a server before 10, or before 11 for a meet sport)
    /// the meets read, or the results and the next game.
    static func games(_ season: TeamSeason) -> [TeamSeason.Game] {
        // A meet sport's schedule from before 11 holds no meet row (its rows carry no kind): its meets read instead.
        if let rows = season.schedule?.rows, !isMeetSport(season) || rows.contains(where: { $0.kind != nil }) {
            return rows
        }
        if let meets = season.meets {
            return meets.sorted { $0.date < $1.date }.map {
                TeamSeason.Game(id: nil, date: $0.date, time: nil, home: $0.home,
                                other: $0.kind == "meet" ? nil : .init(name: $0.other ?? "", logo: $0.logo),
                                us: $0.us, them: $0.them, kind: $0.kind, name: $0.name, round: $0.round,
                                place: $0.place, of: $0.of, score: $0.score)
            }
        }
        var out = season.results.reversed().map {
            TeamSeason.Game(id: nil, date: $0.date, time: nil, home: $0.home,
                            other: .init(name: $0.other, logo: $0.logo), us: Double($0.us), them: Double($0.them))
        }
        if let next = season.next {
            out.append(TeamSeason.Game(id: next.id, date: next.date, time: next.time, home: next.home,
                                       other: next.other, us: nil, them: nil))
        }
        return out
    }

    /// The record card's Last 4: the newest four finals' W, L or T, oldest at the left (the mock's W W W L).
    static func lastFour(_ games: [TeamSeason.Game]) -> [String] {
        games.compactMap(\.mark).suffix(4).map { $0 }
    }

    /// The schedule cut by month, as theScore's: "December" over its games.
    static func months(_ games: [TeamSeason.Game]) -> [(month: String, games: [TeamSeason.Game])] {
        var out: [(month: String, games: [TeamSeason.Game])] = []
        for game in games {
            let month = DateHelpers.townDay(game.date).map { monthFormatter.string(from: $0) } ?? ""
            if out.last?.month == month { out[out.count - 1].games.append(game) } else { out.append((month, [game])) }
        }
        return out
    }

    /// A game's day disc: "19" over "SAT"; a meet over two days "9–10" over its first day's.
    static func disc(_ date: String, end: String? = nil) -> (day: String, weekday: String) {
        guard let day = DateHelpers.townDay(date) else { return ("", "") }
        let first = String(Town.gregorian.component(.day, from: day))
        let last = end.flatMap(DateHelpers.townDay).map { String(Town.gregorian.component(.day, from: $0)) }
        return (last.map { "\(first)–\($0)" } ?? first, weekdayFormatter.string(from: day).uppercased())
    }

    /// Days from today on the Town's clock: 0 today, below 0 a day gone; nil for a date the app can't read.
    static func days(_ date: String, now: Date) -> Int? {
        DateHelpers.townDay(date).map { Town.days(from: now, to: $0) }
    }

    /// A row's right side: a final's score, "No score" ("No result" for a meet) once its last day is gone with
    /// none, else its time. A meet's place is drawn on its own.
    static func trailing(_ game: TeamSeason.Game, now: Date) -> String {
        if let us = game.us, let them = game.them { return "\(score(us))–\(score(them))" }
        if let days = days(game.end ?? game.date, now: now), days < 0 { return game.isMeet ? "No result" : "No score" }
        return game.time ?? ""
    }

    /// A meet sport's Next meet card: the first row still to come (its last day not gone) with no result yet.
    static func nextMeet(_ games: [TeamSeason.Game], now: Date) -> TeamSeason.Game? {
        games.first { ($0.place == nil && $0.us == nil) && (days($0.end ?? $0.date, now: now) ?? -1) >= 0 }
    }

    /// The small line under a row's name: a meet's score ("420 pts"), "Dual" for a meet sport's dual (the mock).
    static func small(_ game: TeamSeason.Game, scoring: String?) -> String? {
        game.isMeet ? points(game, scoring: scoring) : game.kind == "dual" ? "Dual" : nil
    }

    /// Display only, on the Town's clock.
    private static let monthFormatter = townFormatter("MMMM")
    private static let weekdayFormatter = townFormatter("EEE")
    private static func townFormatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Town.timeZone
        f.dateFormat = format
        return f
    }

    // MARK: Meet sports (team-pages 04)

    /// A meet team's record card: its duals (none at 0–0), its furthest finish (State, then Section, then
    /// Conference) and, for gymnastics, its best score. Empty for a game sport, which keeps Overall.
    static func meetBlocks(_ season: TeamSeason) -> [(String, String)] {
        guard let meets = season.meets, !meets.isEmpty else { return [] }
        var out: [(String, String)] = []
        if let s = season.season, s.wins + s.losses + s.ties > 0 { out.append((record(s.wins, s.losses, s.ties), "Duals")) }
        let rank = ["State", "Section", "Conference"]
        if let best = meets.filter({ $0.place != nil && rank.contains($0.round ?? "") })
            .min(by: { (rank.firstIndex(of: $0.round!)!, $1.date) < (rank.firstIndex(of: $1.round!)!, $0.date) }),
           let place = best.place, let round = best.round {
            out.append((ordinal(place), round))
        }
        if season.scoring == "score",
           let top = meets.compactMap({ $0.kind == "dual" ? $0.us : number($0.score) }).max() {
            out.append((score(top), "Best score"))
        }
        return out
    }

    /// "134.63", "134", "131.5": a score as the league wrote it.
    static func score(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        var s = String(format: "%.2f", value)
        while s.hasSuffix("0") { s.removeLast() }
        return s
    }

    /// 1st, 2nd, 3rd, 4th, 11th, 21st.
    static func ordinal(_ n: Int) -> String {
        let end = (11...13).contains(n % 100) ? "th" : [1: "st", 2: "nd", 3: "rd"][n % 10] ?? "th"
        return "\(n)\(end)"
    }

    /// A meet's score under its name: points for a race or a swim meet ("563 pts"), bare for gymnastics and golf.
    static func points(_ meet: TeamSeason.Game, scoring: String?) -> String? {
        guard let s = meet.score.map(shown) else { return nil }
        return scoring == "points" ? "\(s) pts" : s
    }

    /// A meet sport (its results are Meets): "Next meet", "No results yet" in place of a game's words.
    static func isMeetSport(_ season: TeamSeason) -> Bool { season.scoring != nil }

    /// The page's title: "Saint John's Football"; a starred program's tab and card say it the same (friends 18).
    static func title(short: String, activity: String) -> String {
        "\(short) \(sportName(activity))".trimmingCharacters(in: .whitespaces)
    }

    /// The league's "Swim & Dive - Girls" as a person says it: "Girls Swim & Dive".
    static func sportName(_ name: String) -> String {
        guard let r = name.range(of: #"\s+-\s+(Girls|Boys)$"#, options: .regularExpression) else { return name }
        let gender = name[r].split(separator: " ").last.map(String.init) ?? ""
        return "\(gender) \(name[..<r.lowerBound])"
    }

    /// What VoiceOver says for a meet's result: "1st of 11 teams, 563 points".
    static func result(_ meet: TeamSeason.Game, scoring: String?) -> String {
        var words = meet.place.map(ordinal) ?? ""
        if let of = meet.of { words += " of \(of) teams" }
        if let s = meet.score { words += scoring == "points" ? ", \(s) points" : ", score \(s)" }
        return words
    }

    /// A value's number for sorting: "4972" 4972, ".352" 0.352, "80.08%" 80.08, "+3" 3; nil for "-" or nothing.
    static func number(_ value: String?) -> Double? {
        guard let value else { return nil }
        return Double(value.replacingOccurrences(of: "%", with: "").replacingOccurrences(of: "+", with: ""))
    }

    /// A value as the page shows it: a whole number past 999 with its comma, anything else as the school wrote it.
    static func shown(_ value: String?) -> String {
        guard let value else { return "–" }
        if let n = Int(value), n >= 1000 { return n.formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US"))) }
        return value
    }

    /// The tab's players with a line in it, best first by `column`, then by name so a tie never swaps.
    static func ranked(_ players: [TeamSeason.Player], tab: String, by column: String) -> [TeamSeason.Player] {
        players.filter { $0.stats[tab] != nil }.sorted {
            let a = number($0.stats[tab]?[column]) ?? -.infinity, b = number($1.stats[tab]?[column]) ?? -.infinity
            return a != b ? a > b : $0.name < $1.name
        }
    }

    // MARK: The team before a coach enters stats (team-pages 16, mock `references/team-players-list/`)

    /// Someone has a line in a tab the page shows; with none the Players tab lists the team (`squad`).
    static func hasStats(_ season: TeamSeason) -> Bool {
        season.tabs.contains { tab in season.players.contains { $0.stats[tab.name] != nil } }
    }

    /// The team by position, each position by shirt number. A player of two ("WR/DB") goes by the first. Players whose
    /// position the app doesn't know come last under "Players"; a team with none known is one list with no heading.
    static func squad(_ season: TeamSeason) -> [(heading: String?, players: [TeamSeason.Player])] {
        let name = season.activity.name.lowercased()
        let groups = positions.first { $0.sports.contains(where: name.contains) }?.groups ?? []
        let players = season.players.sorted {
            let a = $0.uni.flatMap { Int($0) } ?? .max, b = $1.uni.flatMap { Int($0) } ?? .max
            return a != b ? a < b : $0.name < $1.name
        }
        func group(_ p: TeamSeason.Player) -> Int? {
            let code = p.pos?.split(separator: "/").first.map { $0.uppercased() }
            return groups.firstIndex { $0.codes.contains(code ?? "") }
        }
        let cut = Dictionary(grouping: players, by: group)
        var out: [(heading: String?, players: [TeamSeason.Player])] = groups.indices.compactMap { i in
            cut[i].map { ($0.count == 1 ? groups[i].one : groups[i].many, $0) }
        }
        if let rest = cut[nil] { out.append((out.isEmpty ? nil : "Players", rest)) }
        return out
    }

    private typealias Position = (one: String, many: String, codes: Set<String>)
    /// Each sport's positions in the order its page lists them, with the letters Bound's coaches pick from.
    private static let positions: [(sports: [String], groups: [Position])] = [
        (["basketball"], [("Guard", "Guards", ["G", "PG", "SG"]), ("Forward", "Forwards", ["F", "SF", "PF"]),
                          ("Center", "Centers", ["C"])]),
        (["hockey"], [("Forward", "Forwards", ["F", "C", "W", "LW", "RW"]), ("Defense", "Defense", ["D", "LD", "RD"]),
                      ("Goalie", "Goalies", ["G"])]),
        (["soccer"], [("Goalkeeper", "Goalkeepers", ["GK", "G"]), ("Defender", "Defenders", ["D"]),
                      ("Midfielder", "Midfielders", ["MF", "M"]), ("Forward", "Forwards", ["F", "W", "ST"])]),
        (["football"], [("Quarterback", "Quarterbacks", ["QB"]), ("Running back", "Running backs", ["RB", "FB"]),
                        ("Receiver", "Receivers", ["WR"]), ("Tight end", "Tight ends", ["TE"]),
                        ("Offensive line", "Offensive line", ["OL", "OT", "OG", "C", "G", "T"]),
                        ("Defensive line", "Defensive line", ["DL", "DE", "DT", "NG", "NT"]),
                        ("Linebacker", "Linebackers", ["LB", "ILB", "OLB", "MLB"]),
                        ("Defensive back", "Defensive backs", ["DB", "CB", "S", "FS", "SS"]),
                        ("Kicker", "Kickers", ["K", "P"])]),
        (["volleyball"], [("Outside hitter", "Outside hitters", ["OH"]),
                          ("Middle hitter", "Middle hitters", ["MH", "MB"]),
                          ("Right side", "Right side", ["RS", "OPP"]), ("Setter", "Setters", ["S"]),
                          ("Libero", "Liberos", ["L"]),
                          ("Defensive specialist", "Defensive specialists", ["DS"])]),
        (["baseball", "softball"], [("Pitcher", "Pitchers", ["P", "RHP", "LHP"]), ("Catcher", "Catchers", ["C"]),
                                    ("Infielder", "Infielders", ["IF", "1B", "2B", "3B", "SS"]),
                                    ("Outfielder", "Outfielders", ["OF", "LF", "CF", "RF"])]),
    ]

    struct Leader: Hashable { let uni: String?; let label: String; let name: String; let value: String; let unit: String }

    /// The Leaders card: each tab's leader lines, the top player by its column ("4,972" over "yds · 58 TD").
    static func leaders(_ season: TeamSeason) -> [Leader] {
        season.tabs.flatMap { tab in
            tab.leaders.compactMap { lead -> Leader? in
                guard let top = ranked(season.players, tab: tab.name, by: lead.col).first,
                      let line = top.stats[tab.name], number(line[lead.col]) ?? 0 > 0 else { return nil }
                let also = lead.also.flatMap { col in
                    line[col].flatMap { v in number(v) ?? 0 > 0 ? "\(shown(v)) \(col)" : nil } }
                return Leader(uni: top.uni, label: lead.label, name: top.name, value: shown(line[lead.col]),
                              unit: [lead.unit, also].compactMap { $0 }.joined(separator: " · "))
            }
        }
    }
}

/// A sport's row on its school's page pushes this (`ShellPages`).
struct TeamSeasonRoute: Hashable {
    let activity: TeamProfile.Activity
    let team: Game.Team
}

@MainActor @Observable
final class TeamSeasonModel {
    let route: TeamSeasonRoute
    private let api: CommunityAPI
    private(set) var season: TeamSeason?
    /// The next game's Event card, for its page and Going.
    private(set) var nextCard: FeedCardItem?
    /// Each scheduled game's Event card by its id, so its row opens the game page (team-pages 10).
    private(set) var cards: [String: FeedCardItem] = [:]
    private(set) var failed = false
    /// A club's or arts activity's coming Events, from its school's `school_feed` (BP app school-feed 03); nil for a
    /// sport and until read.
    private(set) var coming: [SchoolFeed.Card]?
    /// Its `activity_seasons` row for this school year: when it starts, and Sign up.
    private(set) var row: ActivitySeason?

    init(route: TeamSeasonRoute, supabase: Supabase? = nil) {
        self.route = route
        api = CommunityAPI(supabase ?? .app)
    }

    var isSport: Bool { route.activity.kind == "sport" }

    func load() async {
        let id = route.activity.id
        async let seasonRow = try? api.activitySeason(id)
        async let read = try? api.teamSeason(id)
        if let read = await read {
            season = read.season
            nextCard = read.next
            cards = read.cards
            // A server before team-pages 10 sends no schedule: the next game's row still opens its page.
            if let next = read.season.next, cards[next.id] == nil { cards[next.id] = read.next }
        }
        if !isSport, let team = route.team.id ?? season?.team.id, let feed = try? await api.schoolFeed(team, cards: 0) {
            // Yesterday's finals lead `school_feed`'s coming list; they aren't coming up. Only this activity's cards are
            // read (school-feed 06).
            var mine = SchoolFeed(coming: feed.coming.filter { $0.activity == id && !SchoolEvents.before($0, now: .now) },
                                  past: [])
            let ids = mine.coming.map(\.id)
            if ids.isEmpty {
                coming = []
            } else if let cards = try? await api.schoolCards(team, ids: ids) {
                mine.fill(cards, asked: Set(ids))
                coming = mine.coming
            }
        }
        row = await seasonRow
        failed = season == nil
    }
}

extension CommunityAPI {
    /// One team's page (`team_season`), its next game's Event card and each scheduled game's, read as
    /// `get_event_card` gives one; a card the app can't read leaves its row as one that doesn't open.
    func teamSeason(_ activity: String) async throws
        -> (season: TeamSeason, next: FeedCardItem?, cards: [String: FeedCardItem])? {
        let data = try await db.rpc("team_season", ["p_activity": activity], anon: true)
        guard let season = try? Supabase.decode(data, as: TeamSeason.self) else { return nil }
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        var cards: [String: FeedCardItem] = [:]
        for row in json?["schedule"] as? [[String: Any]] ?? [] {
            if let id = row["id"] as? String, let card = Self.teamCard(row["card"]) { cards[id] = card }
        }
        return (season, Self.teamCard((json?["next"] as? [String: Any])?["card"]), cards)
    }

    /// An Event card inside `team_season`'s answer, read as `get_event_card` gives one.
    static func teamCard(_ card: Any?) -> FeedCardItem? {
        guard let card, !(card is NSNull),
              let data = try? JSONSerialization.data(withJSONObject: [["card": card]]) else { return nil }
        return (try? myGoingRows(from: data).first).map { FeedCardItem($0) }
    }
}

/// The page's sizes: the school page's (SchoolMetric) and the mock's 300 pt photos, 60 pt logo, 36 pt number discs.
nonisolated enum TeamSeasonMetric {
    static let photos: CGFloat = 300
    static let logo: CGFloat = 60
    /// The school's logo at the top of a page with no photo (school-feed 03, mock phone 4).
    static let bigLogo: CGFloat = 132
    static let opponent: CGFloat = 32
    static let side: CGFloat = 52
    /// The dots' and the credit's chips above the photo's foot.
    static let chipFoot: CGFloat = 12
    /// The schedule (theScore's, the mock): a 42 pt day disc, a 26 pt logo, 62 pt rows, the tabs' 46 pt row.
    static let dayDisc: CGFloat = 42
    static let rowLogo: CGFloat = 26
    static let gameRow: CGFloat = 62
    static let tabs: CGFloat = 46
    /// The rule between two games starts past the disc and the logo.
    static let ruleInset: CGFloat = 70
    /// Last 4's discs.
    static let mark: CGFloat = 26
    static let markInset: CGFloat = 14
    /// The team's list (team-pages 16, the mock): 44 pt rows, a name 36 pt past its number.
    static let playerRow: CGFloat = 44
    static let number: CGFloat = 36
    /// A Leaders tile's width once there are more than three to swipe.
    static let tile: CGFloat = 118
}

/// The team page's two tabs (team-pages 10).
enum TeamTab: String, CaseIterable { case schedule = "Schedule", players = "Players" }

struct TeamSeasonPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(RealLifeActions.self) private var actions
    @State private var model: TeamSeasonModel
    @State private var page: Int? = 0
    @State private var shown: Set<URL> = []
    @State private var gone: Set<URL> = []
    @State private var folded = false
    @State private var tab: TeamTab = .schedule
    /// Where the inline tabs' top and the bar's foot sit on screen: once the tabs pass under the bar, a copy shows in it.
    @State private var tabsTop: CGFloat = .infinity
    @State private var barFoot: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(route: TeamSeasonRoute) {
        _model = State(initialValue: TeamSeasonModel(route: route))
    }

    private var route: TeamSeasonRoute { model.route }
    /// The Town's colleges, whose teams keep Follow; a high school's or younger team gets a star (BP app team-pages 07,
    /// Jesse 2026-12-09). A new town adds its own, as the Town feed's `own_teams`.
    static let colleges: Set<String> = ["saint-johns", "saint-benedict"]
    /// "Kennedy PTO": a club's or arts activity's name as its chip says it (school-feed 03, the mock).
    private var title: String {
        let name = route.activity.name
        return TeamSeasonWords.title(short: short, activity: model.isSport ? name : SchoolEvents.name(name))
    }
    /// The school's short name and logo: the page it came from, else `team_season`'s (a page opened
    /// from a link carries neither).
    private var short: String { route.team.short.isEmpty ? (model.season?.team.short ?? "") : route.team.short }
    private var logo: URL? { route.team.logo ?? model.season?.team.logo.flatMap(URL.init(string:)) }

    var body: some View {
        let colors = schoolColors
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                photos(colors)
                VStack(spacing: 0) {
                    who
                    if let season = model.season {
                        Group {
                            if model.isSport { content(season) } else { comingUp }
                        }
                        .transition(.opacity)
                    } else if model.failed {
                        PageNote.failedOnDark { await model.load() }
                            .padding(.top, PageNoteMetric.inline)
                    } else {
                        SchoolRowsSkeleton(icon: false)
                    }
                }
                .padding(.horizontal, SchoolMetric.side)
                .animation(Motion.smooth, value: model.season == nil)
            }
            .padding(.bottom, 40)
            .background(alignment: .top) { TeamPage.fade(colors).padding(.top, TeamSeasonMetric.photos - 160) }
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > TeamSeasonMetric.photos - SchoolMetric.bar
        } action: { _, now in
            withAnimation(.easeOut(duration: reduceMotion ? 0 : 0.2)) { folded = now }
        }
        .ignoresSafeArea(edges: .top)
        .refreshable { await Task { await model.load() }.value }
        .background(colors.deep.ignoresSafeArea())
        .overlay(alignment: .top) { bar(colors) }
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.load() }
        .onAppear { AppearanceStore.shared.releaseClock() }
    }

    // MARK: Top

    /// The photo on show's credit ("Saint John's Athletics"), once the photo itself is there.
    private func credit(_ urls: [URL]) -> String? {
        guard urls.indices.contains(page ?? 0), PhotoPager.isShown(urls[page ?? 0], in: shown) else { return nil }
        let url = urls[page ?? 0].absoluteString
        return model.season?.photos.first { $0.url == url }?.credit
    }

    private var urls: [URL] {
        (model.season?.photos ?? []).compactMap { URL(string: $0.url) }.filter { !gone.contains($0) }
    }

    /// Read, and no photo of it found: the school's logo stands in at the top, and the name row drops its own.
    private var noPhoto: Bool { model.season != nil && urls.isEmpty }

    private func photos(_ colors: TeamPage.SchoolColors) -> some View {
        ZStack(alignment: .bottom) {
            if noPhoto {
                // The school's logo, 132 pt, centred on its colour lit to its own colour, top to foot (mock phone 4).
                LinearGradient(colors: [colors.lit, colors.top], startPoint: .top, endPoint: .bottom)
                LogoDisc(logo: logo, initial: short.initial, logoSide: TeamSeasonMetric.bigLogo,
                         letter: .sansSemibold(60), fits: true, disc: false)
                    .frame(width: TeamSeasonMetric.bigLogo, height: TeamSeasonMetric.bigLogo)
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            } else if urls.isEmpty {
                colors.lit
            } else {
                PhotoPager(urls: urls, page: $page, shown: $shown, value: "Photo \((page ?? 0) + 1) of \(urls.count)",
                           onFailure: { gone.insert($0) })
            }
            // The photo ends in a straight line, no fade (team-pages 13, Jesse, 2026-12-26), so the dots and the credit
            // bring their own dark chips, as an Event page's do.
            if urls.count > 1 {
                EventPageDots(count: urls.count, page: CGFloat(page ?? 0))
                    .padding(.bottom, TeamSeasonMetric.chipFoot)
                    .animation(.easeOut(duration: 0.2), value: page)
            }
            if let credit = credit(urls) {
                PhotoCredit(names: [credit])
                    .padding(.trailing, SchoolMetric.side - PhotoCredit.edgeInset)
                    .padding(.bottom, TeamSeasonMetric.chipFoot - PhotoCredit.edgeInset)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(height: TeamSeasonMetric.photos)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var who: some View {
        HStack(spacing: 12) {
            // Once read, so a page with no photo never shows it only to take it away.
            if model.season != nil && !noPhoto {
                LogoDisc(logo: logo, initial: short.initial, logoSide: TeamSeasonMetric.logo,
                         letter: .sansSemibold(28), fits: true, disc: false)
                    .frame(width: TeamSeasonMetric.logo, height: TeamSeasonMetric.logo)
            }
            Text(title)
                .font(.display(24))
                .foregroundStyle(Hue.nameOnDark)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: TeamSeasonMetric.logo)
        .padding(.horizontal, 5)
        .padding(.top, SchoolMetric.gap)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// The team has a Players tab: its school or college posts player stats.
    private var hasTabs: Bool { !(model.season?.tabs.isEmpty ?? true) }
    /// The inline tabs have passed under the bar, so the bar shows its copy (the mock's pinned look).
    private var pinned: Bool { hasTabs && tabsTop < barFoot }

    private func bar(_ colors: TeamPage.SchoolColors) -> some View {
        VStack(spacing: 0) {
            barRow(colors)
            if pinned {
                TeamTabs(tab: $tab)
                    .transition(.opacity)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY + SchoolMetric.bar } action: { barFoot = $0 }
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(colors.deep.opacity(0.55))
                .opacity(folded ? 1 : 0)
                .ignoresSafeArea(edges: .top)
        }
        // Until the bar folds, a shade under the clock and the buttons: it holds still as a pale photo scrolls under it.
        .background {
            if !noPhoto {
                LinearGradient(colors: [Hue.nameShadow.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .opacity(folded ? 0 : 1)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: reduceMotion ? 0 : 0.2), value: pinned)
    }

    private func barRow(_ colors: TeamPage.SchoolColors) -> some View {
        ZStack {
            HStack(spacing: 8) {
                LogoDisc(logo: logo, initial: short.initial, logoSide: TeamSeasonMetric.rowLogo,
                         letter: .sansBold(12), fits: true, disc: false)
                    .frame(width: TeamSeasonMetric.rowLogo, height: TeamSeasonMetric.rowLogo)
                Text(title)
                    .font(.displaySemi(17))
                    .foregroundStyle(Hue.nameOnDark)
                    .lineLimit(1)
            }
            .padding(.horizontal, SchoolMetric.titleInset - TeamSeasonMetric.rowLogo - 8)
            .opacity(folded ? 1 : 0)
            .accessibilityHidden(true)
            HStack {
                TopBack(.glass(tint: colors.glass)) { dismiss() }
                Spacer()
                // Once the season says whose team it is, so a college's Follow never shows a star first; a failed read
                // still gets the star.
                if model.season != nil || model.failed {
                    let college = Self.colleges.contains(model.season?.team.slug ?? "")
                    SchoolFollow(target: FollowTarget(type: .activity, id: route.activity.id), name: title,
                                 tint: colors.glass, star: college ? nil : colors.star)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, SchoolMetric.barSide)
        }
        .frame(height: SchoolMetric.bar)
    }

    // MARK: Cards

    @ViewBuilder
    private func content(_ season: TeamSeason) -> some View {
        // A team with nothing read yet (most high schools until their morning read): one plain line, not a blank page.
        let meetBlocks = TeamSeasonWords.meetBlocks(season)
        let meet = TeamSeasonWords.isMeetSport(season)
        let games = TeamSeasonWords.games(season)
        if season.season == nil, season.next == nil, games.isEmpty, meetBlocks.isEmpty, season.players.isEmpty {
            // Out of its season, when it comes back or starts, in place of "No games yet" (school-feed 03).
            QuietCard(words: TeamSeasonWords.isMeetSport(season) ? "No results yet" : "No games yet",
                      quiet: ActivityQuiet.make(name: route.activity.name, sport: true, row: model.row, now: .now))
        }
        if !meetBlocks.isEmpty {
            recordCard(meetBlocks, last: [])
        } else if let record = season.season {
            recordCard(TeamSeasonWords.blocks(record), last: TeamSeasonWords.lastFour(games))
        }
        if hasTabs {
            TeamTabs(tab: $tab)
                .padding(.horizontal, -SchoolMetric.side)
                .padding(.top, 14)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { tabsTop = $0 }
                .accessibilityHidden(pinned)
        }
        if !hasTabs || tab == .schedule {
            if meet {
                // The first meet to come (team-pages 11): Attend only when the app has its Event.
                if let next = TeamSeasonWords.nextMeet(games, now: .now) { nextMeet(next) }
            } else if let next = season.next {
                nextGame(next, season)
            }
            if !games.isEmpty {
                schedule(games, scoring: season.scoring)
            } else if hasTabs {
                // Its players are posted but no game yet: the tab says so rather than stand blank.
                QuietCard(words: meet ? "No results yet" : "No games yet",
                          quiet: ActivityQuiet.make(name: route.activity.name, sport: true, row: model.row, now: .now))
            }
        } else {
            PlayersTab(season: season)
        }
    }

    /// A club's or arts activity's Events, soonest first, as the school page's small cards; nothing coming, the empty
    /// card (mock phones 3 and 4).
    @ViewBuilder
    private var comingUp: some View {
        let coming = model.coming ?? []
        if coming.isEmpty {
            QuietCard(words: "Nothing coming up",
                      quiet: ActivityQuiet.make(name: route.activity.name, sport: false, row: model.row, now: .now))
        } else {
            let school = model.season?.team.name ?? route.team.name
            VStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
                Text("Coming up")
                    .appleFont(18, weight: .semibold)
                    .foregroundStyle(Hue.nameOnDark)
                    .frame(minHeight: PageMetric.tapMin)
                    .padding(.horizontal, SmallCardMetric.side)
                    .accessibilityAddTraits(.isHeader)
                ForEach(coming.compactMap(\.event)) { event in
                    let item = FeedCardItem(event)
                    SmallEventCard(item: item, onShare: { ShareCenter.shared.present(.event(item)) },
                                   school: SmallCardSchool(name: school, logo: logo, label: nil,
                                                           title: SchoolEvents.title(item.title),
                                                           place: SchoolEvents.place(SmallEventCard.place(item),
                                                                                     school: school)))
                }
            }
            .padding(.horizontal, -SchoolMetric.side)
            .padding(.top, 8)
        }
    }

    /// Overall, the conference's and the average score; for a meet sport its duals, furthest finish and best score.
    private func recordCard(_ blocks: [(String, String)], last: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                VStack(spacing: 2) {
                    Text(block.0)
                        .font(.sansBold(30))
                        .monospacedDigit()
                        .foregroundStyle(Hue.nameOnDark)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(block.1)
                        .font(.sans(13))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.65))
                }
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    if i > 0 { Rectangle().fill(Hue.nameOnDark.opacity(0.15)).frame(width: 0.5).padding(.vertical, 4) }
                }
            }
            if !last.isEmpty {
                VStack(spacing: 2) {
                    HStack(spacing: 6) {
                        ForEach(Array(last.enumerated()), id: \.offset) { _, mark in
                            Text(mark)
                                .font(.sansBold(14))
                                .foregroundStyle(mark == "W" ? Hue.onBrandDisc : Hue.nameOnDark)
                                .frame(width: TeamSeasonMetric.mark, height: TeamSeasonMetric.mark)
                                .background(Circle().fill(mark == "W" ? Hue.now : Hue.nameOnDark.opacity(0.14)))
                        }
                    }
                    .frame(height: 36)
                    Text("Last \(last.count)")
                        .font(.sans(13))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.65))
                }
                // As wide as its four discs and a gap each side: a quarter of the card is narrower than they are.
                .padding(.horizontal, TeamSeasonMetric.markInset)
                .fixedSize()
                .overlay(alignment: .leading) {
                    Rectangle().fill(Hue.nameOnDark.opacity(0.15)).frame(width: 0.5).padding(.vertical, 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Last \(last.count): " + last.map { ["W": "win", "L": "loss", "T": "tie"][$0] ?? $0 }
                    .joined(separator: ", "))
            }
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
    }

    private func nextGame(_ next: TeamSeason.Next, _ season: TeamSeason) -> some View {
        Group {
            if let card = model.nextCard {
                // The whole card opens the game; Attend stays its own button (Jesse's pick 1: the arrow goes).
                NextCard(card: card, hint: "Opens the game") { matchup(next, season) }
            } else {
                matchup(next, season).schoolCard()
            }
        }
        .accessibilityElement(children: .contain)
        .padding(.top, SchoolMetric.gap)
    }

    /// A meet sport's Next meet (the mock): the meet's flag, or a dual's other team, its name and time; the whole card
    /// opens its Event, with Attend under it, when the app has one.
    private func nextMeet(_ next: TeamSeason.Game) -> some View {
        Group {
            if let id = next.id, let card = model.cards[id] {
                NextCard(card: card, hint: "Opens the meet") { meetLine(next) }
            } else {
                meetLine(next).schoolCard()
            }
        }
        .accessibilityElement(children: .contain)
        .padding(.top, SchoolMetric.gap)
    }

    private func meetLine(_ next: TeamSeason.Game) -> some View {
        VStack(spacing: 0) {
            let today = TeamSeasonWords.days(next.date, now: .now) == 0
            heading("Next meet · " + (today ? "Today" : TeamPage.day(next.date) ?? next.date))
            HStack(spacing: 12) {
                badge(next, side: TeamSeasonMetric.side * 0.9)
                VStack(alignment: .leading, spacing: 2) {
                    Text((next.home == false ? "at " : "") + next.title)
                        .font(.sansBold(18))
                        .lineLimit(1)
                    if let time = next.time {
                        Text(time).font(.sans(15)).foregroundStyle(Hue.nameOnDark.opacity(0.6))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Hue.nameOnDark)
            .padding(.horizontal, SchoolMetric.rowPad)
            .padding(.top, 6)
            .padding(.bottom, 14)
        }
    }

    /// A row's round picture: a meet's flag in a quiet disc (the mock), else the other team's logo.
    @ViewBuilder
    private func badge(_ game: TeamSeason.Game, side: CGFloat) -> some View {
        if game.isMeet {
            Image(systemName: "flag.fill")
                .font(.glyph(side * 0.46, weight: .semibold))
                .foregroundStyle(Hue.nameOnDark.opacity(0.85))
                .frame(width: side, height: side)
                .background(Hue.nameOnDark.opacity(0.14), in: Circle())
                .accessibilityHidden(true)
        } else {
            LogoDisc(logo: game.other?.logo.flatMap(URL.init(string:)), initial: game.title.initial,
                     logoSide: side, letter: .sansBold(side * 0.46), fits: true, disc: false)
                .frame(width: side, height: side)
        }
    }

    private func matchup(_ next: TeamSeason.Next, _ season: TeamSeason) -> some View {
        VStack(spacing: 0) {
            let word = TeamSeasonWords.isMeetSport(season) ? "Next meet" : "Next game"
            heading(TeamSeasonWords.days(next.date, now: .now) == 0 ? "\(word) · Today" : word)
            HStack {
                side(logo: logo, name: short)
                VStack(spacing: 2) {
                    Text(TeamPage.day(next.date) ?? next.date)
                        .font(.sansSemibold(17))
                    if let time = next.time {
                        Text(time).font(.sans(15)).foregroundStyle(Hue.nameOnDark.opacity(0.6))
                    }
                }
                .frame(maxWidth: .infinity)
                side(logo: next.other.logo.flatMap(URL.init(string:)), name: next.other.name)
            }
            .foregroundStyle(Hue.nameOnDark)
            .padding(.horizontal, SchoolMetric.rowPad)
            .padding(.vertical, 10)
            if let occasion = next.occasion {
                Text(occasion)
                    .font(.sans(15))
                    .foregroundStyle(Hue.nameOnDark.opacity(0.6))
                    .padding(.bottom, 10)
            }
        }
    }

    /// The season by month, theScore's: a day disc, the other team, a final's score or the time; a game with its
    /// Event opens its page.
    private func schedule(_ games: [TeamSeason.Game], scoring: String?) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(TeamSeasonWords.months(games).enumerated()), id: \.offset) { _, month in
                ListHeading(words: month.month)
                ForEach(Array(month.games.enumerated()), id: \.offset) { i, game in
                    gameRow(game, scoring: scoring)
                        .overlay(alignment: .top) {
                            if i > 0 {
                                Rectangle().fill(Hue.nameOnDark.opacity(0.08)).frame(height: 1)
                                    .padding(.leading, TeamSeasonMetric.ruleInset)
                            }
                        }
                }
            }
        }
        .padding(.horizontal, -SchoolMetric.side)
        .padding(.top, 4)
    }

    @ViewBuilder
    private func gameRow(_ game: TeamSeason.Game, scoring: String?) -> some View {
        if let id = game.id, let card = model.cards[id] {
            NavigationLink(value: card) { gameLine(game, scoring: scoring, opens: true) }
                .buttonStyle(.press(.row))
        } else {
            gameLine(game, scoring: scoring, opens: false)
        }
    }

    private func gameLine(_ game: TeamSeason.Game, scoring: String?, opens: Bool) -> some View {
        let disc = TeamSeasonWords.disc(game.date, end: game.end)
        let today = TeamSeasonWords.days(game.date, now: .now) == 0
        return HStack(spacing: 12) {
            VStack(spacing: 1) {
                // A two-day meet's "9–10" takes the mock's smaller size to fit the disc.
                Text(disc.day).font(.sansBold(disc.day.count > 2 ? 12 : 16))
                Text(disc.weekday)
                    .appleFont(9, weight: .semibold)
                    .foregroundStyle(today ? schoolColors.top : Hue.nameOnDark.opacity(0.6))
            }
            .monospacedDigit()
            .foregroundStyle(today ? Hue.onBrandDisc : Hue.nameOnDark)
            .frame(width: TeamSeasonMetric.dayDisc, height: TeamSeasonMetric.dayDisc)
            .background(Circle().fill(today ? Hue.nameOnDark : Hue.nameOnDark.opacity(0.1)))
            badge(game, side: TeamSeasonMetric.rowLogo)
            VStack(alignment: .leading, spacing: 0) {
                Text(game.title)
                    .font(.sans(17))
                    .lineLimit(1)
                if let small = TeamSeasonWords.small(game, scoring: scoring) {
                    Text(small)
                        .font(.sans(13))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                        .lineLimit(1)
                        .accessibilityHidden(game.place != nil)  // the place's label says the points
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let place = game.place {
                // A meet's place, 1st to 3rd in the mock's gold, then "of 11".
                HStack(spacing: 0) {
                    Text(TeamSeasonWords.ordinal(place))
                        .font(.sansBold(17))
                        .foregroundStyle(place <= 3 ? Hue.podium : Hue.nameOnDark)
                    if let of = game.of {
                        Text(" of \(of)")
                            .font(.sans(15))
                            .foregroundStyle(Hue.nameOnDark.opacity(0.6))
                    }
                }
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(TeamSeasonWords.result(game, scoring: scoring))
            } else if let mark = game.mark {
                HStack(spacing: 5) {
                    Text(mark).foregroundStyle(mark == "W" ? Hue.now : Hue.nameOnDark.opacity(0.5))
                    Text(TeamSeasonWords.trailing(game, now: .now))
                }
                .font(.sansSemibold(16))
                .monospacedDigit()
            } else {
                Text(TeamSeasonWords.trailing(game, now: .now))
                    .font(.sans(15))
                    .foregroundStyle(Hue.nameOnDark.opacity(0.6))
            }
            Image(systemName: "chevron.right")
                .font(.glyph(12, weight: .semibold))
                .foregroundStyle(Hue.nameOnDark.opacity(0.35))
                .opacity(opens ? 1 : 0)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Hue.nameOnDark)
        .padding(.horizontal, SchoolMetric.rowPad)
        .frame(height: TeamSeasonMetric.gameRow)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func side(logo: URL?, name: String) -> some View {
        VStack(spacing: 6) {
            LogoDisc(logo: logo, initial: name.initial, logoSide: TeamSeasonMetric.side * 0.8, letter: .sansBold(22))
                .frame(width: TeamSeasonMetric.side, height: TeamSeasonMetric.side)
            Text(name)
                .font(.sansSemibold(15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: 110)
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .font(.displaySemi(15))
            .foregroundStyle(Hue.nameOnDark.opacity(0.7))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SchoolMetric.rowPad)
            .padding(.top, 10)
            .padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private var schoolColors: TeamPage.SchoolColors {
        TeamPage.colors(model.season?.team.colors?.compactMap(Game.Team.rgb(hex:)) ?? route.team.colors)
    }
}

/// The team page's empty card: its plain words, or "Off season" over when it comes back or starts, and Sign up (BP app
/// school-feed 03, mock phones 5 and 6).
private struct QuietCard: View {
    let words: String
    let quiet: ActivityQuiet

    var body: some View {
        VStack(spacing: 2) {
            lines
            if let url = quiet.signUp {
                Button { InAppBrowser.open(url) } label: {
                    Text("Sign up")
                        .font(.displaySemi(15))
                        .foregroundStyle(Hue.onBrandDisc)
                        .padding(.horizontal, 20)
                        .frame(height: 36)
                        .background(Capsule().fill(Hue.nameOnDark))
                        .contentShape(Rectangle().inset(by: -4))
                }
                .buttonStyle(.press(.squish))
                .padding(.top, 14)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
    }

    /// Read as one line by VoiceOver; Sign up stays its own button.
    private var lines: some View {
        VStack(spacing: 2) {
            if let small = quiet.small {
                Text(small)
                    .font(.sans(15))
                    .foregroundStyle(Hue.nameOnDark.opacity(0.6))
            }
            if let big = quiet.big {
                Text(big)
                    .font(.sansSemibold(17))
                    .foregroundStyle(Hue.nameOnDark)
            } else {
                Text(words)
                    .font(.sans(15))
                    .foregroundStyle(Hue.nameOnDark.opacity(0.6))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The next game's Going: a white pill as the mock drew it, see-through once you're going (the card opens the game).
private struct NextCard<Face: View>: View {
    let card: FeedCardItem
    let hint: String
    @ViewBuilder let face: Face
    /// The card's own link is down: the card sinks whole, Attend with it.
    @State private var pressed = false

    var body: some View {
        VStack(spacing: 0) {
            NavigationLink(value: card) { face.contentShape(Rectangle()) }
                .buttonStyle(PressReport(down: $pressed))
                .accessibilityHint(hint)
            NextGameButtons(card: card)
                .padding(.horizontal, SchoolMetric.rowPad)
                .padding(.bottom, 10)
        }
        .schoolCard()
        .press(.squish, down: pressed)
    }
}

private struct NextGameButtons: View {
    let card: FeedCardItem
    @Environment(RealLifeActions.self) private var actions

    var body: some View {
        let going = actions.going(card).isGoing
        HStack(spacing: 8) {
            Button { actions.toggleGoing(card) } label: {
                Text(going ? "Going" : "Attend")
                    .font(.displaySemi(17))
                    .foregroundStyle(going ? Hue.nameOnDark : Hue.onBrandDisc)
                    .frame(maxWidth: .infinity, minHeight: SchoolMetric.bar)
                    .background(Capsule().fill(going ? Hue.nameOnDark.opacity(0.2) : Hue.nameOnDark))
            }
            .buttonStyle(.press(.squish))
            .accessibilityAddTraits(going ? .isSelected : [])
        }
        .animation(.easeInOut(duration: RealLifeActions.flip), value: going)
    }
}

/// The page's two tabs, theScore's: the words left, a white line under the picked one sliding to the next (team-pages 10,
/// the mock). The page shows it under the record, and the bar a copy once that one passes under it.
private struct TeamTabs: View {
    @Binding var tab: TeamTab
    @Namespace private var line
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 28) {
            ForEach(TeamTab.allCases, id: \.self) { t in
                Button {
                    guard t != tab else { return }
                    Haptics.selection()
                    withAnimation(reduceMotion ? nil : Motion.snappy) { tab = t }
                } label: {
                    Text(t.rawValue)
                        .font(.displaySemi(16))
                        .foregroundStyle(Hue.nameOnDark.opacity(t == tab ? 1 : 0.5))
                        .padding(.bottom, 11)
                        .overlay(alignment: .bottom) {
                            if t == tab {
                                Rectangle().fill(Hue.nameOnDark).frame(height: 3)
                                    .matchedGeometryEffect(id: "line", in: line)
                            }
                        }
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .accessibilityAddTraits(t == tab ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .frame(height: TeamSeasonMetric.tabs)
        .overlay(alignment: .bottom) { Rectangle().fill(Hue.nameOnDark.opacity(0.12)).frame(height: 1) }
    }
}

/// What cuts a tab's list: a month of the Schedule, a position of the team.
private struct ListHeading: View {
    let words: String

    var body: some View {
        Text(words)
            .appleFont(18, weight: .bold)
            .foregroundStyle(Hue.nameOnDark)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SchoolMetric.rowPad)
            .padding(.top, 18)
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The Players tab (theScore's player stats, the mock's B): the leaders as tiles, sideways past three, then every
/// player's line a stat tab at a time, sorted by the column tapped. Before a coach enters stats, the team by position
/// (theScore's Squad, team-pages 16).
private struct PlayersTab: View {
    let season: TeamSeason

    @State private var tab: String = ""
    @State private var sortBy: [String: String] = [:]
    /// The screen's width, so a narrow table still spreads across it.
    @State private var width: CGFloat = 0

    var body: some View {
        let leaders = TeamSeasonWords.leaders(season)
        let current = season.tabs.first { $0.name == tab } ?? season.tabs.first
        VStack(spacing: 0) {
            if season.players.isEmpty {
                Text("No player stats yet")
                    .font(.sans(15))
                    .foregroundStyle(Hue.nameOnDark.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .schoolCard()
                    .padding(.top, SchoolMetric.gap)
            } else if !TeamSeasonWords.hasStats(season) {
                squad
            } else {
                if !leaders.isEmpty { tiles(leaders) }
                if season.tabs.count > 1 {
                    Picker("Stats", selection: $tab) {
                        ForEach(season.tabs, id: \.name) { Text($0.name).tag($0.name) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, SchoolMetric.gap)
                }
                if let current {
                    // A sport with many columns swipes sideways, as theScore's, so a name is never cut short.
                    ScrollView(.horizontal, showsIndicators: false) { table(current) }
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                        .padding(.horizontal, -SchoolMetric.side)
                }
            }
        }
        .onAppear { if tab.isEmpty { tab = season.tabs.first?.name ?? "" } }
    }

    /// Who is on the team: a position, then its players, number and name.
    private var squad: some View {
        VStack(spacing: 0) {
            ForEach(Array(TeamSeasonWords.squad(season).enumerated()), id: \.offset) { _, group in
                if let heading = group.heading { ListHeading(words: heading) }
                ForEach(Array(group.players.enumerated()), id: \.offset) { i, p in
                    HStack(spacing: 0) {
                        Text(p.uni ?? "")
                            .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                            .frame(width: TeamSeasonMetric.number, alignment: .leading)
                        Text(p.name).lineLimit(1)
                    }
                    .font(.sans(17))
                    .foregroundStyle(Hue.nameOnDark)
                    .frame(maxWidth: .infinity, minHeight: TeamSeasonMetric.playerRow, alignment: .leading)
                    .overlay(alignment: .top) {
                        if i > 0 { Rectangle().fill(Hue.nameOnDark.opacity(0.07)).frame(height: 1) }
                    }
                    .padding(.leading, SchoolMetric.rowPad)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel([p.name, p.uni.map { "number \($0)" }].compactMap { $0 }.joined(separator: ", "))
                }
            }
        }
        .padding(.horizontal, -SchoolMetric.side)
        .padding(.top, 4)
    }

    /// Three side by side; more swipe sideways, each the width of three.
    @ViewBuilder
    private func tiles(_ leaders: [TeamSeasonWords.Leader]) -> some View {
        if leaders.count > 3 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(leaders.enumerated()), id: \.offset) { _, l in
                        tile(l).frame(width: TeamSeasonMetric.tile)
                    }
                }
                .padding(.horizontal, 1)
            }
            .scrollClipDisabled()
            .padding(.top, 14)
        } else {
            HStack(spacing: 8) {
                ForEach(Array(leaders.enumerated()), id: \.offset) { _, l in tile(l) }
            }
            .padding(.top, 14)
        }
    }

    private func tile(_ l: TeamSeasonWords.Leader) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(l.label).font(.sans(12)).foregroundStyle(Hue.nameOnDark.opacity(0.6)).lineLimit(1)
            Text(l.value).font(.sansBold(24)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(l.name).font(.sans(13)).lineLimit(1).minimumScaleFactor(0.85)
        }
        .foregroundStyle(Hue.nameOnDark)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .schoolCard()
        .accessibilityElement(children: .combine)
    }

    private func table(_ t: TeamSeason.Tab) -> some View {
        let by = sortBy[t.name] ?? t.sort
        let rows = TeamSeasonWords.ranked(season.players, tab: t.name, by: by)
        return Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 0) {
            GridRow {
                Text("Player").gridColumnAlignment(.leading)
                ForEach(t.cols, id: \.self) { col in
                    Button { sortBy[t.name] = col } label: {
                        Text(col).foregroundStyle(Hue.nameOnDark.opacity(col == by ? 1 : 0.55))
                    }
                    .buttonStyle(.press(.dim))
                    .contentShape(Rectangle().inset(by: -14))
                    .accessibilityLabel("Sort by \(col)")
                    .accessibilityAddTraits(col == by ? .isSelected : [])
                }
            }
            .font(.sansSemibold(12))
            .foregroundStyle(Hue.nameOnDark.opacity(0.55))
            .frame(minHeight: 32)
            // By place, not by player: two rows for one player (an older read's) would make SwiftUI draw one twice.
            ForEach(Array(rows.enumerated()), id: \.offset) { _, p in
                Rectangle().fill(Hue.nameOnDark.opacity(0.07)).frame(height: 1)
                    .gridCellColumns(t.cols.count + 1)
                    .padding(.horizontal, -SchoolMetric.rowPad)
                GridRow {
                    HStack(spacing: 0) {
                        Text(p.uni ?? "")
                            .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                            .frame(width: 26, alignment: .leading)
                        Text(p.name).lineLimit(1)
                    }
                    .fixedSize()
                    .gridColumnAlignment(.leading)
                    ForEach(t.cols, id: \.self) { col in
                        Text(TeamSeasonWords.shown(p.stats[t.name]?[col]))
                            .fontWeight(col == by ? .bold : .regular)
                            .fixedSize()
                    }
                }
                .font(.sans(15))
                .monospacedDigit()
                .foregroundStyle(Hue.nameOnDark)
                .frame(minHeight: 40)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(([p.name] + t.cols.map { "\($0) \(TeamSeasonWords.shown(p.stats[t.name]?[$0]))" })
                    .joined(separator: ", "))
            }
        }
        .padding(.horizontal, SchoolMetric.rowPad)
        .padding(.top, 10)
        .frame(minWidth: width, alignment: .leading)
        .animation(.easeInOut(duration: 0.2), value: by)
    }
}
