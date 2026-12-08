//
//  SportsGames.swift
//  Block Party — today's games on Search's Sports page (BP app game-card 45; Jesse, 2026-12-08: "i want the games
//  dropdown in the sports search section", "nfl chip but its automatically open and has colors", "show live games if
//  there are any"). A "Games today" pill under Search's pills, over the sport discs, only on a day with games; under it
//  a sideways row of NFL's score chips, open when Sports opens, folded and opened again by the pill. Each chip is its
//  two teams' colours, their logos at its ends and the start time in the game card's white pill; a game on now says
//  "Now" behind the green dot, or "Live" and its score behind Apple's red one when a score is coming. A tap opens the game's Event page.
//  Mock: `references/games-pill/mock.html` (https://claude.ai/artifact/LorQfaYzittot1gVcZ5V1o).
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
}

/// The pill and its row of games. Nothing while today's games are read, or on a day with none.
struct SportsGames: View {
    @Environment(SearchModel.self) private var model
    @Environment(LiveGames.self) private var live: LiveGames?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Open when Sports opens (Jesse: "automatically open").
    @State private var open = true

    var body: some View {
        TimelineView(.everyMinute) { context in
            let games = Self.order(model.games ?? [], live: live, at: context.date)
            // Shimmering chips at their size while the first read is out, so the discs never jump down under a finger
            // when it lands (search-and-places 2026-11-13); a day with no games folds it all away.
            if model.games == nil || !games.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    pill.padding(.top, SearchMetric.gamesPillTop)
                    // The row folds into the pill and out of it, the discs riding its height, never under it.
                    Group {
                        if model.games == nil { loadingRow } else { row(games, at: context.date) }
                    }
                    .frame(height: open ? SearchMetric.gamesRow : 0, alignment: .top)
                    .clipped()
                    .opacity(open ? 1 : 0)
                    .accessibilityHidden(!open)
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

    private var pill: some View {
        // In one transaction with the page, so the discs below ride the row's height (an `.animation` here moved only
        // the row, and the discs jumped).
        Button { withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.9)) { open.toggle() } } label: {
            HStack(spacing: 6) {
                Text("Games today")
                Image(systemName: "chevron.down")
                    .font(.sansBold(11))
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .font(.sansSemibold(14))
            .foregroundStyle(open ? SearchHead.sports.chipWordsOn : Hue.ink)
            .padding(.horizontal, SearchMetric.chipPad)
            .frame(height: SearchMetric.chipHeight)
            .background {
                if open { Capsule().fill(Hue.ink) } else { Capsule().strokeBorder(Hue.searchChipEdge, lineWidth: 1) }
            }
            .glassEffect(SearchHead.sports.chipGlass, in: Capsule())
            .contentShape(Rectangle().inset(by: (SearchMetric.chipHeight - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
        .sensoryFeedback(.selection, trigger: open)
        .padding(.horizontal, SearchMetric.side)
        .accessibilityValue(open ? "Expanded" : "Collapsed")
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
        .frame(maxWidth: .infinity, alignment: .leading)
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

/// One game: NFL's chip in its two teams' colours (the split Town card's), each logo at its end, the start time,
/// The start time, "Now", "Live" or the live score, or "Final" in the game card's white pill between them.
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
    /// comes in, "Now" behind the green one while on by its hours (a high school game sends none), "Final", else the
    /// start time.
    static func status(_ item: FeedCardItem, game: Game, at now: Date) -> (dot: Color?, text: String) {
        if game.final != nil { return (nil, "Final") }
        if !item.cancelled, let live = game.live, live.isLive(at: now) {
            return (Hue.live, live.score.count == 2 ? "\(live.score[0])\u{2013}\(live.score[1])" : "Live")
        }
        if isOn(item, game: game, at: now) { return (Hue.now, "Now") }
        return (nil, item.startTime ?? "Today")
    }

    /// "Sartell vs Tech, Boys Basketball, 7 PM": one label for VoiceOver.
    static func spoken(_ item: FeedCardItem, game: Game, at now: Date) -> String {
        let status = status(item, game: game, at: now)
        let when = status.dot == Hue.live && status.text != "Live" ? "Live, \(status.text)" : status.text
        return "\(game.teams[0].short) vs \(game.teams[1].short), \(game.sport), \(when)"
    }
}
