//
//  TeamSeason.swift
//  Block Party — one team's own page inside its school's page (BP app docs/plans/team-pages, ticket 01; Jesse,
//  2026-12-07: "make team pages inside schools, like the Johnny's football team... slide through photos of the team and
//  then like a win-loss record and player stats", then "yes buildall" to the mock,
//  https://claude.ai/artifact/VRoUpKTTfC9XH4MtFaAVmm, `references/team-page/`). A sport's row on a school's page opens
//  it: the team's photos to swipe, its name, the season's record, the next game, every result and the stat leaders;
//  All player stats opens the table. What it reads is `team_season` (supabase/migrations/*_team_seasons.sql).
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

    /// A meet sport's result (team-pages 04, mock https://claude.ai/artifact/Rxt7Jb2z5smuHq86GCz69V): a dual, both
    /// scores with gymnastics' decimals, or a meet of many teams, the team's place, of how many and its score. A game
    /// sport's `Result` reads as a dual, so the Results card has one kind of row.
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

        /// "Central Lakes Conference", as the mock wrote it: the league's trailing "Meet" goes, the row is one line.
        var title: String {
            guard let name else { return other ?? "" }
            return name.hasSuffix(" Meet") ? String(name.dropLast(5)) : name
        }
        var mark: String? {
            guard let us, let them else { return nil }
            return us > them ? "W" : us < them ? "L" : "T"
        }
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

    /// The record card: Overall, the conference's, and the average score, as many as there are.
    static func blocks(_ season: TeamSeason.Season, games: Int) -> [(String, String)] {
        var out = [(record(season.wins, season.losses, season.ties), "Overall")]
        if let conf = season.conf, let w = season.confWins, let l = season.confLosses {
            out.append((record(w, l, season.confTies), conf))
        }
        if games > 0, let pf = season.pointsFor, let pa = season.pointsAgainst {
            out.append(("\(Int((Double(pf) / Double(games)).rounded()))–\(Int((Double(pa) / Double(games)).rounded()))",
                        "Avg. score"))
        }
        return out
    }

    // MARK: Meet sports (team-pages 04)

    /// The Results card's rows, newest first: a game sport's results, or a meet sport's duals and the meets with a
    /// place (one with none stays off, Jesse's pick 2).
    static func lines(_ season: TeamSeason) -> [TeamSeason.Meet] {
        let games = season.results.map {
            TeamSeason.Meet(kind: "dual", date: $0.date, other: $0.other, logo: $0.logo, home: $0.home,
                            us: Double($0.us), them: Double($0.them), round: $0.round)
        }
        let meets = (season.meets ?? []).filter { $0.kind == "meet" ? $0.place != nil : $0.mark != nil }
        return (games + meets).enumerated().sorted { a, b in
            a.element.date != b.element.date ? a.element.date > b.element.date : a.offset < b.offset
        }.map(\.element)
    }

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

    /// A meet's score under its place: points for a race or a swim meet ("563 pts"), bare for gymnastics and golf.
    static func points(_ meet: TeamSeason.Meet, scoring: String?) -> String? {
        guard let s = meet.score else { return nil }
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
    static func result(_ meet: TeamSeason.Meet, scoring: String?) -> String {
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
        }
        if !isSport, let team = route.team.id ?? season?.team.id, let feed = try? await api.schoolFeed(team) {
            // Yesterday's finals lead `school_feed`'s coming list; they aren't coming up.
            coming = feed.coming.filter { $0.activity == id && !SchoolEvents.before($0, now: .now) }
        }
        row = await seasonRow
        failed = season == nil
    }
}

