//
//  StarredPrograms.swift
//  Block Party — the school programs you starred, on the Friends tab (BP app friends 18; Jesse, 2026-12-15: "add
//  starred programs aswell", "yes i want starred as own tab but if you have less then 4 starred it will just show the
//  name like SJU football", then "instead of doing the versus team ... do that skinny game pill"). One to three get a
//  tab each after Going chats; four or more share one Starred tab. A program's tab is its card as a Groups card, then
//  its games as You's Agenda game card. Mock round 5: `references/groups-tab-search/mock.html`.
//

import SwiftUI

/// One program you starred, as its Team page reads it (`team_season`), and its games (`activity_games`).
struct StarredProgram: Identifiable {
    let id: String
    let season: TeamSeason
    /// `team_activities.kind`: "sport" has games and a Team page; "arts" and "club" open their school's page.
    let kind: String?
    /// Its coming games soonest first, then its last finals; nil until read.
    var games: [DailyEvent]?

    var isSport: Bool { kind == "sport" }
    /// The ticket's "SJU Football": a college by the letters its fans use, a high school by its short name.
    var name: String {
        TeamSeasonWords.title(short: season.team.slug.flatMap { Self.letters[$0] } ?? season.team.short,
                              activity: season.activity.name)
    }
    /// The Town's colleges (`TeamSeasonPage.colleges`) by their letters, `teams.aliases`' own. A new town adds its own.
    static let letters = ["saint-johns": "SJU", "saint-benedict": "CSB"]
    /// The card's label after its star: "Basketball".
    var label: String { TeamSeasonWords.sportName(season.activity.name) }
    var logo: URL? { season.team.logo.flatMap(URL.init(string:)) }
    var initial: String { season.team.short.initial }
    /// Its Team page's first photo, an Action photo when it has one.
    var photo: URL? { season.photos.first.flatMap { URL(string: $0.url) } }
    var team: Game.Team { Game.Team(season: season.team) }

    /// Under its name: "Plays Sat 3 PM" and where; nothing with no game coming (its finals say the season is over).
    func lines(now: Date) -> [String] {
        guard isSport, let games else { return [] }
        if let next = games.first(where: { $0.item.game?.final == nil && $0.ends > now }) {
            let when = EventWhen.short(date: next.item.eventDate, time: next.item.startTime, now: now)
                .map { GroupJoinRow.said("Plays", $0) }
            let place = next.item.location?.trimmingCharacters(in: .whitespaces)
            return [when, place?.isEmpty == false ? place : nil].compactMap { $0 }
        }
        return []
    }

    /// The games its tab shows: coming ones and finals; a past game with no score is neither, so it never reads as
    /// one still to come.
    func shownGames(now: Date) -> [DailyEvent]? {
        games?.filter { $0.item.game?.final != nil || $0.ends > now }
    }

    /// Find Groups! finds it by its name, its school or its sport.
    func matches(_ words: String) -> Bool {
        "\(name) \(season.team.short) \(label)".localizedStandardContains(words)
    }

    /// `activity_games`' order by the real start: coming games soonest first, then finals newest first. Its text
    /// times would put "1 PM" before "11 AM" on a two-game day.
    static func ordered(_ games: [DailyEvent]) -> [DailyEvent] {
        games.filter { $0.item.game?.final == nil }.sorted { $0.starts < $1.starts }
            + games.filter { $0.item.game?.final != nil }.sorted { $0.starts > $1.starts }
    }
}

/// The programs you starred, read on each visit to the Friends tab, in the order you starred them.
@MainActor @Observable
final class StarredPrograms {
    /// Every activity you starred, by id; empty with no account.
    private(set) var ids: [String] = []
    private(set) var programs: [String: StarredProgram] = [:]
    @ObservationIgnored private let api = CommunityAPI(.app)

    /// The ones read, in the order starred.
    var shown: [StarredProgram] { ids.compactMap { programs[$0] } }

    func read(signedIn: Bool) async {
        guard signedIn else {
            ids = []
            return
        }
        // A failed read keeps what was there.
        guard let ids = try? await api.followedActivities() else { return }
        self.ids = ids
        let kinds = (try? await api.activityKinds(ids)) ?? [:]
        await withTaskGroup(of: (String, TeamSeason?, [DailyEvent]?).self) { group in
            for id in ids {
                // On the main actor, as every read here is: each waits on the network, so they still run side by side.
                group.addTask { @MainActor [api] in
                    async let season = try? await api.teamSeason(id)?.season
                    async let games = try? await api.activityGames(id)
                    return (id, await season,
                            await games.map { StarredProgram.ordered($0.compactMap { YouCalendar.event(from: $0) }) })
                }
            }
            // All at once, so the tab row takes its programs' tabs together, not reflowing as each read lands.
            var read = programs
            for await (id, season, games) in group {
                guard let season = season ?? read[id]?.season else { continue }
                read[id] = StarredProgram(id: id, season: season, kind: kinds[id] ?? read[id]?.kind,
                                          games: games ?? read[id]?.games)
            }
            programs = read
        }
    }
}

extension CommunityAPI {
    /// A starred program's coming games, soonest first, then its last finals, five at most, as Event cards
    /// (`activity_games`, friends 18). Read with the public key.
    func activityGames(_ activity: String) async throws -> [UpcomingEvent] {
        let data = try await db.rpc("activity_games", ["p_activity": activity], anon: true)
        return try Supabase.decode(data, as: [UpcomingEvent.Lenient].self).compactMap(\.value)
    }

