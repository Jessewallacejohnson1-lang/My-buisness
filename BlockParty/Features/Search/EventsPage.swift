//
//  EventsPage.swift
//  Block Party — the Events tile's page under Search's field (BP app backlog 168): the category bars (`BrowseRows`),
//  then every Event of the Event calendar by day, scrolling down (backlog 170). The Events the Town feed ranks best get
//  a big card, the others the Place page's small row (`PlaceEventList`), with its place. A category changes the list in
//  place: the old cards fade, the new ones pop up.
//
//  Reference: the approved mock, look B (Jesse, 2026-12-31: "mix the big cards with the small ones depending on like how
//  they're ranked", "all different cards pop up"; https://claude.ai/artifact/5a2tKNqTT8ENFxTZ6sULGu, BP app
//  `references/events-page-scroll/`).
//

import SwiftUI

/// The page's rules, pure so the tests drive them with fixed dates.
enum EventsPage {
    /// One Event in this many is big, of those the Town feed ranks.
    static let oneIn = 3.0
    /// Big cards a day, at most.
    static let bigADay = 3

    /// The Events the page lists: the Event calendar's, those that fit a category with its bar on, else every one (Jesse,
    /// 2026-12-31, backlog 170). The Town feed's while the calendar can't be read.
    static func events(_ pick: InterestPick?, calendar: [DailyEvent]?, feed: @autoclosure () -> [DailyEvent]) -> [DailyEvent] {
        (calendar ?? feed()).filter { EventCalendar.fits($0, pick) }
    }

    /// The page's rows, soonest first, one host's repeat once (`PlaceEvents.rows`): only those with a photo (Jesse, 2026-12-27:
    /// "I need a photo there or that not shown"). Its place's cover is none (Jesse, 2027-01-01, town-feed 111).
    static func rows(_ events: [DailyEvent], now: Date) -> [PlaceEventRow] {
        PlaceEvents.rows(events.filter { $0.squarePhoto != nil }
                            .sorted { ($0.starts, $0.item.title) < ($1.starts, $1.item.title) }, now: now, byHost: true)
    }

    /// The rows with a big card, by row id: the best third in the Town feed's order (`rank`), one at least and three a
    /// day at most. Never a game, or an Event the feed doesn't rank.
    static func big(_ rows: [PlaceEventRow], rank: [String: Int], now: Date) -> Set<String> {
        let ranked = rows.compactMap { row in rank[row.event.id].map { (row: row, at: $0) } }
        let best = ranked.filter { $0.row.event.item.game == nil }.sorted { $0.at < $1.at }
        var big = Set<String>(), onDay: [Date: Int] = [:]
        for (row, _) in best.prefix(max(1, Int((Double(ranked.count) / oneIn).rounded()))) {
            let day = max(PlaceEvents.calendar.startOfDay(for: row.event.starts), PlaceEvents.calendar.startOfDay(for: now))
            guard onDay[day, default: 0] < bigADay else { continue }
            onDay[day, default: 0] += 1
            big.insert(row.id)
        }
        return big
    }

    /// The rows under their days: in a day the big ones first, then the small, each by time, those on since an earlier
    /// day last in their size.
    static func days(_ rows: [PlaceEventRow], big: Set<String>, now: Date) -> [PlaceEventDay] {
        let today = PlaceEvents.calendar.startOfDay(for: now)
        func place(_ row: PlaceEventRow) -> Int {
            (big.contains(row.id) ? 0 : 2) + (PlaceEvents.calendar.startOfDay(for: row.event.starts) < today ? 1 : 0)
        }
        var at = 0
        return PlaceEvents.days(rows, now: now).map { day in
            var day = day
            // Swift's sort is stable, so each part keeps its order by time.
            day.rows.sort { place($0) < place($1) }
            day.at = at
            at += 1 + day.rows.count
            return day
        }
    }

