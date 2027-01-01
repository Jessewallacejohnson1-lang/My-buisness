//
//  SmallGameCard.swift
//  Block Party — a regular game's small card in the Town feed (BP app game-card 48; Jesse, 2026-12-21: "if it's just a
//  regular game and there's nothing special about it, I want it to be a really small card on the town page", then
//  mock B, 15% bigger: `references/game-small/mock.html`). A 56 pt square of the split card's two colours and white
//  line, each logo on its side; "<team> vs <team>" over the sport and when; the score at the right once it's on. A Big
//  game (`Game.big`) keeps the split card.
//
//  It holds still under a finger as every Town card does: a tap opens the Event page and a hold opens Apple's menu
//  (`TownCardHold`), as the small card's do. No heart and no going line; the small card's green Going tag once you go,
//  until its final is in (Jesse, 2026-12-29).
//

import SwiftUI

/// The measures, off the approved mock's B.
enum SmallGameMetric {
    static let picture: CGFloat = 56
    static let corner: CGFloat = 11
    /// The white line between the colours, across, at the split card's lean.
    static let line: CGFloat = 3.5
    /// The longest a logo's longer side gets.
    static let logo: CGFloat = 24
    /// The home logo sits this far above the middle and the away logo this far below, where each side is wide: the
    /// most a logo moves before the Going tag covers its foot.
    static let stagger: CGFloat = 4
    /// Between a logo and the square's outer edge.
    static let logoInset: CGFloat = 3.5
    /// Under the picture and under the words, to the divider.
    static let bottom: CGFloat = 9
    /// The mock's 10 between cards and 9 above the row, less the column's own gap.
    static let top: CGFloat = 19 - TownFeedMetric.cardGap
    /// The title's and the second line's line heights (the small card's 17 on 22 and 15 on 20).
    static let titleLine: CGFloat = 22
    static let statusLine: CGFloat = 20
    /// Between the words and the score.
    static let scoreGap: CGFloat = 10
    static let dot: CGFloat = 7
    static let dotGap: CGFloat = 5

    /// Where a logo of this shape sits on its side of the square (BP app game-card 49; Jesse, 2026-12-30: "They can
    /// touch it, they just can't go past"; `references/small-game-logos/mock.html`, A): the home one raised, as wide as
    /// fits between the outer inset and the white line with its nearest corner on the line's edge, never longer than
    /// `logo`; the away one is the home one turned through the square's centre.
    static func seat(_ shape: CGSize, side: Int) -> CGRect {
        let aspect = shape.width > 0 && shape.height > 0 ? shape.width / shape.height : 1
        let angle = SplitGameCard.Metric.lean.radians
        let lean = tan(angle), gap = line / cos(angle) / 2, half = picture / 2
        var width = (half + lean * stagger - gap - logoInset) / (1 + lean / (2 * aspect))
        width *= min(1, logo / max(width, width / aspect))
        let height = width / aspect
        // The line's edge level with the logo's foot, where its side is narrowest.
        let edge = half + lean * (stagger - height / 2) - gap
        let home = CGRect(x: (logoInset + edge - width) / 2, y: half - stagger - height / 2, width: width, height: height)
        return side == 0 ? home : home.offsetBy(dx: picture - 2 * home.midX, dy: picture - 2 * home.midY)
    }
}

struct SmallGameCard: View {
    let item: FeedCardItem
    let game: Game
    var onShare: (() -> Void)? = nil
    /// Under "Today / Sunday ›" and on the Today page: the when without its day, as the small card's there.
    var timeOnly = false
    /// With `timeOnly`, under any dated day line too (a sport's feed, BP app school-search 15), as `SmallEventCard`'s.
    var anyDay = false
    /// Something of the card's own sits under its words (a varsity game's lower games, `SportLevels`): that keeps the
    /// room and the divider at the foot.
    var carriesMore = false

    @Environment(RealLifeActions.self) private var actions
    /// Opens its Event page on the shell's stack.
    @Environment(Opener.self) private var opener: Opener?
    /// Report from the hold menu: the ••• sheet, opened at its reasons.
    @State private var menuPresented = false
    @State private var zoomKey = UUID()

