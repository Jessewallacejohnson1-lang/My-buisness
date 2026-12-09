//
//  DailyRows.swift
//  Block Party — Daily's sideways rows of Town cards: Friends are going and Suggestions
//  ("For you today"), in the Town tab's look, the words over the photo (BP app docs/plans/daily-tab,
//  tickets 20 and 21; Check-in 1 https://claude.ai/artifact/3xQgvR2fLR2bKTp6ErQhwv).
//

import SwiftUI

/// Sizes from the Check-in 1 page Jesse said yes to (BP app `references/daily-rows/mock.html`),
/// drawn after the Daily inspo board's Town cards.
nonisolated enum DailyRowMetric {
    /// Friends are going's cards, and Suggestions' smaller ones.
    static let friendsSize = CGSize(width: 280, height: 300)
    static let suggestionSize = CGSize(width: 200, height: 250)
    static let gap: CGFloat = 12
    /// The page's own margin, so the cards line up with the titles.
    static let side = DailyMetric.side
    /// The Town card's corner and its fade: clear to 45% of the way down, then to black 62%.
    static let radius: CGFloat = 20
    static let shadeFrom: Double = 0.45
    static let shade: Double = 0.62
    /// The words, 14 in from the card's sides and 12 over its bottom.
    static let wordsInset: CGFloat = 14
    static let wordsBottom: CGFloat = 12
    static let wordsGap: CGFloat = 5
    /// A flyer stops this far above the words, room for the shade to come in softly (picked on the eyes sim: at
    /// 6 pt it drew a hard line over the title), and by the words' top it is what today's card gives them there.
    static let flyerGap: CGFloat = 20
    static let flyerShadeAtWords: Double = 0.41
    /// From the friends' faces to their words, as on the Town card.
    static let facesGap: CGFloat = 7
    static let friendsTitle: CGFloat = 21
    static let suggestionTitle: CGFloat = 18
    /// The row's title, Font Dubai, 18 in and 10 over the cards.
    static let titleSize: CGFloat = 24
    static let titleInset = DailyMetric.side
    static let titleToCards: CGFloat = 10
    /// Most cards in a row.
    static let limit = 10
}

extension DailyEvent {
    /// The shown day's events that match your interests, from the Town feed's cards, in the feed
    /// recipe's order (Town feed ticket 14). With no interests (signed out, or none picked), the
    /// day's top. Never what's over or called off, your Event of the day, or what you're Going to or hearted:
    /// `without` and `left` say which.
    static func suggestions(from cards: [FeedCardItem], day: String, interests: [String], now: Date,
                            without shown: [DailyEvent], left: (FeedCardItem) -> Bool) -> [DailyEvent] {
        let shownIDs = Set(shown.map(\.id))
        let mine = cards.filter { card in
            card.eventDate == day && left(card) && !shownIDs.contains(card.id)
                && (interests.isEmpty || interests.contains { DailyTopic.matches(card, $0) })
        }
        return Array(mine.compactMap { YouCalendar.event(from: $0) }.filter { !$0.isOver(now) }
            .prefix(DailyRowMetric.limit))
    }

    /// Events with friends Going on `days` (today: the next seven; a day picked in the week: that
    /// day), most friends first, then soonest (Jesse at daily-tab 21's Check-in 1). Event-centred:
    /// never one friend's list of plans; a friend's "Show my plans to friends" off already keeps
    /// them out of the Town feed's `friends_going`.
    /// `soonestFirst`: by start alone, for the Friends tab's three weeks (five-tabs 02).
    static func friendsGoing(from cards: [FeedCardItem], days: Set<String>, now: Date,
                             without shown: [DailyEvent], soonestFirst: Bool = false) -> [DailyEvent] {
        let shownIDs = Set(shown.map(\.id))
        return Array(cards.filter { card in
            !card.friendsGoing.isEmpty && card.eventDate.map(days.contains) == true
                && !shownIDs.contains(card.id)
        }
        .compactMap { YouCalendar.event(from: $0) }
        .filter { !$0.isOver(now) }
        .sorted { soonestFirst ? $0.starts < $1.starts
                               : ($0.item.friendsGoing.count, $1.starts) > ($1.item.friendsGoing.count, $0.starts) }
        .prefix(DailyRowMetric.limit))
    }

    /// The Event calendar's games a friend is Going to that the Town feed leaves out (BP app game-card 42): since 38 a
    /// game reaches the feed only for its teams' followers or as a Big game, and Friends are going is about friends, not
    /// new things. Never one in `feed`, one that's over, or one `hidden` (Not interested, its host muted).
    static func friendGames(_ calendar: [DailyEvent], feed: [FeedCardItem], now: Date,
                            hidden: (FeedCardItem) -> Bool) -> [FeedCardItem] {
        let inFeed = Set(feed.map(\.id))
        // The friends first: a year of the calendar is read here on each redraw, and few have any.
        return calendar.filter {
            !$0.item.friendsGoing.isEmpty && $0.item.game != nil && !inFeed.contains($0.id) && !$0.isOver(now)
                && !hidden($0.item)
        }.map(\.item)
    }
}