extension CommunityAPI {
    /// One team's page (`team_season`), and its next game's Event card, read as `get_event_card` gives one.
    func teamSeason(_ activity: String) async throws -> (season: TeamSeason, next: FeedCardItem?)? {
        let data = try await db.rpc("team_season", ["p_activity": activity], anon: true)
        guard let season = try? Supabase.decode(data, as: TeamSeason.self) else { return nil }
        let card = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
            .flatMap { ($0["next"] as? [String: Any])?["card"] }
            .flatMap { try? JSONSerialization.data(withJSONObject: [["card": $0]]) }
            .flatMap { try? Self.myGoingRows(from: $0).first }
            .map { FeedCardItem($0) }
        return (season, card)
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
    static let number: CGFloat = 36
    static let dot: CGFloat = 6
    static let shownResults = 5
}

struct TeamSeasonPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(RealLifeActions.self) private var actions
    @State private var model: TeamSeasonModel
    @State private var page: Int? = 0
    @State private var shown: Set<URL> = []
    @State private var gone: Set<URL> = []
    @State private var allResults = false
    @State private var stats = false
    @State private var folded = false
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
                        Text(FeedStateCopy.retryMessage)
                            .font(.sans(15))
                            .foregroundStyle(Hue.nameOnDark.opacity(0.6))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                            .schoolCard()
                            .padding(.top, SchoolMetric.gap)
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
        .navigationDestination(isPresented: $stats) {
            if let season = model.season {
                TeamStatsPage(season: season, title: title, colors: colors)
            }
        }
        .task { await model.load() }
        .onAppear { AppearanceStore.shared.releaseClock() }
    }

    // MARK: Top

    /// The photo on show's credit ("Saint John's Athletics"), as the mock drew it.
    private func credit(_ urls: [URL]) -> String? {
        guard urls.indices.contains(page ?? 0) else { return nil }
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
            // Under the clock and the bar's buttons, and into the team's colour at the foot.
            if !noPhoto { VStack(spacing: 0) {
                LinearGradient(colors: [Hue.nameShadow.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 110)
                Spacer()
                LinearGradient(colors: [.clear, colors.lit], startPoint: .top, endPoint: .bottom)
                    .frame(height: 120)
            }
            .allowsHitTesting(false) }
            if urls.count > 1 {
                HStack(spacing: 5) {
                    ForEach(urls.indices, id: \.self) { i in
                        Circle()
                            .fill(Hue.nameOnDark.opacity(i == (page ?? 0) ? 1 : 0.45))
                            .frame(width: TeamSeasonMetric.dot, height: TeamSeasonMetric.dot)
                    }
                }
                .padding(.bottom, 12)
                .animation(.easeOut(duration: 0.2), value: page)
                .accessibilityHidden(true)
            }
            if let credit = credit(urls) {
                Text(credit)
                    .font(.sans(11))
                    .foregroundStyle(Hue.nameOnDark.opacity(0.7))
                    .lineLimit(1)
                    .padding(.trailing, SchoolMetric.side)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .allowsHitTesting(false)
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
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func bar(_ colors: TeamPage.SchoolColors) -> some View {
        ZStack {
            Text(title)
                .font(.displaySemi(17))
                .foregroundStyle(Hue.nameOnDark)
                .lineLimit(1)
                .padding(.horizontal, SchoolMetric.titleInset)
                .opacity(folded ? 1 : 0)
                .accessibilityHidden(true)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.glyph(20, weight: .semibold))
                        .foregroundStyle(Hue.nameOnDark)
                        .frame(width: SchoolMetric.bar, height: SchoolMetric.bar)
                        .glassEffect(.regular.tint(colors.glass).interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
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
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(colors.deep.opacity(0.55))
                .opacity(folded ? 1 : 0)
                .ignoresSafeArea(edges: .top)
        }
    }

    // MARK: Cards

    @ViewBuilder
    private func content(_ season: TeamSeason) -> some View {
        // A team with nothing read yet (most high schools until their morning read): one plain line, not a blank page.
        let lines = TeamSeasonWords.lines(season)
        let meetBlocks = TeamSeasonWords.meetBlocks(season)
        if season.season == nil, season.next == nil, lines.isEmpty, meetBlocks.isEmpty, season.players.isEmpty {
            // Out of its season, when it comes back or starts, in place of "No games yet" (school-feed 03).
            QuietCard(words: TeamSeasonWords.isMeetSport(season) ? "No results yet" : "No games yet",
                      quiet: ActivityQuiet.make(name: route.activity.name, sport: true, row: model.row, now: .now))
        }
        if !meetBlocks.isEmpty {
            recordCard(meetBlocks)
        } else if let record = season.season {
            recordCard(TeamSeasonWords.blocks(record, games: season.results.count))
        }
        if let next = season.next { nextGame(next, season) }
        if !lines.isEmpty { results(lines, scoring: season.scoring) }
        let leaders = TeamSeasonWords.leaders(season)
        if !leaders.isEmpty { leadersCard(leaders) }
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
                ForEach(coming) { card in
                    let item = FeedCardItem(card.event)
                    SmallEventCard(item: item, onShare: { ShareCenter.shared.present(.event(item)) },
                                   school: SmallCardSchool(label: nil, title: SchoolEvents.title(item.title),
                                                           place: SchoolEvents.place(SmallEventCard.place(item),
                                                                                     school: school)))
                }
            }
            .padding(.horizontal, -SchoolMetric.side)
            .padding(.top, 8)
        }
    }

    /// Overall, the conference's and the average score; for a meet sport its duals, furthest finish and best score.
    private func recordCard(_ blocks: [(String, String)]) -> some View {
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
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
    }

    private func nextGame(_ next: TeamSeason.Next, _ season: TeamSeason) -> some View {
        VStack(spacing: 0) {
            heading(TeamSeasonWords.isMeetSport(season) ? "Next meet" : "Next game")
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
            if let card = model.nextCard {
                NextGameButtons(card: card)
                    .padding(.horizontal, SchoolMetric.rowPad)
                    .padding(.bottom, 10)
            }
        }
        .accessibilityElement(children: .contain)
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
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

    private func results(_ all: [TeamSeason.Meet], scoring: String?) -> some View {
        let more = all.count > TeamSeasonMetric.shownResults
        return VStack(spacing: 0) {
            HStack {
                heading("Results")
                if more {
                    Button(allResults ? "Less" : "All \(all.count)") {
                        withAnimation(reduceMotion ? nil : Motion.smooth) { allResults.toggle() }
                    }
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.nameOnDark)
                    .buttonStyle(.press(.dim))
                    .contentShape(Rectangle().inset(by: -13))
                    .padding(.trailing, SchoolMetric.rowPad)
                }
            }
            ForEach(Array((allResults ? all : Array(all.prefix(TeamSeasonMetric.shownResults))).enumerated()),
                    id: \.offset) { i, r in
                HStack(spacing: 12) {
                    if r.kind == "meet" {
                        // A meet of many teams has no one opponent: the sport's symbol in a quiet disc (the mock).
                        Image(systemName: TeamPage.symbol(route.activity))
                            .font(.glyph(15, weight: .semibold))
                            .frame(width: TeamSeasonMetric.opponent, height: TeamSeasonMetric.opponent)
                            .background(Hue.nameOnDark.opacity(0.16), in: Circle())
                            .accessibilityHidden(true)
                    } else {
                        LogoDisc(logo: r.logo.flatMap(URL.init(string:)), initial: r.title.initial,
                                 logoSide: TeamSeasonMetric.opponent * 0.8, letter: .sansBold(14), fits: true)
                            .frame(width: TeamSeasonMetric.opponent, height: TeamSeasonMetric.opponent)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text((r.home == false ? "at " : "") + r.title)
                            .font(.sans(17))
                            .lineLimit(1)
                        Text([TeamPage.day(r.date), r.kind == "meet" ? nil : r.round].compactMap { $0 }
                            .joined(separator: " · "))
                            .font(.sans(13))
                            .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let place = r.place {
                        VStack(alignment: .trailing, spacing: 0) {
                            HStack(spacing: 0) {
                                Text(TeamSeasonWords.ordinal(place))
                                    .foregroundStyle(place == 1 ? Hue.now : Hue.nameOnDark)
                                if let of = r.of {
                                    Text(" of \(of)")
                                        .font(.sans(17))
                                        .foregroundStyle(Hue.nameOnDark.opacity(0.6))
                                }
                            }
                            .font(.sansSemibold(17))
                            if let points = TeamSeasonWords.points(r, scoring: scoring) {
                                Text(points)
                                    .font(.sans(13))
                                    .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                            }
                        }
                        .monospacedDigit()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(TeamSeasonWords.result(r, scoring: scoring))
                    } else if let mark = r.mark, let us = r.us, let them = r.them {
                        HStack(spacing: 6) {
                            Text(mark)
                                .foregroundStyle(mark == "W" ? Hue.now : Hue.nameOnDark.opacity(0.55))
                            Text("\(TeamSeasonWords.score(us))–\(TeamSeasonWords.score(them))")
                        }
                        .font(.sansSemibold(17))
                        .monospacedDigit()
                    }
                }
                .foregroundStyle(Hue.nameOnDark)
                .frame(minHeight: SchoolMetric.rowHeight)
                .padding(.horizontal, SchoolMetric.rowPad)
                .overlay(alignment: .top) { if i > 0 { SchoolRule() } }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, SchoolMetric.cardPad)
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
    }

    private func leadersCard(_ leaders: [TeamSeasonWords.Leader]) -> some View {
        VStack(spacing: 0) {
            heading("Leaders")
            ForEach(Array(leaders.enumerated()), id: \.offset) { i, l in
                Button { stats = true } label: {
                    HStack(spacing: 12) {
                        Text(l.uni ?? "–")
                            .font(.sansSemibold(15))
                            .frame(width: TeamSeasonMetric.number, height: TeamSeasonMetric.number)
                            .background(Circle().fill(Hue.nameOnDark.opacity(0.14)))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(l.label).font(.sans(13)).foregroundStyle(Hue.nameOnDark.opacity(0.6))
                            Text(l.name).font(.sans(17)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(l.value).font(.sansSemibold(17)).monospacedDigit()
                            Text(l.unit).font(.sans(13)).foregroundStyle(Hue.nameOnDark.opacity(0.6))
                        }
                    }
                    .foregroundStyle(Hue.nameOnDark)
                    .frame(minHeight: SchoolMetric.rowHeight)
                    .padding(.horizontal, SchoolMetric.rowPad)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.row))
                .overlay(alignment: .top) { if i > 0 { SchoolRule() } }
                .accessibilityElement(children: .combine)
            }
            Button { stats = true } label: {
                HStack {
                    Text("All player stats").font(.sans(17))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.glyph(15, weight: .semibold))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.35))
                }
                .foregroundStyle(Hue.nameOnDark)
                .frame(minHeight: SchoolMetric.rowHeight)
                .padding(.horizontal, SchoolMetric.rowPad)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.row))
            .overlay(alignment: .top) { SchoolRule() }
        }
        .padding(.vertical, SchoolMetric.cardPad)
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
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