    var body: some View {
        // On the minute, as the split card's chip turns to Now; each second while the clock runs, never after the final.
        let minute = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now
        TimelineView(.periodic(from: minute, by: game.live == nil || game.final != nil ? 60 : 1)) { context in
            row(at: context.date)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(at: context.date))
        }
        .contentShape(Rectangle())
        // A tap, not a button, as the small card's: a sideways drag across the row never opens it.
        .onTapGesture {
            opener?.markZoom(zoomKey, for: item.id)
            opener?.open(.event(item))
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { opener?.open(.event(item)) }
        .accessibilityIdentifier("small-game-card")
        .modifier(TownCardHold(id: item.id, hostName: item.hostName, why: item.why, share: onShare,
                               story: { SharePayload.event(item).story }, report: item.why == nil ? nil : $menuPresented,
                               event: item))
        .modifier(FeedCardMenuSheet(isPresented: $menuPresented, item: item, report: item.image.report(place: item.whereLine)))
        .onAppear { actions.cardOpened(item.id, group: item.groupID) }
        .onDisappear { actions.cardClosed(item.id, group: item.groupID) }
    }

    /// Wears the Going tag: never once its final is in, as "Going" reads wrong on a game that's over.
    private var going: Bool { game.final == nil && actions.going(item).isGoing }

