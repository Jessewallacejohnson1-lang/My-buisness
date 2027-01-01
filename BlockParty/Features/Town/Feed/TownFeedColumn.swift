//
//  TownFeedColumn.swift
//  Block Party — the social feed's card column, without a scroll view of its own.
//
//  Split out of `TownFeedScroll` so the feed can live inside the Town tab's existing
//  scroll (under `TownBar`, which owns the only production route into the map)
//  rather than replacing it. `TownFeedScroll` is now just this column in its own scroll,
//  kept for the `-town-feed-preview` flag.
//

import SwiftUI

/// Feed geometry the cards and the column have to agree on.
///
/// `nonisolated` because these are constants, not main-actor state — the module
/// defaults to MainActor isolation and an isolated enum here would trip the
/// zero-warning bar at every call site.
nonisolated enum TownFeedMetric {
    /// The inset for a card's copy and controls — and, on an EVENT, for the picture
    /// too. A posting's photo is the one thing that still runs to both screen edges
    /// (Jesse, 2026-09-20: Instagram's feed, which is what a posting is).
    static let contentInset: CGFloat = 16

    /// In the Town feed itself, a card's sides and the room between two cards: Nextdoor's 8
    /// (Jesse, 2026-12-07, BP app references/card-spacing). The lines between cards keep to the
    /// same edge.
    static let cardInset: CGFloat = 8
    static let cardGap: CGFloat = 8

    /// The corner on a posting's picture. Square on purpose (Jesse, 2026-09-24:
    /// straight-edged cards). Still applied as a clip because the like-burst heart exits
    /// through this edge. An event's picture is inset with `Radius.card` since 2026-10-19.
    static let mediaRadius: CGFloat = 0

}

struct TownFeedColumn: View {
    /// What to show, in the order to show it.
    var items: [TownFeedItem]
    /// The first cards rise in as the column appears. Off when the Town feed comes
    /// back partway down, where they would fade in after the tab had slid in.
    var entrance = true
    /// A card crossed half on screen, with its Event's id: the Town feed counts views
    /// (ticket 20). The system reports crossings only, so scrolling costs nothing.
    var onCardOnScreen: ((String, Bool) -> Void)? = nil
    /// The clock the Event of the day poster reads ("Now"); the Town feed ticks it each minute.
    var now = Date()
    /// The clock the small cards' time lines read: the Town feed's keeps ticking while `now` holds scrolled down
    /// (`TownFeed.cardClock`, BP app break-it 12). Nil reads `now`.
    var cardNow: Date? = nil
    /// One of the last cards came on screen: the Town feed asks for the mix's next round (town-feed 92).
    var onNearEnd: (() -> Void)? = nil
    /// A round on its way: a card's skeleton under the last card.
    var loadingMore = false
    /// What the one-big-in-six rule counts over, when not `items`: the feed's whole read, so a card that leaves,
    /// is hidden or goes up to Going never turns another big or small under a finger (town-feed 87).
    var bigFrom: [TownFeedItem]? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    /// The Town feed, for a hidden card's Undo line (ticket 21); nil elsewhere.
    @Environment(TownFeed.self) private var feed: TownFeed?
    @State private var revealedIDs: Set<String> = []
    /// The column's width, for the size each card below the screen draws its photo at.
    @State private var width: CGFloat = 0

    /// How many cards get the entrance cascade. Past this the delay would outlast
    /// the scroll that reveals them, so the rest simply appear.
    private static let entranceCardCount = 6
    /// How many cards from the end the next round is asked for: 5 small cards are under one screen, and the first
    /// round is two reads, so with fewer the end would show its skeleton each time (town-feed 92).
    private static let nearEnd = 15

    static func big(_ items: [TownFeedItem]) -> Set<String> {
        SmallCards.big(items.compactMap { item in item.eventCard.map { (item.id, $0) } })
    }

