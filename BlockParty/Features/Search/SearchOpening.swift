//
//  SearchOpening.swift
//  Block Party — Search's All page under the Happening map and the tiles (BP app backlog 75): the friends Going, each
//  with their next plan in a Notes bubble (or Suggested for you when no friend is Going), Popular this weekend, and
//  For you's big cards of today's Events that fit you (in that order since backlog 130). Round 3's mock, which
//  Jesse said yes to ("yes agree make sure building it gives it a bp feeling ui", 2026-12-17; BP app
//  `references/search-opening/r3/`), in the app's own pieces: Font Dubai titles, the charcoal Attend pill, the
//  Friends tab's suggestion cards, the Picture press.
//

import SwiftUI

/// Sizes from the round 3 mock (`references/search-opening/r3/mock.src.html`), 1 CSS px = 1 pt.
nonisolated enum OpeningMetric {
    // Friends are going: each friend's next plan in a bubble over their face, as Instagram's Notes.
    static let noteWidth: CGFloat = 82
    static let noteGap: CGFloat = 4
    static let bubbleMin: CGFloat = 60
    static let bubbleCorner: CGFloat = 14
    static let bubblePadV: CGFloat = 6
    static let bubblePadH: CGFloat = 8
    /// The bubble's dot of a tail, 18 in from its left and 5 under its foot.
    static let tail: CGFloat = 9
    static let tailLeft: CGFloat = 18
    static let tailBelow: CGFloat = 5
    static let face: CGFloat = 66
    /// The face tucks this far under the bubble.
    static let faceUnder: CGFloat = 9
    /// The Event's photo on the face's foot: 30 with its white ring, 4 past the face's right and 3 under it.
    static let eventDot: CGFloat = 30
    static let eventRing: CGFloat = 2.5
    static let eventDotOut = CGSize(width: 4, height: 3)
    static let nameTop: CGFloat = 6

    // For you: one big card a screen wide, the next peeking.
    /// The card is the row's width inside its 16 pt margins less this: 354 on a 402 pt phone, 10 of gap and 22 of
    /// the next card showing.
    static let cardInset: CGFloat = 16
    static let cardHeight: CGFloat = 440
    static let cardCorner: CGFloat = 26
    static let cardGap: CGFloat = 10
    /// The card's top is glass as tall as its words (BP app backlog 103, Jesse's mock C): the photo whole from its
    /// foot to the card's, the same photo blurred behind both, tinted darker under the words.
    static let blur: CGFloat = 34
    static let blurOut: CGFloat = 60
    static let glassTint: Double = 0.26
    /// The glass's foot: a hairline, white at 45%.
    static let glassLine: CGFloat = 0.5
    static let glassLineWhite: Double = 0.45
    /// Its top: a lit rim, white at 35%.
    static let glassRim: CGFloat = 1
    static let glassRimWhite: Double = 0.35
    static let wordsTop: CGFloat = 20
    static let wordsSide: CGFloat = 22
    static let wordsFoot: CGFloat = 16
    static let wordsWhite: Double = 0.85
    static let titleTop: CGFloat = 4
    static let placeTop: CGFloat = 5

    // Popular this weekend.
    static let popularWidth: CGFloat = 280
    static let popularPhoto: CGFloat = 168
    static let popularCorner: CGFloat = 16
    static let popularGap: CGFloat = 12
    static let whenTop: CGFloat = 10
    static let socialTop: CGFloat = 10
}

/// Which Events and friends the three rows show: pure, so the tests drive them with fixed dates.
enum SearchOpening {
    /// For you shows at least this many when the day has them: the day's others fill in.
    static let forYouLeast = 3
    /// Most cards on a row (picked: Search's rows held ten).
    static let rowMost = 10

    /// A friend and their next Going.
    struct FriendPlan: Identifiable {
        let friend: FeedFriend
        let event: DailyEvent
        var id: String { "\(friend.name)|\(friend.photo?.absoluteString ?? "")" }
    }

    /// Each friend once, at their soonest Going among `going` (the Friends tab's next three weeks), soonest first.
    static func friends(_ going: [DailyEvent]) -> [FriendPlan] {
        var seen = Set<String>()
        return going.sorted { $0.starts < $1.starts }.flatMap { event in
            event.item.friendsGoing.compactMap { friend in
                let plan = FriendPlan(friend: friend, event: event)
                return seen.insert(plan.id).inserted ? plan : nil
            }
        }
    }

