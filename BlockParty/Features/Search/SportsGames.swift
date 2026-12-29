//
//  SportsGames.swift
//  Block Party — today's games on Search's Sports page (BP app game-card 45; Jesse, 2026-12-08: "i want the games
//  dropdown in the sports search section", "nfl chip but its automatically open and has colors", "show live games if
//  there are any", then "the games today doesn't have an arrow on it, but if you do click it, it opens up into like a
//  list of all the games today", "a dark glass look, just same as the search"). A "Games today" pill under Search's
//  pills, in the search field's glass, over a sideways carousel of NFL's score chips; a tap on a chip opens the game, on
//  the pill the list of every game today. Each chip is its two teams' colours, their logos at its ends and the start
//  time in the game card's white pill; a game on now says "Live" behind the green dot (Jesse, 2026-12-09), or "Live" and its score behind
//  Apple's red one when a score is coming. On now first, then by level (college, high school, middle school), as the
//  read gives them; over last.
//  Mock: `references/games-pill/mock3.html` (https://claude.ai/artifact/LorQfaYzittot1gVcZ5V1o).
//

import SwiftUI

nonisolated extension SearchMetric {
    /// NFL's score chip (`references/games-pill/refs/nfl-strip.jpg`, 3x): 128 x 40 pt, 10 pt corners, the logos 24 pt
    /// in from 8 pt, the chips 8 pt apart. The row sits 10 pt under the pill.
    static let gameChip = CGSize(width: 128, height: 40)
    static let gameChipCorner: CGFloat = 10
    static let gameChipLogo: CGFloat = 24
    static let gameChipPad: CGFloat = 8
    static let gameChipGap: CGFloat = 8
    static let gamesRowTop: CGFloat = 10
    /// The open row's height: its gap, a chip and its 2 pt for the squish, and what keeps the discs 24 pt under it, as
    /// under the pills.
    static let gamesRow: CGFloat = gamesRowTop + gameChip.height + 4 + (chipsHeight - chipHeight) / 2 + headBottom
    /// The pill under Search's pills (picked: the mock's gap).
    static let gamesPillTop: CGFloat = 8
    /// The white pill in the chip's middle: the game card's, at the chip's size.
    static let gamePillPad = CGSize(width: 7, height: 4)
    static let gamePillDot: CGFloat = 6
    /// The list behind the pill (the mock's, Apple News' rows): logos 22 pt, 10 pt to the name, the two names 4 pt
    /// apart, the row 10 pt top and bottom, a heading 20 pt over its rows and 6 pt above them.
    static let gamesListLogo: CGFloat = 22
    static let gamesListLogoGap: CGFloat = 10
    static let gamesListLineGap: CGFloat = 4
    static let gamesListGap: CGFloat = 12
    static let gamesListRowPad: CGFloat = 10
    static let gamesListHeadTop: CGFloat = 20
    static let gamesListHeadBottom: CGFloat = 6
}

