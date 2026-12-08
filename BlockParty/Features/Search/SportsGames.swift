//
//  SportsGames.swift
//  Block Party — today's games on Search's Sports page (BP app game-card 45; Jesse, 2026-12-08: "i want the games
//  dropdown in the sports search section", "nfl chip but its automatically open and has colors", "show live games if
//  there are any"). A "Games today" pill under Search's pills, over the sport discs, only on a day with games; under it
//  a sideways row of NFL's score chips, open when Sports opens, folded and opened again by the pill. Each chip is its
//  two teams' colours, their logos at its ends and the start time in the game card's white pill; a game on now says
//  Live behind Apple's red dot, with its score when one is coming. A tap opens the game's Event page.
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
    /// The chips come in one after another, this far apart, up to the sixth.
    static let gameChipStagger = 0.03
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
            if !games.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    pill.padding(.top, SearchMetric.gamesPillTop)
                    // The row folds into the pill and out of it, the discs riding its height, never under it.
                    row(games, at: context.date)
                        .frame(height: open ? SearchMetric.gamesRow : 0, alignment: .top)
                        .clipped()
                        .opacity(open ? 1 : 0)
                        .accessibilityHidden(!open)
                }
                .transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: model.games?.isEmpty ?? true)
        .visitTask { await model.loadGames() }
        // Live scores come in for these while Sports shows them (`LiveGames`), and stop when it goes.
        .onChange(of: model.games ?? [], initial: true) { _, games in live?.hold("sports", games) }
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
                ForEach(Array(games.enumerated()), id: \.element.id) { index, item in
                    if let game = live?.game(item) ?? item.game {
                        NavigationLink(value: item) {
                            GameChip(item: item, game: game, now: now)
                        }
                        .buttonStyle(.press(.squish))
                        .transition(.opacity.animation(
                            reduceMotion ? nil : Motion.smooth.delay(Double(min(index, 5)) * SearchMetric.gameChipStagger)))
                    }
                }
            }
            .padding(.horizontal, SearchMetric.side)
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
        .padding(.top, SearchMetric.gamesRowTop)
    }

    /// The day's games as the read gave them (a followed team's first, then by start), but those on now first and those
    /// whose final is in last.
    static func order(_ games: [FeedCardItem], live: LiveGames?, at now: Date) -> [FeedCardItem] {
        func rank(_ item: FeedCardItem) -> Int {
            let game = live?.game(item) ?? item.game
            if game?.final != nil || item.cancelled { return 2 }
            return GameChip.isOn(item, game: game, at: now) ? 0 : 1
        }
        return games.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}

/// One game: NFL's chip in its two teams' colours (the split Town card's), each logo at its end, the start time,
/// "Live" or the live score, or "Final" in the game card's white pill between them.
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
                if status.live {
                    Circle().fill(Hue.live).frame(width: SearchMetric.gamePillDot, height: SearchMetric.gamePillDot)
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

    /// What the white pill says: "Final", the live score or "Live" behind the red dot, else the start time.
    static func status(_ item: FeedCardItem, game: Game, at now: Date) -> (live: Bool, text: String) {
        if game.final != nil { return (false, "Final") }
        if isOn(item, game: game, at: now) {
            if let live = game.live, live.isLive(at: now), live.score.count == 2 {
                return (true, "\(live.score[0])\u{2013}\(live.score[1])")
            }
            return (true, "Live")
        }
        return (false, item.startTime ?? "Today")
    }

    /// "Sartell vs Tech, Boys Basketball, 7 PM": one label for VoiceOver.
    static func spoken(_ item: FeedCardItem, game: Game, at now: Date) -> String {
        let status = status(item, game: game, at: now)
        let when = status.live && status.text != "Live" ? "Live, \(status.text)" : status.text
        return "\(game.teams[0].short) vs \(game.teams[1].short), \(game.sport), \(when)"
    }
}