    /// Today's Events that fit you (`CalendarOrder`'s fits, GLOSSARY Fits you), soonest first; once today's last one
    /// has started, tomorrow's. Fewer than three fit: the day's others fill in, in the reader's order. A big card is a
    /// photo, so only Events with one.
    static func forYou(_ cards: [FeedCardItem], order: CalendarOrder?, now: Date) -> [DailyEvent] {
        let events = Self.events(cards, now: now)
        let today = events.filter { Town.day($0.starts) == Town.day(now) }
        let tomorrow = Town.day(Town.gregorian.date(byAdding: .day, value: 1, to: now) ?? now)
        let day = today.contains { $0.starts > now } ? today : events.filter { Town.day($0.starts) == tomorrow }
        let ranked = EventCalendar.forYou(EventCalendar.ordered(day), order: order, now: now)
        let fits = ranked.filter { order?.ranks[$0.id]?.fits == true }
        let fill = ranked.filter { order?.ranks[$0.id]?.fits != true }.prefix(max(0, forYouLeast - fits.count))
        return Array((fits + fill).sorted { $0.starts < $1.starts }.prefix(rowMost))
    }

    /// This weekend, Friday to the end of Sunday: Monday to Thursday, the coming one.
    static func weekend(_ now: Date) -> Range<Date> {
        let cal = Town.gregorian, today = cal.startOfDay(for: now)
        // Days to next Monday: Sunday 1, Monday 7, Saturday 2 (weekday 1 is Sunday).
        let days = (9 - cal.component(.weekday, from: now)) % 7
        let monday = cal.date(byAdding: .day, value: days == 0 ? 7 : days, to: today) ?? now
        let friday = cal.date(byAdding: .day, value: -3, to: monday) ?? now
        return friday ..< monday
    }

    /// The Events that start this weekend and aren't over, most Going first, ties soonest first, none that For you
    /// shows. One that began before it (a winter session, a lights display on for weeks) isn't this weekend's.
    static func popular(_ cards: [FeedCardItem], without shown: Set<String>, now: Date) -> [DailyEvent] {
        let weekend = weekend(now)
        return Array(events(cards, now: now)
            .filter { !shown.contains($0.id) && weekend.contains($0.starts) }
            .sorted { ($0.item.goingCount, $1.starts) > ($1.item.goingCount, $0.starts) }
            .prefix(rowMost))
    }

    /// The Town feed's Events with a photo that aren't over, each once.
    private static func events(_ cards: [FeedCardItem], now: Date) -> [DailyEvent] {
        var seen = Set<String>()
        return cards.filter { $0.image.isPhoto && seen.insert($0.id).inserted }
            .compactMap { YouCalendar.event(from: $0) }
            .filter { !$0.isOver(now) }
    }
}

// MARK: - Friends are going, or Suggested for you

/// Right under the tiles: each friend once with their next Going, as the Friends tab reads it; with no friend Going,
/// the Friends tab's suggestion cards; with neither, nothing, and Popular this weekend moves up.
struct OpeningFriends: View {
    let now: Date
    /// The Town feed is still being read: no row yet, so Suggested for you never shows and then turns into friends.
    let loading: Bool
    @Environment(TownFeed.self) private var townFeed
    @Environment(SearchModel.self) private var model
    @Environment(FriendsBook.self) private var book

    var body: some View {
        let plans = loading ? [] : SearchOpening.friends(going)
        if loading {
            EmptyView()
        } else if !plans.isEmpty {
            ShelfTitle(title: "Friends are going", shelf: nil, chevron: false)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: OpeningMetric.noteGap) {
                    ForEach(plans) { FriendNote(plan: $0, now: now) }
                }
                .scrollTargetLayout()
                .padding(.top, 2)
            }
            .contentMargins(.horizontal, SearchMetric.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            // The bubbles' shadows.
            .scrollClipDisabled()
            .accessibilityIdentifier("search-friends-going")
        } else if !book.suggested.isEmpty {
            ShelfTitle(title: "Suggested for you", shelf: nil, chevron: false)
            PeopleYouMayKnowSection(people: book.suggested, title: nil, side: SearchMetric.side)
                .accessibilityIdentifier("search-suggested")
        }
    }

    /// What the Friends tab's Friends are going reads: the Town feed's cards and the games a friend is Going to.
    /// Under DEBUG `-daily-samples`, its samples; `-search-no-friends-going`, none.
    private var going: [DailyEvent] {
        #if DEBUG
        if LaunchFlags.has(.searchNoFriendsGoing) { return [] }
        #endif
        return DailyEvent.sampleFriendsGoing(now: now) ?? FriendsHomePage.going(
            FriendsHomePage.cards(feed: townFeed.cards, hides: townFeed.hides, calendar: model.calendar, now: now),
            now: now)
    }
}

