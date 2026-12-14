//
//  AgendaGameCard.swift
//  Block Party — a game on You's Agenda (BP app backlog 47; Jesse, 2026-12-12: "C and add scores", "remove circle
//  behind logos", then yes to a thin white outline round the logos and friends' faces in the sport's place). The
//  Agenda card's own 80 pt and corners, filled with the two teams' colours as the split Town card has them; the time
//  (or Now, Live, Final) and the sport on top, then one line per team: its logo bare in the game page's white edge,
//  its name, and its score at the right once one is in; the loser at 55% after the final. The mock:
//  `references/agenda-game-logos/mock.html` in the BP app folder, beside Fixtured's game card on Mobbin.
//

import SwiftUI

struct AgendaGameCard: View {
    let event: DailyEvent
    let game: Game
    let now: Date
    /// The card's time as the Agenda says it ("7 PM", "Sat, Oct 17 · 1 PM", "In 20 min").
    let when: (text: String, spoken: String)
    let friends: [FeedFriend]
    let open: Bool
    var pill: String?
    var tag: String?
    var room: CGFloat = 0
    var until: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// MEASURED in the mock's CSS, at 1 CSS px = 1 pt.
    enum Metric {
        static let top: CGFloat = 10
        static let side: CGFloat = 16
        static let topLine: CGFloat = 16
        /// From the top line to the first team's line.
        static let teamsTop: CGFloat = 3
        static let teamLine: CGFloat = 24
        static let logo: CGFloat = 22
        static let logoGap: CGFloat = 8
        static let dot: CGFloat = 7
        static let dotGap: CGFloat = 5
        static let dotRing: CGFloat = 1.5
        /// "Final" in a light tag: 22% white, 6 pt corners, 6 pt a side.
        static let tag: Double = 0.22
        static let tagCorner: CGFloat = 6
        static let tagSide: CGFloat = 6
        /// The sport's words, and the top line's.
        static let sport: Double = 0.85
        static let words: Double = 0.95
        /// Friends' faces in the sport's place: 18 pt, 5 pt tucked, a 90% white ring.
        static let face: CGFloat = 18
        static let faceTuck: CGFloat = 5
        static let faceRing: Double = 0.9
        /// The two colours across the card: the first to 35% of the way, the second from 65%, along a line 110° from
        /// upward, as the CSS gradient runs (the split card's 20° lean).
        static let blend: Double = 110
        static let first: CGFloat = 0.35
        static let second: CGFloat = 0.65
    }

    /// What the top line says, in the game card's order (`SplitGameCard.status`): Final once it's in, Live while a fresh
    /// score comes in, Now once it has started with none, else its time.
    nonisolated enum Top: Equatable { case time, now, live, final }

    static func top(_ game: Game, on: Bool, at now: Date) -> Top {
        if game.final != nil { return .final }
        if game.live?.isLive(at: now) == true { return .live }
        return on ? .now : .time
    }

    /// The score in `teams` order: the final, else the live one; nil before one is in.
    static func score(_ game: Game) -> [Int]? { game.final ?? game.live?.score }

    /// The side drawn at 55%: the loser once the final is in (the game card's `winner`, so a tie fades neither).
    static func faded(_ game: Game, _ side: Int) -> Bool { game.winner == 1 - side }

    /// The game this card draws: one between two teams. A game with its own photo gets this card too.
    static func game(of event: DailyEvent) -> Game? {
        event.group == nil ? event.item.game.flatMap { $0.teams.count == 2 ? $0 : nil } : nil
    }

