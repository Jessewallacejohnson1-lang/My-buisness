//
//  SearchAtRest.swift
//  Block Party — Search with nothing typed under All: the map of today's Events (happening-now 09), the tiles
//  (backlog 89), the friends Going (or Suggested for you), Popular this weekend and For you's big cards (BP app
//  backlog 75, `SearchOpening`), then Browse by category (backlog 76). The map on top and Popular above For you:
//  BP app backlog 130 (Jesse, 2026-12-24: "map at top. then swap popular this weekend and for you"; mock
//  https://claude.ai/artifact/BmsiwUFHDJRkZ5gM3SmvAD, BP app `references/search-map-first/`). Everything comes from
//  real things: the Town feed's Events, the reader's calendar order and the Friends tab's suggestions. The part of
//  the day's row, Schools, New in St. Joseph and Around town left All on 2026-12-17 (Jesse: "remove everything else
//  that I didn't say"); the pills and the Event calendar still hold them.
//
//  Reference: round 3's mock (Jesse: "yes agree make sure building it gives it a bp feeling ui", 2026-12-17,
//  https://claude.ai/artifact/1LYYpVNAEjK7dpeQyh3QaH, BP app `references/search-opening/r3/`).
//

import SwiftUI

struct SearchAtRest: View {
    @Environment(SearchModel.self) private var model
    @Environment(TownFeed.self) private var townFeed
    @Environment(FriendsBook.self) private var book
    /// The reader's order as it stood when this visit began: For you picks with it, so an order that lands mid-visit
    /// waits for the next one rather than changing the cards under a thumb. Waiting for the order's read instead left
    /// For you shimmering for over 45 s on BP Build, signed out.
    @State private var order: CalendarOrder?
    /// Browse by category's chips as they stood when this visit's calendar was in: your Interests, then the busiest,
    /// so they hold still under a thumb until the next visit, as For you does (backlog 109).
    @State private var browse: [InterestPick] = []

    var body: some View {
        // Each minute, so an Event that started says Now and today's cards turn to tomorrow's.
        TimelineView(.everyMinute) { context in
            // Under DEBUG `-daily-hour` holds it too, so the cards can be shot at any hour.
            let now = DailyClock.now(context.date)
            let loading = !model.eventsLoaded
            let cards = model.events.compactMap(\.card)
            let forYou = loading ? [] : SearchOpening.forYou(cards, order: order, now: now)
            VStack(alignment: .leading, spacing: 0) {
                // The map first (happening-now 09, backlog 130), on its own clock, then the tiles (backlog 89).
                SearchNowMap(now: TodayBubbleClock.now(context.date))
                SearchTiles(now: context.date)
                if townFeed.failed && townFeed.entries == nil {
                    // Nothing read and the read failed: the quiet line, reading again by itself.
                    SectionFailedLine { await townFeed.refresh() }
                        .padding(.top, FriendsMetric.noteTop)
                } else {
                    OpeningFriends(now: now, loading: loading)
                    // Popular above For you (backlog 130); it still leaves out the Events For you shows.
                    PopularRow(events: loading ? [] : SearchOpening.popular(cards, without: Set(forYou.map(\.id)), now: now),
                               loading: loading, now: now)
                    ForYouDeck(events: forYou, loading: loading, now: now)
                    // Last (backlog 76): the Event calendar's Interests with something coming up.
                    BrowseRow(picks: browse)
                }
            }
        }
        .visitTask { order = model.calendar.order }
        .visitTask(id: model.calendar.events == nil) {
            browse = BrowseByCategory.shown(model.calendar.events ?? [], now: DailyClock.now(.now), picked: Interests.get())
        }
        // Suggested for you reads what the Friends tab reads, on Search's own visit when it has none yet: someone who
        // opens Search before Friends still sees the people they may know.
        .visitTask { if book.suggested.isEmpty { await book.refreshSuggestions() } }
    }
}