/// A friend's face under a bubble with their next plan, the Event's photo on the face's foot; a tap opens the Event.
private struct FriendNote: View {
    let plan: SearchOpening.FriendPlan
    let now: Date

    private var when: String { SearchModel.eventLine(now: now, dates: false)(plan.event) }

    var body: some View {
        NavigationLink(value: plan.event.item) {
            VStack(spacing: 0) {
                bubble.zIndex(1)
                Avatar(plan.friend.photo, size: OpeningMetric.face)
                    .overlay(alignment: .bottomTrailing) { eventDot }
                    .padding(.top, -OpeningMetric.faceUnder)
                Text(plan.friend.name)
                    .font(.sans(12))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                    .padding(.top, OpeningMetric.nameTop)
            }
            .frame(width: OpeningMetric.noteWidth)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(plan.friend.name) is going to \(plan.event.item.title), \(when)")
        .accessibilityAddTraits(.isButton)
    }

    private var bubble: some View {
        VStack(spacing: 1) {
            Text(plan.event.item.title)
                .font(.sansSemibold(12))
                .foregroundStyle(Hue.ink)
                .lineLimit(2)
            Text(when)
                .font(.sans(11))
                .foregroundStyle(Hue.inkSecondary)
                .lineLimit(1)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, OpeningMetric.bubblePadV)
        .padding(.horizontal, OpeningMetric.bubblePadH)
        .frame(minWidth: OpeningMetric.bubbleMin, maxWidth: OpeningMetric.noteWidth)
        .background {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: OpeningMetric.bubbleCorner, style: .continuous).fill(Hue.paper)
                Circle().fill(Hue.paper)
                    .frame(width: OpeningMetric.tail, height: OpeningMetric.tail)
                    .offset(x: OpeningMetric.tailLeft, y: OpeningMetric.tailBelow)
            }
            // The mock's two shadows: 1 down with a 3 blur, 4 down with a 12 blur, both black 8%.
            .shadow(color: .black.opacity(0.08), radius: 1.5, y: 1)
            .shadow(color: .black.opacity(0.08), radius: 6, y: 4)
        }
    }

    @ViewBuilder private var eventDot: some View {
        if let url = plan.event.photo {
            FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
                .frame(width: OpeningMetric.eventDot - 2 * OpeningMetric.eventRing,
                       height: OpeningMetric.eventDot - 2 * OpeningMetric.eventRing)
                .clipShape(Circle())
                .padding(OpeningMetric.eventRing)
                .background(Hue.paper, in: Circle())
                .offset(OpeningMetric.eventDotOut)
        }
    }
}

// MARK: - For you

/// Today's Events that fit you, one big card at a time; a tap grows the card into its Event page.
struct ForYouDeck: View {
    let events: [DailyEvent]
    let loading: Bool
    let now: Date

    var body: some View {
        if loading || !events.isEmpty {
            ShelfTitle(title: "For you", shelf: nil, chevron: false)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: OpeningMetric.cardGap) {
                    if loading {
                        SkeletonBlock(cornerRadius: OpeningMetric.cardCorner)
                            .containerRelativeFrame(.horizontal) { width, _ in width - OpeningMetric.cardInset }
                            .frame(height: OpeningMetric.cardHeight)
                            .shimmering()
                            .accessibilityLabel("Loading")
                    } else {
                        ForEach(events) { ForYouCard(event: $0, now: now) }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, SearchMetric.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            // The cards' shadow.
            .scrollClipDisabled()
            .accessibilityIdentifier("search-for-you")
        }
    }
}

/// A big photo card: when, the title in Font Dubai and the place on the glass at its top, the photo under it.
private struct ForYouCard: View {
    let event: DailyEvent
    let now: Date
    @Environment(Opener.self) private var opener
    /// What its page zooms out of (CardZoom).
    @State private var zoomKey = UUID()