/// The pill and its carousel of games. Nothing on a day with none.
struct SportsGames: View {
    @Environment(SearchModel.self) private var model
    @Environment(LiveGames.self) private var live: LiveGames?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let games = Self.order(model.games ?? [], live: live, at: context.date)
            // Shimmering chips at their size while the first read is out, so the discs never jump down under a finger
            // when it lands (search-and-places 2026-11-13); a day with no games takes it all away.
            if model.games == nil || !games.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    pill.padding(.top, SearchMetric.gamesPillTop)
                    Group {
                        if model.games == nil { loadingRow } else { row(games, at: context.date) }
                    }
                    .frame(height: SearchMetric.gamesRow, alignment: .top)
                }
                .transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: model.games?.isEmpty)
        .visitTask { await model.loadGames() }
        // Live scores come in for these while Sports shows them (`LiveGames`), and stop when it goes; back from a
        // game's page, they start again.
        .onAppear { live?.hold("sports", model.games ?? []) }
        .onChange(of: model.games ?? []) { _, games in live?.hold("sports", games) }
        .onDisappear { live?.hold("sports", []) }
    }

    /// The search field's glass, ink at 7%, with no edge or arrow (Jesse: "a dark glass look, just same as the search").
    private var pill: some View {
        NavigationLink(value: GamesToday()) {
            Text("Games today")
                .font(.sansSemibold(14))
                .foregroundStyle(Hue.ink)
                .padding(.horizontal, SearchMetric.chipPad)
                .frame(height: SearchMetric.chipHeight)
                .glassEffect(.regular.tint(Hue.ink.opacity(SearchMetric.sportsFieldGlass)), in: Capsule())
                .contentShape(Rectangle().inset(by: (SearchMetric.chipHeight - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
        // Nothing to list until the read lands.
        .disabled(model.games == nil)
        .padding(.horizontal, SearchMetric.side)
        .accessibilityHint("Shows every game today")
    }

    private func row(_ games: [FeedCardItem], at now: Date) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: SearchMetric.gameChipGap) {
                ForEach(games, id: \.id) { item in
                    if let game = live?.game(item) ?? item.game {
                        NavigationLink(value: item) {
                            GameChip(item: item, game: game, now: now)
                        }
                        .buttonStyle(.press(.squish))
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 2)
        }
        // A swipe stops with a chip's edge at the page's margin, as the mock's row does.
        .contentMargins(.horizontal, SearchMetric.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, SearchMetric.gamesRowTop)
    }

    private var loadingRow: some View {
        HStack(spacing: SearchMetric.gameChipGap) {
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: SearchMetric.gameChipCorner, style: .continuous)
                    .fill(Hue.fill)
                    .frame(width: SearchMetric.gameChip.width, height: SearchMetric.gameChip.height)
            }
        }
        .padding(.horizontal, SearchMetric.side)
        .padding(.vertical, 2)
        // Cut to the page's width: with no `minWidth` the four chips made the whole page 568 pt wide until the read landed.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
        .shimmering()
        .padding(.top, SearchMetric.gamesRowTop)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }

    /// The day's games as the read gave them (a followed team's first, then by start), but those on now first and those
    /// over last: a final in, or past their end (a high school game sends no final).
    static func order(_ games: [FeedCardItem], live: LiveGames?, at now: Date) -> [FeedCardItem] {
        func rank(_ item: FeedCardItem) -> Int {
            let game = live?.game(item) ?? item.game
            if game?.final != nil || item.isOver(at: now) { return 2 }
            return GameChip.isOn(item, game: game, at: now) ? 0 : 1
        }
        return games.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}

/// What the "Games today" pill opens.
struct GamesToday: Hashable {}

/// Every game today, under small headings: those on now, then each level that has games (Jesse's pick, 2026-12-08),
/// those over at the foot of their level. A row opens the game, as a chip does.
struct GamesTodayPage: View {
    @Environment(SearchModel.self) private var model
    @Environment(LiveGames.self) private var live: LiveGames?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                TimelineView(.everyMinute) { context in
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Self.sections(model.games ?? [], levels: model.gameLevels, live: live, at: context.date),
                                id: \.title) { section in
                            Text(section.title)
                                .font(.sansSemibold(13))
                                .foregroundStyle(Hue.inkSecondary)
                                .padding(.horizontal, SearchMetric.side)
                                .padding(.top, SearchMetric.gamesListHeadTop)
                                .padding(.bottom, SearchMetric.gamesListHeadBottom)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(section.items, id: \.id) { item in
                                if let game = live?.game(item) ?? item.game {
                                    NavigationLink(value: item) { GameListRow(item: item, game: game, now: context.date) }
                                        .buttonStyle(.press(.row))
                                }
                            }
                        }
                    }
                }
                .padding(.top, PageMetric.bar)
                .padding(.bottom, SearchMetric.tabBarClearance)
            }
            PageBar(title: "Games today") { dismiss() }
        }
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { live?.hold("games-today", model.games ?? []) }
        .onDisappear { live?.hold("games-today", []) }
    }

    static let levelNames = [0: "Pro", 1: "College", 2: "High school", 3: "Middle school"]

    /// "Live" first, then a heading for each level, in the read's order inside each, those over last in theirs.
    static func sections(_ games: [FeedCardItem], levels: [String: Int], live: LiveGames?, at now: Date)
        -> [(title: String, items: [FeedCardItem])] {
        let ordered = SportsGames.order(games, live: live, at: now)
        let on = ordered.filter { GameChip.isOn($0, game: live?.game($0) ?? $0.game, at: now) }
        let rest = ordered.filter { item in !on.contains { $0.id == item.id } }
        // `order` already put those over after the rest, so a stable sort by level keeps them at the foot of theirs.
        let byLevel = rest.enumerated().sorted { (levels[$0.element.id] ?? 1, $0.offset) < (levels[$1.element.id] ?? 1, $1.offset) }
            .map(\.element)
        var sections: [(title: String, items: [FeedCardItem])] = on.isEmpty ? [] : [("Live", on)]
        for item in byLevel {
            let title = levelNames[levels[item.id] ?? 1] ?? "College"
            if sections.last?.title == title { sections[sections.count - 1].items.append(item) } else { sections.append((title, [item])) }
        }
        return sections
    }
}

/// One game in the list: its two teams one over the other, each logo by its name, and on the right what the chip's
/// pill says, the sport under it.
struct GameListRow: View {
    let item: FeedCardItem
    let game: Game
    let now: Date