    var body: some View {
        // Which Event cards stay big, once for the column (town-feed 87).
        let big = Self.big(bigFrom ?? items)
        LazyVStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
            if items.isEmpty {
                TownFeedEmptyState()
                    .padding(.top, 72)
                    .padding(.horizontal, TownFeedMetric.cardInset)
            } else {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    card(for: item, big: big.contains(item.id))
                        .modifier(TownCardEntrance(
                            index: index,
                            enabled: entrance && index < Self.entranceCardCount && !reduceMotion,
                            revealed: revealedIDs.contains(item.id),
                            onReveal: { revealedIDs.insert(item.id) }
                        ))
                        .onScrollVisibilityChange(threshold: 0.5) { visible in
                            if let id = item.seenID { onCardOnScreen?(id, visible) }
                        }
                        // `nearEnd` from the end, so the next round is in before the last card. The pictures of the
                        // two screens below it are asked for now, so they come on drawn (BP app tab-lag 03).
                        .onAppear {
                            if index >= items.count - Self.nearEnd { onNearEnd?() }
                            FeedReadAhead.read(items, after: index, width: width, scale: displayScale)
                        }
                }
                if loadingMore {
                    // The next card's shape, as the feed's own skeleton draws one (never a spinner).
                    SkeletonBlock(cornerRadius: Radius.card)
                        .aspectRatio(3.0 / 2.0, contentMode: .fit)
                        .padding(.horizontal, TownFeedMetric.cardInset)
                        .accessibilityLabel("Loading more")
                }
            }
        }
        // NO horizontal inset: a neighbour's post runs edge to edge. Each other card
        // insets itself by `TownFeedMetric.cardInset`.
        .padding(.top, 12)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { new in
            // The first cards appear before the column is measured: they ask once it is.
            if width == 0 { FeedReadAhead.read(items, after: -1, width: new, scale: displayScale) }
            width = new
        }
    }

    @ViewBuilder
    private func card(for item: TownFeedItem, big: Bool) -> some View {
        if let feed, let hide = feed.hides.undo, hide.id == item.hideID {
            FeedUndoLine(hide: hide, feed: feed, inset: TownFeedMetric.cardInset)
        } else {
            plainCard(for: item, big: big)
        }
    }

    @ViewBuilder
    private func plainCard(for item: TownFeedItem, big: Bool) -> some View {
        switch item {
        case .posting(let posting):
            PostingCard(
                posting: posting,
                onShare: { Self.share(posting) }
            )
        case .event(let event), .again(let event, _):
            // A regular game is a small row, a Big game keeps its card (game-card 48); one in six Events with its own
            // photo stays big, the rest are small (town-feed 87).
            if let game = event.game, !game.big {
                SmallGameCard(item: event, game: game, onShare: { ShareCenter.shared.present(.event(event)) })
            } else if big || event.game != nil {
                FeedEventCard(
                    item: event,
                    onShare: { ShareCenter.shared.present(.event(event)) },
                    inset: TownFeedMetric.cardInset
                )
            } else {
                SmallEventCard(item: event, now: cardNow ?? now, onShare: { ShareCenter.shared.present(.event(event)) })
            }
        case .going(let events):
            GoingSection(events: events, now: cardNow ?? now)
        case .today(let events):
            TodaySection(events: events, now: now, cardNow: cardNow ?? now, onCardOnScreen: onCardOnScreen)
        case .eventOfTheDay(let event):
            EventOfTheDayPoster(event: event, now: now)
                // Town's first-visit page lights it where it lies (BP app intro-sheets 02).
                .modifier(FirstVisitPoster())
                .padding(.horizontal, TownFeedMetric.cardInset)
        case .news(let news):
            // Nextdoor's local news card: large with its post's own photo, small without (BP app news 02).
            TownNewsCard(news: news, inset: TownFeedMetric.cardInset, nextdoor: true)
        case .ad(let news, _):
            TownNewsCard(news: news, adRow: true)
        case .post(let post):
            FeedPostCard(post: post)
        case .caughtUp:
            CaughtUpLine()
        }
    }

    // MARK: - Share

    static func share(_ posting: PostingItem) {
        ShareCenter.shared.present(
            SharePayload(
                story: ShareStory(title: posting.caption.isEmpty ? posting.authorName : posting.caption,
                                  line: posting.authorName, photo: SharePayload.photo(posting.image),
                                  mark: .of(face: posting.authorAvatar, name: posting.authorName)),
                shareText: posting.caption.isEmpty
                    ? "\(posting.authorName) posted on BlockParty."
                    : "\(posting.authorName): \(posting.caption)"
            )
        )
    }
}