    private var item: FeedCardItem { event.item }
    private var when: String { SearchModel.eventLine(now: now)(event) }

    var body: some View {
        NavigationLink(value: item) {
            VStack(spacing: 0) {
                words
                photo
            }
                .containerRelativeFrame(.horizontal) { width, _ in width - OpeningMetric.cardInset }
                .frame(height: OpeningMetric.cardHeight)
                .background { backdrop }
                .overlay(alignment: .bottomLeading) {
                    if let credit = item.image.attribution { PhotoCredit(names: [credit]) }
                }
                .clipShape(RoundedRectangle(cornerRadius: OpeningMetric.cardCorner, style: .continuous))
                // The blurred photo spills far past the card (a clip doesn't stop touches): without this the next
                // card's spill took the tap, and VoiceOver's frame was three cards wide.
                .contentShape([.interaction, .accessibility],
                              RoundedRectangle(cornerRadius: OpeningMetric.cardCorner, style: .continuous))
                .cardZoomSource(zoomKey, corner: OpeningMetric.cardCorner)
        }
        .buttonStyle(.press(.picture(corner: OpeningMetric.cardCorner)))
        // Beside the link's own tap, so its page zooms out of this card.
        .simultaneousGesture(TapGesture().onEnded { opener.markZoom(zoomKey, for: item.id) })
        // The mock's 0 10 30 -12 at 35%: a soft shadow tucked under the card (picked to match), cast by a plain card
        // shape behind it, so the blurred photo isn't drawn a second time for it on every frame of a scroll.
        .background {
            RoundedRectangle(cornerRadius: OpeningMetric.cardCorner, style: .continuous)
                .fill(Hue.poster)
                .shadow(color: .black.opacity(0.3), radius: 10, y: 12)
        }
        .accessibilityLabel([when, item.title, item.whereLine].compactMap { $0 }.joined(separator: ", "))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(when)
                .font(.sansSemibold(15))
                .foregroundStyle(.white.opacity(OpeningMetric.wordsWhite))
            Text(item.title)
                .font(.display(28))
                .lineHeight(Font.cardTitleLine)
                .foregroundStyle(.white)
                .lineLimit(3)
                .padding(.top, OpeningMetric.titleTop)
            if let place = item.whereLine {
                Text(place)
                    .font(.sans(15))
                    .foregroundStyle(.white.opacity(OpeningMetric.wordsWhite))
                    .lineLimit(1)
                    .padding(.top, OpeningMetric.placeTop)
            }
        }
        .padding(.top, OpeningMetric.wordsTop)
        .padding(.horizontal, OpeningMetric.wordsSide)
        .padding(.bottom, OpeningMetric.wordsFoot)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Edge to edge under the card's own top corners (its clip): a tint over the card's own blurred photo, which keeps
        // the photo's colour (Jesse's pick, 2026-12-22). Not `.glassEffect`: Apple's glass drew past the card's clip and
        // over Search's top bar while the card scrolled under it (iOS 26.5). Not a material: it greyed the photo.
        .background { Color.black.opacity(OpeningMetric.glassTint) }
        // The mock's lit rim along the glass's top.
        .overlay(alignment: .top) {
            Rectangle()
                .fill(.white.opacity(OpeningMetric.glassRimWhite))
                .frame(height: OpeningMetric.glassRim)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.white.opacity(OpeningMetric.glassLineWhite))
                .frame(height: OpeningMetric.glassLine)
        }
    }

    /// The photo from the glass's foot to the card's, filled, or whole when it's a flyer.
    private var photo: some View {
        ZStack {
            if let url = item.image.url {
                FeedCardURLPhoto(url: url, loadingFill: .clear, whole: item.whole ? 0 : nil)
                    .pictureGrows()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    /// The photo blurred behind the glass and the photo, past the card's edges so the blur's rim never shows, a
    /// little darker; no photo, the poster colour.
    private var backdrop: some View {
        ZStack {
            Hue.poster
            if let url = item.image.url {
                FeedCardURLPhoto(url: url, loadingFill: .clear)
                    .blur(radius: OpeningMetric.blur)
                    .saturation(1.5)
                    .overlay(Color.black.opacity(0.22))
                    .padding(-OpeningMetric.blurOut)
            }
        }
    }
}

// MARK: - Popular this weekend

/// This weekend's Events, most Going first: photo, when, title, place, the friends going and the count, and Attend.
struct PopularRow: View {
    let events: [DailyEvent]
    let loading: Bool
    let now: Date

    var body: some View {
        if loading || !events.isEmpty {
            ShelfTitle(title: "Popular this weekend", shelf: nil, chevron: false)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: OpeningMetric.popularGap) {
                    if loading {
                        ForEach(0..<2, id: \.self) { _ in
                            VStack(alignment: .leading, spacing: OpeningMetric.whenTop) {
                                SkeletonBlock(cornerRadius: OpeningMetric.popularCorner)
                                    .frame(width: OpeningMetric.popularWidth, height: OpeningMetric.popularPhoto)
                                SkeletonLine(widthFraction: 0.7)
                                    .frame(width: OpeningMetric.popularWidth)
                            }
                        }
                        .shimmering()
                        .accessibilityLabel("Loading")
                    } else {
                        ForEach(events) { PopularCard(event: $0, now: now) }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, SearchMetric.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            // Attend's shadows.
            .scrollClipDisabled()
            .accessibilityIdentifier("search-popular")
        }
    }
}

private struct PopularCard: View {
    let event: DailyEvent
    let now: Date
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var item: FeedCardItem { event.item }
    private var when: String { SearchModel.eventLine(now: now)(event) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: item) {
                VStack(alignment: .leading, spacing: 0) {
                    photo
                    Text(when)
                        .font(.sansSemibold(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .padding(.top, OpeningMetric.whenTop)
                    Text(item.title)
                        .font(.display(16.5))
                        .lineHeight(Font.cardTitleLine)
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                        .padding(.top, 2)
                    if let place = item.whereLine {
                        Text(place)
                            .font(.sans(14))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                            .padding(.top, 1)
                    }
                }
                .frame(width: OpeningMetric.popularWidth, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.picture(corner: OpeningMetric.popularCorner)))
            .accessibilityLabel([when, item.title, item.whereLine]
                .compactMap { $0 }.joined(separator: ", "))
            // Nothing to show (signed out, or no friends, count or Attend): no empty row holding Browse by category
            // down (backlog 76).
            if hasSocial {
                social
                    .padding(.top, OpeningMetric.socialTop)
            }
        }
        .frame(width: OpeningMetric.popularWidth)
    }

    private var photo: some View {
        Rectangle().fill(Hue.fill)
            .overlay {
                if let url = item.image.url {
                    FeedCardURLPhoto(url: url, loadingFill: .clear, whole: item.whole ? 0 : nil)
                }
            }
            .pictureGrows()
            .frame(width: OpeningMetric.popularWidth, height: OpeningMetric.popularPhoto)
            .clipShape(RoundedRectangle(cornerRadius: OpeningMetric.popularCorner, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                if let credit = item.image.attribution { PhotoCredit(names: [credit]) }
            }
    }

    /// Whether the line under the card has anything: friends going, a count, or Attend.
    private var hasSocial: Bool {
        let words = actions.rsvp(item, town: true)
        return !item.friendsGoing.isEmpty || words?.pill != nil || words?.top != nil || actions.going(item).count > 0
    }

    /// The friends going (only friends are named or shown, Who's going), the count, and the charcoal Attend that
    /// turns into the grey round X once you're going, as on the Event of the day poster, without its yellow share.
    private var social: some View {
        let going = actions.going(item)
        let words = actions.rsvp(item, town: true)
        return HStack(spacing: 6) {
            if !item.friendsGoing.isEmpty { FriendFaces(friends: item.friendsGoing) }
            if let top = words?.top ?? (going.count > 0 ? GoingMetric.count(going.count) : nil) {
                Text(top)
                    .font(.displaySemi(13))
                    .foregroundStyle(Hue.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .id(words?.goingLine ?? false)
            }
            Spacer(minLength: 8)
            if let words, words.pill != nil {
                AttendPill(item: item, words: words, onInvite: nil)
            }
        }
        .frame(height: RSVPArea.Size.card.pillHeight)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: going.isGoing)
    }
}