    /// Each activity's kind ("sport", "arts", "club"), by id.
    func activityKinds(_ ids: [String]) async throws -> [String: String] {
        guard !ids.isEmpty else { return [:] }
        struct Row: Decodable { let id: String; let kind: String }
        let rows: [Row] = try Supabase.decode(await db.rest("team_activities", [
            ("select", "id,kind"), ("id", "in.(\(ids.joined(separator: ",")))")], anon: true))
        return Dictionary(rows.map { ($0.id, $0.kind) }, uniquingKeysWith: { a, _ in a })
    }
}

extension Game.Team {
    /// A school as `team_season` sends it, for its pages.
    init(season school: TeamSeason.School) {
        name = school.name
        short = school.short
        logo = school.logo.flatMap(URL.init(string:))
        rgb = nil
        id = school.id
        local = true
        colors = (school.colors ?? []).compactMap(Self.rgb(hex:))
    }
}

extension TeamSeasonRoute {
    /// A starred program's Team page.
    init(program: StarredProgram) {
        self.init(activity: TeamProfile.Activity(id: program.id, name: program.season.activity.name, note: nil,
                                                 kind: program.kind ?? "sport", following: true, next: nil, meets: nil),
                  team: program.team)
    }
}

// MARK: - Views

/// A program as a Groups card: its Team page's photo with "★ Basketball" and its school's logo bare at the bottom right,
/// else its school's logo on its colour; its name, its next game and where. A tap opens its Team page (a sport's), else
/// its school's page.
struct StarredProgramCard: View {
    let program: StarredProgram
    let now: Date

    var body: some View {
        Group {
            if program.isSport {
                NavigationLink(value: TeamSeasonRoute(program: program)) { card }
            } else {
                NavigationLink(value: program.team) { card }
            }
        }
        // A photo that opens something takes the Picture press (taste.md 2026-12-02).
        .buttonStyle(.press(.picture(corner: 0)))
        .padding(.horizontal, GroupsTabCardMetric.side)
    }

    private var card: some View {
        let m = GroupsTabCardMetric.self
        return MeetupCard(label: program.label, starred: true, name: program.name, lines: program.lines(now: now)) {
            StarredProgramPicture(program: program)
        } corner: {
            if program.photo != nil {
                LogoDisc(logo: program.logo, initial: program.initial, logoSide: m.programLogo, letter: .sansBold(20),
                         disc: false, lift: .page)
                    .frame(width: m.programLogo, height: m.programLogo)
                    .padding(m.labelInset)
            }
        }
    }
}

/// The card's photo, else the school's logo on its colour.
private struct StarredProgramPicture: View {
    let program: StarredProgram
    @State private var failed = false

    var body: some View {
        if let url = program.photo, !failed {
            FeedCardURLPhoto(url: url, onFailure: { failed = true }, loadingFill: Hue.fill)
        } else {
            TeamPage.colors(program.team.colors).top
                .overlay {
                    LogoDisc(logo: program.logo, initial: program.initial, logoSide: GroupsTabCardMetric.photo * 0.5,
                             letter: .display(40), disc: false, lift: .page)
                        .frame(width: GroupsTabCardMetric.photo * 0.5, height: GroupsTabCardMetric.photo * 0.5)
                }
        }
    }
}

/// A program's tab: its card, then its games as You's Agenda game card, coming soonest first, then the last finals; a
/// tap on one opens its Event page. "No games yet" with none.
struct StarredProgramTab: View {
    let program: StarredProgram

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 0) {
                StarredProgramCard(program: program, now: context.date)
                if program.isSport { games(now: context.date) }
            }
            .padding(.top, GroupsTabCardMetric.listTop)
        }
    }

    @ViewBuilder private func games(now: Date) -> some View {
        let m = GroupsTabCardMetric.self
        VStack(spacing: AgendaMetric.rowGap) {
            if let games = program.shownGames(now: now) {
                if games.isEmpty {
                    Text("No games yet")
                        .appleFont(15)
                        .foregroundStyle(Hue.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(games) { event in
                    if let game = AgendaGameCard.game(of: event) {
                        NavigationLink(value: event.item) {
                            AgendaGameCard(event: event, game: game, now: now,
                                           when: AgendaCards.when(event, now: now, withDay: true, pill: nil),
                                           friends: [], open: false)
                        }
                        .buttonStyle(.press(.squish))
                    }
                }
            } else {
                ForEach(0..<2, id: \.self) { _ in
                    SkeletonBlock(cornerRadius: Radius.tile).frame(height: AgendaMetric.row)
                }
                .shimmering()
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, m.side)
        .padding(.top, m.gamesTop)
    }
}

/// Starred, for four or more: each program's card, in the order starred.
struct StarredProgramsList: View {
    let programs: [StarredProgram]

    var body: some View {
        TimelineView(.everyMinute) { context in
            LazyVStack(spacing: GroupsTabCardMetric.gap) {
                ForEach(programs) { StarredProgramCard(program: $0, now: context.date) }
            }
            .padding(.top, GroupsTabCardMetric.listTop)
        }
    }
}