    var body: some View {
        let card = RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
        let score = Self.score(game)
        VStack(alignment: .leading, spacing: 0) {
            topLine
                .frame(height: Metric.topLine)
                .padding(.bottom, Metric.teamsTop)
            ForEach(0..<2, id: \.self) { side in
                teamLine(side, score: score)
            }
            if open {
                VStack(alignment: .leading, spacing: 0) {
                    if let until { Text(until) }
                    if let place = event.item.location { Text(place) }
                }
                .font(.sans(13))
                .foregroundStyle(.white.opacity(Metric.sport))
                .padding(.top, Metric.teamsTop)
                .transition(.opacity)
            }
        }
        .padding(.top, Metric.top)
        .padding(.horizontal, Metric.side)
        .padding(.bottom, open ? Metric.top : 0)
        .frame(maxWidth: .infinity, minHeight: AgendaMetric.row, alignment: .topLeading)
        .animation(reduceMotion ? nil : Motion.smooth, value: score)
        .animation(reduceMotion ? nil : Motion.smooth, value: game.final)
        .clipShape(card)
        .background {
            GeometryReader { proxy in
                fill(proxy.size)
            }
            .clipShape(card)
            .modifier(CardShadow())
        }
        .contentShape(card)
        // The team colours are the card's look, in dark mode too.
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    /// The time, or Now, Live and Final; at the right the sport, friends' faces in its place, the next plan's pill, or
    /// the open card's arrow.
    private var topLine: some View {
        HStack(spacing: Metric.dotGap) {
            switch Self.top(game, on: event.isNow(now), at: now) {
            case .time:
                Text(when.text)
                if let tag { tagged(tag) }
            case .now:
                dot
                Text(FeedWhenLine.now.text)
            case .live:
                dot
                Text("Live")
            case .final:
                // A tie won on penalties says who won, so a level score with one side faded never looks like a bug
                // (the split card's words, BP app taste/town.md 2026-11-04).
                tagged(game.shootout.map { "\($0.wins) on penalties" } ?? "Final")
            }
            Spacer(minLength: Metric.logoGap)
            ZStack(alignment: .trailing) {
                if open {
                    Image(systemName: "chevron.right").font(.sansSemibold(13)).transition(.opacity)
                } else if let pill {
                    Text(pill).font(.sansSemibold(12))
                } else if !friends.isEmpty {
                    FriendFaces(friends: friends, ring: .white.opacity(Metric.faceRing), size: Metric.face,
                                tuck: Metric.faceTuck)
                        .id(friends)
                        .transition(.opacity)
                } else {
                    Text(game.sport).font(.sansMedium(12)).opacity(Metric.sport)
                }
            }
            .padding(.trailing, room)
        }
        .font(.sansSemibold(12))
        .foregroundStyle(.white.opacity(Metric.words))
        .lineLimit(1)
        .animation(reduceMotion ? nil : Motion.smooth, value: friends)
    }

    /// Final's light tag, and the suggestion's "Tomorrow".
    private func tagged(_ text: String) -> some View {
        Text(text).padding(.horizontal, Metric.tagSide)
            .background(.white.opacity(Metric.tag), in: RoundedRectangle(cornerRadius: Metric.tagCorner))
    }

    /// Apple's green dot, as the Agenda's Now has it, in a thin white ring so it reads on red.
    private var dot: some View {
        Circle().fill(Hue.now)
            .frame(width: Metric.dot, height: Metric.dot)
            .overlay { Circle().stroke(.white.opacity(Metric.faceRing), lineWidth: Metric.dotRing) }
    }

    /// One team: its logo bare in the game page's thin white edge (its first letter in white with none), its name, and
    /// its score at the right; at 55% once it has lost.
    private func teamLine(_ side: Int, score: [Int]?) -> some View {
        let team = game.teams[side]
        return HStack(spacing: Metric.logoGap) {
            LogoDisc(logo: team.logo, initial: team.initial, logoSide: Metric.logo, letter: .sansBold(15), disc: false,
                     lift: .page)
                .frame(width: Metric.logo, height: Metric.logo)
            Text(team.name)
                .font(.sansBold(15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if let score {
                Text("\(score[side])")
                    .font(.apple(17, weight: .heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: false))
                    .transition(.opacity)
            }
        }
        // The suggestion's Attend sits over the card's right side: nothing of the line goes under it.
        .padding(.trailing, room)
        .foregroundStyle(.white)
        .frame(height: Metric.teamLine)
        .opacity(Self.faded(game, side) ? GameMatchup.Metric.faded : 1)
    }

    /// The two teams' colours as the split Town card has them (none known: the poster's dark), blended across the card
    /// along the mock's 110° line.
    private func fill(_ size: CGSize) -> some View {
        let colors = GameMatchup.splitColors(game.teams).map { $0.map { Color(hex: $0) } ?? Hue.poster }
        let angle = Metric.blend * .pi / 180
        let (dx, dy) = (sin(angle), -cos(angle))
        let w = max(size.width, 1), h = max(size.height, 1)
        let half = (abs(dx) * w + abs(dy) * h) / 2
        let start = UnitPoint(x: 0.5 - dx * half / w, y: 0.5 - dy * half / h)
        let end = UnitPoint(x: 0.5 + dx * half / w, y: 0.5 + dy * half / h)
        return LinearGradient(stops: [.init(color: colors[0], location: Metric.first),
                                      .init(color: colors[1], location: Metric.second)],
                              startPoint: start, endPoint: end)
    }

    /// "Live, Football, Saint John's 21, Gustavus 14, Q3, Sam is going": the game card's words, then who's going and
    /// what an open card adds.
    private var spoken: String {
        let top = Self.top(game, on: event.isNow(now), at: now)
        let when = top == .time ? [self.when.spoken, pill, tag].compactMap { $0 }.joined(separator: ", ")
            : top == .live ? "Live" : top == .now ? self.when.spoken : ""
        let more = [until, event.item.location].compactMap { $0 }.joined(separator: ", ")
        return AgendaCards.spoken(title: game.spoken, when: when, friends: friends.map(\.name), more: more)
    }
}