/// Where a card said Not interested to or muted stood (ticket 21): "Hidden", or "Muted" and the
/// host, with Undo, for 5 seconds (until Undo with VoiceOver on); then it folds away too. Undo
/// brings the card back.
struct FeedUndoLine: View {
    let hide: FeedHide
    let feed: TownFeed
    /// Its sides: the Town feed's card edge there, else the copy's.
    var inset: CGFloat = TownFeedMetric.contentInset

    private static let height: CGFloat = 52

    private var said: String { hide.mute ? "Muted \(hide.hostName)" : "Hidden" }

    var body: some View {
        HStack(spacing: 12) {
            Text(said)
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                Haptics.light()
                Task { await feed.hides.undoHide() }
            } label: {
                Text("Undo")
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
        }
        .padding(.horizontal, inset)
        .frame(height: Self.height)
        .transition(.opacity)
        // The feed ends the line after 5 seconds (`TownFeed.hide`), so scrolling it away can't keep it.
        .task(id: hide) { AccessibilityNotification.Announcement("\(said). Undo").post() }
    }
}

/// Not an error — nothing is broken when the block is quiet, there is simply
/// nothing planned in the Town yet. Words from BP app's words page (`town-empty`).
struct TownFeedEmptyState: View {
    var body: some View {
        VStack(spacing: 8) {
            BlockPartyGlyph(side: 40)
            Text("Quiet on the block")
                .font(.display(22))
                .foregroundStyle(Hue.ink)
            Text("When something's planned in town, it shows up here.")
                .font(.sans(14))
                .foregroundStyle(Hue.inkSecondary)
                .multilineTextAlignment(.center)
                // Narrow enough that the line breaks after "town," on every
                // phone, not before "shows" with "it" left hanging.
                .frame(maxWidth: 250)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Two event cards' shapes while the Town's events load: host row, picture and room
/// for the action row, at the card's own sizes, so the cards land where these stood.
/// No going line: a card shows one only once someone is going.
struct TownFeedSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
            ForEach(0..<2, id: \.self) { _ in
                // The card's own spacing (`FeedEventCard.body`): 10 to the picture,
                // 2 to the action row.
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        SkeletonCircle(diameter: 32)
                        SkeletonLine(widthFraction: 0.4)
                    }
                    .padding(.horizontal, TownFeedMetric.cardInset)

                    // Each card takes its photo's shape; 3:2 is the one it has without a size.
                    SkeletonBlock(cornerRadius: Radius.card)
                        .aspectRatio(3.0 / 2.0, contentMode: .fit)
                        .padding(.horizontal, TownFeedMetric.cardInset)
                        .padding(.top, 10)

                    // The heart and share row: no shapes, its height only.
                    Color.clear.frame(height: 44)
                        .padding(.top, 2)
                }
            }
        }
        .padding(.top, 12)
        .shimmering()
        .accessibilityHidden(true)
    }
}

/// The feed's arrival: the first few cards fade up 12pt, one after another.
///
/// Its own modifier rather than `staggeredAppear` because that one caps its delay
/// for a fixed block of rows inside a card; this is a scrolling column where a card
/// must reveal once and then stay revealed as the LazyVStack recycles it.
///
/// Whether a card enters is settled as its row is made, never read again from its place in the list: a card that
/// came up into the first ones when one above it left turned invisible where it stood, its space blank, since
/// nothing appears twice (Jesse, 2026-12-28; `TownFeedGapsTests`).
struct TownCardEntrance: ViewModifier {
    let index: Int
    let onReveal: () -> Void
    @State private var waiting: Bool

    init(index: Int, enabled: Bool, revealed: Bool, onReveal: @escaping () -> Void) {
        self.index = index
        self.onReveal = onReveal
        _waiting = State(initialValue: enabled && !revealed)
    }

    func body(content: Content) -> some View {
        content
            .opacity(waiting ? 0 : 1)
            .offset(y: waiting ? 12 : 0)
            // Under the launch it plays out under the yellow: nothing moves as the yellow fades
            // (Jesse, 2026-12-01, "no animation").
            .onAppear { enter() }
    }

    private func enter() {
        guard waiting else { return }
        withAnimation(
            .spring(response: 0.4, dampingFraction: 0.8)
                .delay(Double(index) * 0.05)
        ) {
            waiting = false
        }
        onReveal()
    }
}
