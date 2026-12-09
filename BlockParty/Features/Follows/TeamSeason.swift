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

    struct Player: Decodable, Hashable {
        let uni: String?
        let name: String
        let pos: String?
        /// Its lines by tab, each column's value as the school writes it ("4972", ".352", "+3").
        let stats: [String: [String: String]]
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

    init(route: TeamSeasonRoute, supabase: Supabase? = nil) {
        self.route = route
        api = CommunityAPI(supabase ?? .app)
    }

    func load() async {
        if let read = try? await api.teamSeason(route.activity.id) {
            season = read.season
            nextCard = read.next
        }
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
    private var title: String { "\(short) \(route.activity.name)".trimmingCharacters(in: .whitespaces) }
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
                        content(season)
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

    private func photos(_ colors: TeamPage.SchoolColors) -> some View {
        let urls = (model.season?.photos ?? []).compactMap { URL(string: $0.url) }.filter { !gone.contains($0) }
        return ZStack(alignment: .bottom) {
            if urls.isEmpty {
                colors.lit
            } else {
                PhotoPager(urls: urls, page: $page, shown: $shown, value: "Photo \((page ?? 0) + 1) of \(urls.count)",
                           onFailure: { gone.insert($0) })
            }
            // Under the clock and the bar's buttons, and into the team's colour at the foot.
            VStack(spacing: 0) {
                LinearGradient(colors: [Hue.nameShadow.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 110)
                Spacer()
                LinearGradient(colors: [.clear, colors.lit], startPoint: .top, endPoint: .bottom)
                    .frame(height: 120)
            }
            .allowsHitTesting(false)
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
            LogoDisc(logo: logo, initial: short.initial, logoSide: TeamSeasonMetric.logo,
                     letter: .sansSemibold(28), fits: true, disc: false)
                .frame(width: TeamSeasonMetric.logo, height: TeamSeasonMetric.logo)
            Text(title)
                .font(.display(24))
                .foregroundStyle(Hue.nameOnDark)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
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
                // Once the season says whose team it is, so a college's Follow never shows a star first.
                if let school = model.season?.team {
                    if Self.colleges.contains(school.slug ?? "") {
                        SchoolFollow(target: FollowTarget(type: .activity, id: route.activity.id), name: title,
                                     tint: colors.glass)
                    } else {
                        TeamStar(target: FollowTarget(type: .activity, id: route.activity.id), name: title, colors: colors)
                    }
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
        if season.season == nil, season.next == nil, season.results.isEmpty, season.players.isEmpty {
            Text("No games yet")
                .font(.sans(15))
                .foregroundStyle(Hue.nameOnDark.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .schoolCard()
                .padding(.top, SchoolMetric.gap)
        }
        if let record = season.season {
            HStack(spacing: 0) {
                ForEach(Array(TeamSeasonWords.blocks(record, games: season.results.count).enumerated()), id: \.offset) { i, block in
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
        if let next = season.next { nextGame(next, season) }
        if !season.results.isEmpty { results(season.results) }
        let leaders = TeamSeasonWords.leaders(season)
        if !leaders.isEmpty { leadersCard(leaders) }
    }

    private func nextGame(_ next: TeamSeason.Next, _ season: TeamSeason) -> some View {
        VStack(spacing: 0) {
            heading("Next game")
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

    private func results(_ all: [TeamSeason.Result]) -> some View {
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
                    LogoDisc(logo: r.logo.flatMap(URL.init(string:)), initial: r.other.initial,
                             logoSide: TeamSeasonMetric.opponent * 0.8, letter: .sansBold(14), fits: true)
                        .frame(width: TeamSeasonMetric.opponent, height: TeamSeasonMetric.opponent)
                    VStack(alignment: .leading, spacing: 0) {
                        Text((r.home == false ? "at " : "") + r.other)
                            .font(.sans(17))
                            .lineLimit(1)
                        Text([TeamPage.day(r.date), r.round].compactMap { $0 }.joined(separator: " · "))
                            .font(.sans(13))
                            .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        Text(r.mark)
                            .foregroundStyle(r.mark == "W" ? Hue.now : Hue.nameOnDark.opacity(0.55))
                        Text("\(r.us)–\(r.them)")
                    }
                    .font(.sansSemibold(17))
                    .monospacedDigit()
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
            ForEach(rows, id: \.name) { p in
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