/// The next game's Going, and its Event page: a white pill as the mock drew it, see-through once you're going.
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
            NavigationLink(value: card) {
                Image(systemName: "chevron.right")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.nameOnDark)
                    .frame(width: SchoolMetric.bar, height: SchoolMetric.bar)
                    .background(Circle().fill(Hue.nameOnDark.opacity(0.2)))
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Game page")
        }
        .animation(.easeInOut(duration: RealLifeActions.flip), value: going)
    }
}

/// Every player's season, a tab at a time, sorted by the column tapped (theScore's player stats, the mock's phone 3).
struct TeamStatsPage: View {
    let season: TeamSeason
    let title: String
    let colors: TeamPage.SchoolColors

    @Environment(\.dismiss) private var dismiss
    @State private var tab: String = ""
    @State private var sortBy: [String: String] = [:]

    var body: some View {
        let current = season.tabs.first { $0.name == tab } ?? season.tabs.first
        ScrollView(showsIndicators: false) {
            VStack(spacing: SchoolMetric.gap) {
                if season.tabs.count > 1 {
                    Picker("Stats", selection: $tab) {
                        ForEach(season.tabs, id: \.name) { Text($0.name).tag($0.name) }
                    }
                    .pickerStyle(.segmented)
                }
                if let current { table(current) }
            }
            .padding(.horizontal, SchoolMetric.side)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(LinearGradient(colors: [colors.top, colors.deep], startPoint: .top, endPoint: .center).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .navigationTitle("\(title) stats")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(colors.deep, for: .navigationBar)
        .toolbar(.visible, for: .navigationBar)
        .onAppear { if tab.isEmpty { tab = season.tabs.first?.name ?? "" } }
    }

    private func table(_ t: TeamSeason.Tab) -> some View {
        let by = sortBy[t.name] ?? t.sort
        let rows = TeamSeasonWords.ranked(season.players, tab: t.name, by: by)
        return Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 0) {
            GridRow {
                Text("Player").gridColumnAlignment(.leading)
                ForEach(t.cols, id: \.self) { col in
                    Button { sortBy[t.name] = col } label: {
                        Text(col).foregroundStyle(Hue.nameOnDark.opacity(col == by ? 1 : 0.6))
                    }
                    .buttonStyle(.press(.dim))
                    .contentShape(Rectangle().inset(by: -14))
                    .accessibilityLabel("Sort by \(col)")
                    .accessibilityAddTraits(col == by ? .isSelected : [])
                }
            }
            .font(.sansSemibold(12))
            .foregroundStyle(Hue.nameOnDark.opacity(0.6))
            .frame(minHeight: 32)
            ForEach(rows) { p in
                Divider().overlay(Hue.nameOnDark.opacity(0.12))
                GridRow {
                    HStack(spacing: 6) {
                        Text(p.uni ?? "")
                            .font(.sans(12))
                            .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                            .frame(width: 20, alignment: .leading)
                        Text(p.name).lineLimit(1).minimumScaleFactor(0.85)
                    }
                    .gridColumnAlignment(.leading)
                    ForEach(t.cols, id: \.self) { col in
                        Text(TeamSeasonWords.shown(p.stats[t.name]?[col]))
                            .fontWeight(col == by ? .semibold : .regular)
                    }
                }
                .font(.sans(15))
                .monospacedDigit()
                .foregroundStyle(Hue.nameOnDark)
                .frame(minHeight: 46)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(([p.name] + t.cols.map { "\($0) \(TeamSeasonWords.shown(p.stats[t.name]?[$0]))" })
                    .joined(separator: ", "))
            }
        }
        .padding(.horizontal, SchoolMetric.rowPad)
        .padding(.vertical, SchoolMetric.cardPad)
        .schoolCard()
        .animation(.easeInOut(duration: 0.2), value: by)
    }
}