    /// A small row's place, as the Town feed's small card says it, with the town that card leaves off a St. Cloud high
    /// school ("Apollo High School, St. Cloud"): here a place with no town reads as ours.
    static func place(_ item: FeedCardItem) -> String? {
        guard let place = SmallEventCard.place(item).first else { return nil }
        let town = "St. Cloud"
        return item.whereLine?.hasPrefix(town) == true && !place.contains(town) ? "\(place), \(town)" : place
    }

    /// An Event's time: "Until Feb 20" for one on since an earlier day, "Last day" on its last, the Event calendar's
    /// words, else when it starts.
    static func time(_ event: DailyEvent, now: Date) -> (text: String, spoken: String, still: Bool) {
        let when = event.ownWhen
        guard when.stillOnFromBefore(now) else { return PlaceEvents.time(event, now: now) }
        let text = Town.days(from: now, to: when.lastDay) <= 0 ? "Last day" : "Until \(when.until(now))"
        return (text, text, true)
    }

    /// The list from its top, a day's title as nil: `PlaceEventDay.at` counts the same way.
    static func cards(_ days: [PlaceEventDay]) -> [PlaceEventRow?] {
        days.flatMap { [nil] + $0.rows.map(Optional.some) }
    }

    /// What a card (nil: a day's title) draws from the network in a page `width` points wide, for reading ahead.
    static func pictures(_ card: PlaceEventRow?, big: Set<String>, width: CGFloat) -> FeedPictures {
        guard let card else { return FeedPictures(height: EventsMetric.dayHeight) }
        let item = card.event.item, isBig = big.contains(card.id)
        let box = isBig ? CGSize(width: width - 2 * SearchMetric.side, height: EventsMetric.bigPhoto)
            : CGSize(width: PlaceEventsMetric.listPhoto, height: PlaceEventsMetric.listPhoto)
        return FeedPictures(photos: item.image.url.map { [.init(url: $0, box: box, fit: true)] } ?? [],
                            height: box.height + (isBig ? EventsMetric.bigWords : PlaceEventsMetric.listRowTop))
    }

    /// The photos the list shows before any scroll.
    static func firstPhotos(_ rows: [PlaceEventRow], big: Set<String>, width: CGFloat, now: Date) -> [FeedPictures.Photo] {
        let cards = cards(days(rows, big: big, now: now)).map { pictures($0, big: big, width: width) }
        let first = FeedReadAhead.ahead(count: cards.count, after: -1, width: width, screens: EventsMetric.firstScreen) {
            (cards[$0].height, cards[$0].photos.count)
        }
        return cards[first].flatMap(\.photos)
    }
}

/// The mock's measures (BP app `references/events-page-scroll/SPEC.md`), 1 pt to the CSS pixel.
nonisolated enum EventsMetric {
    /// From the field's foot to the bars, and from the bars to the first day.
    static let barsTop: CGFloat = 18
    static let dayTop: CGFloat = 22
    static let bigTop: CGFloat = 14
    /// Between two big cards, and from a big card to a small one.
    static let bigGap: CGFloat = 20
    static let bigToSmall: CGFloat = 18
    static let bigPhoto: CGFloat = 222
    static let whenTop: CGFloat = 10
    static let titleTop: CGFloat = 3
    static let placeTop: CGFloat = 2

    // The swap: the old cards fade, then each new one rises into place on `Motion.select`, one after the other.
    static let fade: Double = 0.12
    static let fadeScale: CGFloat = 0.98
    static let popRise: CGFloat = 22
    static let popScale: CGFloat = 0.9
    static let popIn: Double = 0.16
    static let popGap: Double = 0.04
    /// The titles and cards that pop, more than a screen holds; the rest are there as you reach them.
    static let popMost = 12
    /// By when the last of them has settled: a card scrolled to later never pops.
    static let popOver: Double = 1.2
    /// The new cards wait this long from the tap for their photos, a Place page's wait (`Opener.placeWait`), so they
    /// don't pop up as grey boxes.
    static let photoWait: Double = 0.4

    // For reading ahead, about: a day's title and its room, a big card's words and room, the share of the screen the
    // list has under the bars.
    static let dayHeight: CGFloat = 42
    static let bigWords: CGFloat = 90
    static let firstScreen: CGFloat = 0.7
    /// The bars of each row on screen before a scroll sideways: only their photos are read ahead.
    static let barsInView = 3
}