/// A row's title, a header, so Font Dubai (Inter Tight Bold until 2026-12-01, Fraunces until 2026-11-18). Working words.
struct DailyRowTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.display(DailyRowMetric.titleSize))
            .foregroundStyle(Hue.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DailyRowMetric.titleInset)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A titled row of Town cards the finger slides sideways, each stopping at the margin.
struct DailyCardRow: View {
    /// nil on a page that draws its own section titles (the Friends tab's Friends are going).
    let title: String?
    let events: [DailyEvent]
    let size: CGSize
    let titleSize: CGFloat
    let showsFriends: Bool
    let now: Date
    /// The page's side margin, so the first card lines up with its titles.
    var side: CGFloat = DailyRowMetric.side
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: DailyRowMetric.titleToCards) {
            if let title { DailyRowTitle(title: title) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: DailyRowMetric.gap) {
                    ForEach(events) { event in
                        DailyTownCard(event: event, size: size, titleSize: titleSize,
                                      showsFriends: showsFriends, now: now)
                    }
                }
                .scrollTargetLayout()
                // A finished event's card closes up instead of vanishing.
                .animation(reduceMotion ? nil : Motion.smooth, value: events.map(\.id))
            }
            .contentMargins(.horizontal, side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        }
    }
}

/// One Town card, the photo alone with the words over its bottom fade: the time chip at the top
/// left, the title, then the friends going (their faces and Facebook's words) or who hosts it.
/// It opens the Event page, as every Town card does.
struct DailyTownCard: View {
    let event: DailyEvent
    let size: CGSize
    let titleSize: CGFloat
    let showsFriends: Bool
    let now: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The words' height, for where a flyer's room ends.
    @State private var wordsHeight: CGFloat = 0

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: DailyRowMetric.radius, style: .continuous) }

    /// Where a flyer's room ends, from the card's top: above its words (BP app event-photos 16).
    static func wholeFoot(height: CGFloat, words: CGFloat) -> CGFloat {
        height - words - DailyRowMetric.wordsBottom - DailyRowMetric.flyerGap
    }

    /// Clear down to the flyer's foot, today's dark by the words' top, today's 62% at the card's bottom.
    static func wholeShade(foot: CGFloat, height: CGFloat, words: CGFloat) -> [Gradient.Stop] {
        let at = { (points: CGFloat) in min(max(points / max(height, 1), 0), 1) }
        return [.init(color: .black.opacity(0), location: at(foot)),
                .init(color: .black.opacity(DailyRowMetric.flyerShadeAtWords), location: at(height - words - DailyRowMetric.wordsBottom)),
                .init(color: .black.opacity(DailyRowMetric.shade), location: 1)]
    }

    var body: some View {
        let foot = Self.wholeFoot(height: size.height, words: wordsHeight)
        NavigationLink(value: event.item) {
            Hue.ink
                .frame(width: size.width, height: size.height)
                .overlay {
                    if let url = event.photo {
                        FeedCardURLPhoto(url: url, whole: event.item.whole ? max(size.height - foot, 0) : nil)
                    }
                }
                .overlay {
                    LinearGradient(stops: event.item.whole
                                   ? Self.wholeShade(foot: foot, height: size.height, words: wordsHeight)
                                   : [.init(color: .black.opacity(0), location: DailyRowMetric.shadeFrom),
                                      .init(color: .black.opacity(DailyRowMetric.shade), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment: .topLeading) {
                    // On now, the Town card's "HAPPENING NOW" (BP app happening-now 08).
                    ZStack(alignment: .topLeading) {
                        if event.isNow(now) {
                            HappeningNow(game: event.item.game != nil).transition(.opacity)
                        } else {
                            PhotoChip(text: when).transition(.opacity)
                        }
                    }
                    .animation(reduceMotion ? nil : Motion.smooth, value: event.isNow(now))
                    .padding(PhotoChip.inset)
                }
                .overlay(alignment: .bottomLeading) { words }
                .clipShape(shape)
                .modifier(CardShadow())
                .contentShape(shape)
        }
        .buttonStyle(.press(.squish))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([event.item.title, event.dayLine(now: now) ?? event.startSpoken(now: now), line]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
    }

    /// "7 PM", "Now", or on another day "Fri · 7 PM".
    private var when: String { event.dayLine(now: now) ?? event.startTime(now: now) }

    private var friendNames: [String] { event.item.friendsGoing.map(\.name) }

    /// "Kim and 2 friends are going", or who hosts it.
    private var line: String? {
        if showsFriends { return RSVPWords.friendsLine(friendNames, bar: false) }
        let host = event.item.hostName
        return host.isEmpty ? event.item.location : host
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: DailyRowMetric.wordsGap) {
            Text(event.item.title)
                .font(.display(titleSize))
                .lineHeight(Font.cardTitleLine)
                .lineLimit(2)
                .foregroundStyle(.white)
            HStack(spacing: DailyRowMetric.facesGap) {
                if showsFriends { FriendFaces(friends: event.item.friendsGoing, ring: .white) }
                if let line {
                    Text(line)
                        .font(.sans(13))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                }
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .feedCardPhotoTypeShadow()
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
        .padding(.horizontal, DailyRowMetric.wordsInset)
        .padding(.bottom, DailyRowMetric.wordsBottom)
    }
}