    private func row(at date: Date) -> some View {
        let score = game.final ?? game.live?.score
        // Room for the hanging tag over the next row, the divider under it too.
        let bottom = carriesMore ? 0 : SmallGameMetric.bottom + (going ? SmallCardMetric.tagDrop : 0)
        return HStack(alignment: .top, spacing: SmallCardMetric.gap) {
            SmallGamePicture(game: game)
                .cardZoomSource(zoomKey, corner: SmallGameMetric.corner)
                // Hung from the picture's foot, after the zoom source's clip, as the small card's.
                .overlay(alignment: .bottom) {
                    if going {
                        SmallCardTag(text: "Going", going: true)
                            // The square stays 56 pt at every text size: past this the tag would run into the words.
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .offset(y: SmallCardMetric.tagDrop)
                    }
                }
                .padding(.bottom, bottom)
            HStack(spacing: SmallGameMetric.scoreGap) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(game.teams[0].short) vs \(game.teams[1].short)")
                        .font(.sansBold(17))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                        .frame(minHeight: SmallGameMetric.titleLine)
                    status(at: date)
                        .frame(minHeight: SmallGameMetric.statusLine)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let score {
                    scoreText(score)
                        .font(.display(23))
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                        .contentTransition(.numericText(countsDown: false))
                }
            }
            .frame(minHeight: SmallGameMetric.picture)
            .padding(.bottom, bottom)
            // The mock's divider stops with the score, 20 pt short of the screen's edge.
            .overlay(alignment: .bottom) {
                if !carriesMore { Rectangle().fill(Hue.hairline).frame(height: SmallCardMetric.divider) }
            }
            .padding(.trailing, SmallCardMetric.side)
        }
        .padding(.top, SmallGameMetric.top)
        .padding(.leading, SmallCardMetric.side)
    }

    /// "38–31", the loser at half once the final is in.
    private func scoreText(_ score: [Int]) -> Text {
        let side = { (i: Int) in
            Text("\(score[i])").foregroundStyle(Hue.ink.opacity(game.winner == 1 - i ? SplitGameCard.Metric.faded : 1))
        }
        return Text("\(side(0))\(Text("–").foregroundStyle(Hue.ink))\(side(1))")
    }

    /// "Girls Basketball · Tomorrow · 7:15 PM"; "● Now · Boys Hockey"; "● Live  Q3 · 4:12"; "Final · Basketball".
    private func status(at date: Date) -> some View {
        let line = Self.line(game, item, at: date, timeOnly: timeOnly, anyDay: anyDay)
        return HStack(spacing: SmallGameMetric.dotGap) {
            if let dot = line.dot {
                Circle().fill(dot).frame(width: SmallGameMetric.dot, height: SmallGameMetric.dot)
            }
            // On a narrow phone the when alone, so the time is never cut off (taste/town.md, 2026-11-06).
            ViewThatFits(in: .horizontal) {
                ForEach([line.text, line.short].compactMap { $0 }, id: \.self) { words in
                    Text(words)
                        .font(.sansSemibold(15))
                        .foregroundStyle(Hue.inkSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
        }
    }

    /// The second line, its dot, and the words to fall back on where it doesn't fit (before the game, the when alone).
    static func line(_ game: Game, _ item: FeedCardItem, at date: Date, timeOnly: Bool = false,
                     anyDay: Bool = false) -> (dot: Color?, text: String, short: String?) {
        // On penalties it says who won, as the split card's chip does, so a level score with one side faded reads right.
        if let shootout = game.shootout { return (nil, "\(shootout.wins) on penalties", nil) }
        if game.final != nil { return (nil, "Final · \(game.sport)", nil) }
        if let live = game.live, live.isLive(at: date) {
            let clock = live.line(at: date)
            return (Hue.live, clock.isEmpty ? "Live" : "Live\u{2002}\(clock)", nil)
        }
        if item.isNow(at: date) { return (Hue.now, "Now · \(game.sport)", nil) }
        let when = item.whenLine(at: date).map { timeOnly ? TodaySection.timeAlone($0, anyDay: anyDay) : $0 }?.text
        return (nil, [game.sport, when].compactMap { $0 }.joined(separator: " · "), when)
    }

    /// The teams and score as the split card says them, then what the row's second line says, then where.
    private func spoken(at date: Date) -> String {
        [game.spoken, Self.line(game, item, at: date, timeOnly: timeOnly, anyDay: anyDay).text, SmallEventCard.place(item).first,
         going ? "Going" : nil].compactMap { $0 }
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// An Event's row in the Going and Today sections and on their pages: a game with both teams' logos and names, never its
/// host's logo (Jesse, 2026-12-29: ROCORI vs St. Croix Prep showed St. John's Prep; BP app watch-every-place 83), any
/// other the small card.
struct SmallRow: View {
    let item: FeedCardItem
    let now: Date
    /// Under Today: the when without its day.
    var timeOnly = false
    /// The game's newest score while the row shows, as its Event page has it: You's Going and the calendar are read once,
    /// so a live score from them would stand still.
    @Environment(LiveGames.self) private var live: LiveGames?
    @State private var holder = "row-" + UUID().uuidString

    var body: some View {
        if let game = newest.game {
            SmallGameCard(item: newest, game: game, onShare: share, timeOnly: timeOnly)
                .onAppear { live?.hold(holder, [item]) }
                .onChange(of: item) { _, item in live?.hold(holder, [item]) }
                .onDisappear { live?.hold(holder, []) }
        } else {
            SmallEventCard(item: item, now: now, onShare: share, timeOnly: timeOnly)
        }
    }

    private var newest: FeedCardItem {
        guard let game = live?.game(item) else { return item }
        var item = item
        item.game = game
        return item
    }

    private func share() { ShareCenter.shared.present(.event(newest)) }
}

/// The 56 pt square: the split card's two colours either side of its white line, each team's logo bare and whole on its
/// own side (`SmallGameMetric.seat`).
struct SmallGamePicture: View {
    let game: Game
    /// Each logo's shape, once its file is here.
    @ObservedObject private var logos = POILogoCache.shared

    var body: some View {
        let colors = GameMatchup.splitColors(game.teams).map { $0.map { Color(hex: $0) } ?? Hue.poster }
        ZStack {
            Color.white
            ForEach(0..<2, id: \.self) { side in
                LinearGradient(colors: [.black.opacity(SplitGameCard.Metric.topShade), .clear], startPoint: .top,
                               endPoint: .bottom)
                    .background(colors[side])
                    .clipShape(SplitSide(side: side, line: SmallGameMetric.line))
                // Until its file is here, and for a letter, a square's seat.
                let seat = SmallGameMetric.seat(game.teams[side].logo.flatMap(logos.image(for:))?.size ?? .zero, side: side)
                let longer = max(seat.width, seat.height)
                LogoDisc(logo: game.teams[side].logo, initial: game.teams[side].initial, logoSide: longer,
                         letter: .display(13), disc: false, lift: .page)
                    .frame(width: longer, height: longer)
                    .position(x: seat.midX, y: seat.midY)
                    // Its white edge and cast stop at the line too.
                    .clipShape(SplitSide(side: side, line: SmallGameMetric.line))
            }
        }
        .frame(width: SmallGameMetric.picture, height: SmallGameMetric.picture)
        .clipShape(RoundedRectangle(cornerRadius: SmallGameMetric.corner, style: .continuous))
        .environment(\.colorScheme, .light)
    }
}