/// The page under the field.
struct EventsPageList: View {
    @Environment(SearchModel.self) private var model
    @Environment(TownFeed.self) private var townFeed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    /// The bar that is on: the field's page keeps it while typed words have the list's place.
    @Binding var picked: InterestPick?
    @State private var width: CGFloat = 0
    /// The bars as they stood when the calendar was in, so they hold still under a thumb (backlog 109). nil until then.
    @State private var bars: [InterestPick]?
    /// The bar the list shows: it follows `picked` once its old cards have faded.
    @State private var shown: InterestPick?
    /// A new list for each swap, so its cards are new too.
    @State private var turn = 0
    @State private var leaving = false
    @State private var popping = false
    @State private var swap: Task<Void, Never>?

    init(picked: Binding<InterestPick?>) {
        _picked = picked
        _shown = State(initialValue: picked.wrappedValue)
    }

    var body: some View {
        // Once tried, a calendar that isn't in stays "no calendar" through each retry, so nothing blinks.
        let noCalendar = model.calendar.events == nil && model.calendarTried
        // The full list waits for the Town feed too: its order says which cards are big.
        let loading = (model.calendar.events == nil && !noCalendar) || (shown == nil && model.isLoading(.event))
        // A failed first read gives Search no Events (`SearchPage.cards`): that isn't a town with nothing planned.
        let failed = noCalendar && townFeed.failed && townFeed.entries == nil
        VStack(alignment: .leading, spacing: 0) {
            if let bars {
                if !bars.isEmpty {
                    BrowseRows(picks: bars, picked: picked, tap: pick)
                        .padding(.top, EventsMetric.barsTop)
                }
            } else if !noCalendar {
                BrowseSkeleton()
                    .padding(.top, EventsMetric.barsTop)
            }
            if failed {
                notRead
                    .transition(.opacity)
            } else if loading {
                EventsSkeleton()
                    .transition(.opacity)
            } else {
                list
                    .id(turn)
                    .opacity(leaving ? 0 : 1)
                    .scaleEffect(leaving && !reduceMotion ? EventsMetric.fadeScale : 1, anchor: .top)
                    .transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: loading)
        .animation(Motion.smooth, value: failed)
        .onChange(of: model.calendar.events != nil, initial: true) { _, isIn in
            guard isIn, bars == nil else { return }
            bars = BrowseByCategory.shown((model.calendar.events ?? []).filter { $0.squarePhoto != nil },
                                          now: DailyClock.now(.now), picked: Interests.get())
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task(id: bars) { await readAhead() }
        .onDisappear { swap?.cancel(); settle() }
    }

    @ViewBuilder private var list: some View {
        TimelineView(.everyMinute) { context in
            let now = DailyClock.now(context.date)
            let rows = EventsPage.rows(events(shown), now: now)
            if rows.isEmpty {
                fills(PageNote(title: PageNoteCopy.nothingPlanned))
            } else {
                PlaceEventList(rows: rows, now: now, big: EventsPage.big(rows, rank: model.feedRank, now: now), popping: popping,
                               onOpen: { model.remember("e:\($0)") })
                    .padding(.horizontal, SearchMetric.side)
            }
        }
    }

    /// Neither read came: the page's note.
    private var notRead: some View {
        fills(.failed {
            await model.calendar.load()
            await townFeed.refresh()
        })
    }

    /// The note mid-way between the field and the tab bar, `fillsPage` less the room the page keeps for both.
    private func fills(_ note: PageNote) -> some View {
        note.containerRelativeFrame(.vertical) { height, _ in
            max(0, height - SearchMetric.fieldFoot - SearchMetric.tabBarClearance)
        }
    }

    private func events(_ pick: InterestPick?) -> [DailyEvent] {
        EventsPage.events(pick, calendar: model.calendar.events,
                          feed: model.row(.event).compactMap(\.card).compactMap { YouCalendar.event(from: $0) })
    }

    private func firstPhotos(_ pick: InterestPick?) -> [FeedPictures.Photo] {
        let now = DailyClock.now(.now), rows = EventsPage.rows(events(pick), now: now)
        return EventsPage.firstPhotos(rows, big: EventsPage.big(rows, rank: model.feedRank, now: now), width: width, now: now)
    }

    /// The first photos of the categories in view, one after the other behind this list's own, so their cards pop up
    /// drawn. Not for a bar further along, and none with Low Data Mode on: a tap reads its own.
    private func readAhead() async {
        guard let bars, FeedReadAhead.screens > 1, (try? await Task.sleep(for: .seconds(1))) != nil else { return }
        for pick in bars.prefix(EventsMetric.barsInView) + bars.dropFirst(BrowseRows.top(bars.count)).prefix(EventsMetric.barsInView) {
            for photo in firstPhotos(pick) {
                guard !Task.isCancelled else { return }
                await FeedCardImageLoader.shared.ready(photo.url, box: photo.box, scale: displayScale, fit: photo.fit)
            }
        }
    }

    /// A tap turns its bar on at once, or off when it was; the last of two quick taps wins.
    private func pick(_ pick: InterestPick) {
        picked = picked == pick ? nil : pick
        swap?.cancel()
        withAnimation(.easeOut(duration: EventsMetric.fade)) { leaving = true }
        let photos = firstPhotos(picked), tapped = ContinuousClock.now
        FeedPictures(photos: photos).readAhead(scale: displayScale)
        swap = Task {
            try? await Task.sleep(for: .seconds(EventsMetric.fade))
            while !Task.isCancelled, ContinuousClock.now - tapped < .seconds(EventsMetric.photoWait),
                  photos.contains(where: { FeedCardImageLoader.shared.largest(for: $0.url) == nil }) {
                try? await Task.sleep(for: .milliseconds(20))
            }
            guard !Task.isCancelled else { return }
            popping = true
            settleOn(picked)
            try? await Task.sleep(for: .seconds(EventsMetric.popOver))
            guard !Task.isCancelled else { return }
            popping = false
        }
    }

    private func settleOn(_ pick: InterestPick?) {
        shown = pick
        turn += 1
        leaving = false
    }

    /// The page went away mid-swap: it comes back on the bar that is on, at rest.
    private func settle() {
        popping = false
        if leaving { settleOn(picked) }
    }
}

/// A new card's way in: it fades in, risen from under its place and a little smaller. With Reduce Motion it only fades.
struct PopIn: ViewModifier {
    let at: Int
    @State private var isIn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(at: Int, popping: Bool) {
        self.at = at
        _isIn = State(initialValue: !popping || at >= EventsMetric.popMost)
    }

    func body(content: Content) -> some View {
        let wait = Double(at) * EventsMetric.popGap, still = isIn || reduceMotion
        content
            .scaleEffect(still ? 1 : EventsMetric.popScale)
            .offset(y: still ? 0 : EventsMetric.popRise)
            .animation(Motion.select.delay(wait), value: isIn)
            .opacity(isIn ? 1 : 0)
            .animation(.linear(duration: EventsMetric.popIn).delay(wait), value: isIn)
            .onAppear { isIn = true }
    }
}

/// A big card: the photo, then its time, title and place under it (the mock's look B).
struct BigEventCard: View {
    let row: PlaceEventRow
    let now: Date
    let onOpen: () -> Void

    var body: some View {
        let item = row.event.item
        let time = EventsPage.time(row.event, now: now), more = PlaceEvents.moreDates(row.more.count)
        NavigationLink(value: item) {
            VStack(alignment: .leading, spacing: 0) {
                SearchPhoto(item: SearchItem(id: "e:\(item.id)", kind: .event, name: item.title, photo: .card(item.image), card: item))
                    .frame(maxWidth: .infinity)
                    .frame(height: EventsMetric.bigPhoto)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.tile, style: .continuous))
                    .pictureSpot(corner: Radius.tile)
                HStack(spacing: 0) {
                    Self.when(time.text + (more == nil ? "" : " · "))
                    if let more {
                        // Holds the button's room, as the small row's: the button is laid over it, outside the card's.
                        Self.when(more)
                            .hidden()
                            .anchorPreference(key: MoreSpot.self, value: .bounds) { $0 }
                    }
                }
                .lineLimit(1)
                .padding(.top, EventsMetric.whenTop)
                Text(item.title)
                    .font(.display(20))
                    .lineHeight(Font.cardTitleLine)
                    .foregroundStyle(Hue.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.top, EventsMetric.titleTop)
                if let place = item.whereLine {
                    Text(place)
                        .font(.sans(14))
                        .foregroundStyle(Hue.inkSecondary)
                        .lineLimit(1)
                        .padding(.top, EventsMetric.placeTop)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.pictureInside))
        .simultaneousGesture(TapGesture().onEnded(onOpen))
        .countsSeen(item.id, .event)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([time.spoken, item.title, item.whereLine, more].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
    }

    /// The words over the title: when, and "+2 more dates".
    static func when(_ words: String) -> Text {
        Text(words)
            .font(.sansSemibold(13))
            .foregroundStyle(Hue.inkSecondary)
    }
}

/// The bars' shapes while the calendar loads.
private struct BrowseSkeleton: View {
    private let widths: [[CGFloat]] = [[144, 156, 150], [94, 122, 145]]

    var body: some View {
        VStack(alignment: .leading, spacing: BrowseMetric.gap) {
            ForEach(widths, id: \.self) { row in
                HStack(spacing: BrowseMetric.gap) {
                    ForEach(row, id: \.self) { width in
                        SkeletonBlock(cornerRadius: BrowseMetric.chipCorner)
                            .frame(width: width, height: BrowseMetric.chipHeight)
                    }
                }
            }
        }
        .padding(.horizontal, SearchMetric.side)
        // Cut to the page's width, as `ShelfSkeleton`: with no `minWidth` the bars widen the whole page.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
        .shimmering()
        .accessibilityHidden(true)
    }
}

/// A day with a big card and two small ones, while the Events load.
private struct EventsSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SkeletonLine(widthFraction: 0.4, height: 16)
                .padding(.top, EventsMetric.dayTop)
            SkeletonBlock(cornerRadius: Radius.tile)
                .frame(height: EventsMetric.bigPhoto)
                .padding(.top, EventsMetric.bigTop)
            SkeletonLine(widthFraction: 0.2)
                .padding(.top, EventsMetric.whenTop)
            SkeletonLine(widthFraction: 0.6, height: 18)
                .padding(.top, SearchMetric.cardTextTop)
            ForEach(0..<2, id: \.self) { _ in
                HStack(alignment: .top, spacing: PlaceEventsMetric.listPhotoGap) {
                    SkeletonBlock(cornerRadius: Radius.button)
                        .frame(width: PlaceEventsMetric.listPhoto, height: PlaceEventsMetric.listPhoto)
                    VStack(alignment: .leading, spacing: SearchMetric.cardTextTop) {
                        SkeletonLine(widthFraction: 0.8, height: 16)
                        SkeletonLine(widthFraction: 0.3)
                        SkeletonLine(widthFraction: 0.5)
                    }
                    .padding(.top, PlaceEventsMetric.listTextTop)
                }
                .padding(.top, EventsMetric.bigToSmall)
            }
        }
        .padding(.horizontal, SearchMetric.side)
        .shimmering()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