    var body: some View {
        let status = GameChip.status(item, game: game, at: now)
        HStack(spacing: SearchMetric.gamesListGap) {
            VStack(alignment: .leading, spacing: SearchMetric.gamesListLineGap) {
                team(0)
                team(1)
            }
            Spacer(minLength: SearchMetric.gamesListGap)
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 5) {
                    if let dot = status.dot {
                        Circle().fill(dot).frame(width: SearchMetric.gamePillDot, height: SearchMetric.gamePillDot)
                    }
                    Text(status.text).monospacedDigit()
                }
                .font(.sansSemibold(15))
                .foregroundStyle(Hue.ink)
                Text(game.sport)
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
            }
            .lineLimit(1)
        }
        .padding(.horizontal, SearchMetric.side)
        .padding(.vertical, SearchMetric.gamesListRowPad)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Hue.hairline).frame(height: 0.5).padding(.leading, SearchMetric.side)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(GameChip.spoken(item, game: game, at: now))
    }

    private func team(_ side: Int) -> some View {
        let team = game.teams[side]
        return HStack(spacing: SearchMetric.gamesListLogoGap) {
            LogoDisc(logo: team.logo, initial: String(team.short.prefix(1)), logoSide: SearchMetric.gamesListLogo,
                     letter: .sansSemibold(12), disc: false, lift: .page)
                .frame(width: SearchMetric.gamesListLogo, height: SearchMetric.gamesListLogo)
            Text(team.short)
                .font(.sansSemibold(16))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
        }
    }
}

/// One game: NFL's chip in its two teams' colours (the split Town card's), each logo at its end, the start time,
/// The start time, "Live" or the live score, or "Final" in the game card's white pill between them.
struct GameChip: View {
    let item: FeedCardItem
    let game: Game
    let now: Date

    var body: some View {
        let colors = GameMatchup.splitColors(game.teams)
        let status = Self.status(item, game: game, at: now)
        HStack(spacing: 0) {
            logo(0)
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                if let dot = status.dot {
                    Circle().fill(dot).frame(width: SearchMetric.gamePillDot, height: SearchMetric.gamePillDot)
                }
                Text(status.text).monospacedDigit().lineLimit(1)
            }
            .font(.sansSemibold(12))
            .foregroundStyle(Hue.ink)
            .padding(.horizontal, SearchMetric.gamePillPad.width)
            .padding(.vertical, SearchMetric.gamePillPad.height)
            .background(Hue.surface, in: Capsule())
            // The game card's white pill, whatever the page's scheme.
            .environment(\.colorScheme, .light)
            Spacer(minLength: 4)
            logo(1)
        }
        .padding(.horizontal, SearchMetric.gameChipPad)
        .frame(minWidth: SearchMetric.gameChip.width, minHeight: SearchMetric.gameChip.height)
        .background {
            // None known is the poster's dark, as on the game card.
            HStack(spacing: 0) {
                colors.first.flatMap { $0 }.map { Color(hex: $0) } ?? Hue.poster
                colors.last.flatMap { $0 }.map { Color(hex: $0) } ?? Hue.poster
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: SearchMetric.gameChipCorner, style: .continuous))
        // 44 pt to the touch, the 40 pt chip in the middle.
        .contentShape(Rectangle().inset(by: (SearchMetric.gameChip.height - PageMetric.tapMin) / 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(item, game: game, at: now))
    }

    private func logo(_ side: Int) -> some View {
        let team = game.teams[side]
        return LogoDisc(logo: team.logo, initial: String(team.short.prefix(1)), logoSide: SearchMetric.gameChipLogo,
                        letter: .sansSemibold(13), disc: false, lift: .page)
            .frame(width: SearchMetric.gameChipLogo, height: SearchMetric.gameChipLogo)
    }

    /// Being played now: a live score still coming, else on by its hours (a high school game sends none).
    static func isOn(_ item: FeedCardItem, game: Game?, at now: Date) -> Bool {
        guard !item.cancelled, game?.final == nil else { return false }
        if let live = game?.live, live.isLive(at: now) { return true }
        return item.when?.isOn(now) ?? false
    }

    /// What the white pill says, as the split game card does: the live score (or "Live") behind Apple's red dot while one
    /// comes in, "Live" behind the green one while on by its hours (a high school game sends none), "Final", else the
    /// start time.
    static func status(_ item: FeedCardItem, game: Game, at now: Date) -> (dot: Color?, text: String) {
        if game.final != nil { return (nil, "Final") }
        if !item.cancelled, let live = game.live, live.isLive(at: now) {
            return (Hue.live, live.score.count == 2 ? "\(live.score[0])\u{2013}\(live.score[1])" : "Live")
        }
        if isOn(item, game: game, at: now) { return (Hue.now, "Live") }
        return (nil, item.startTime ?? "Today")
    }

    /// "Sartell vs Tech, Boys Basketball, 7 PM": one label for VoiceOver.
    static func spoken(_ item: FeedCardItem, game: Game, at now: Date) -> String {
        let status = status(item, game: game, at: now)
        let when = status.dot == Hue.live && status.text != "Live" ? "Live, \(status.text)" : status.text
        return "\(game.teams[0].short) vs \(game.teams[1].short), \(game.sport), \(when)"
    }
}
