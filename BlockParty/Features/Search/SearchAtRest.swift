//
//  SearchAtRest.swift
//  Block Party — Search with nothing typed: the map of today's Events (happening-now 09), then the five photo tiles
//  (BP app backlog 89), all on one screen, and nothing under them (BP app backlog 137; Jesse, 2026-12-25: "keep the map
//  card up top, and then the 5 different cards ... then just remove everything else on the search tab beneath it").
//  Over the map, the one thing that waits for you, while something does (`SearchWaiting`, BP app backlog 148). The page
//  is full to the tab bar: the tiles take the height the rest leaves.
//
//  Reference: the mock Jesse said yes to (2026-12-25, https://claude.ai/artifact/NbJocnruPaNZxb1pP4GiDK, BP app
//  `references/search-only-tiles/`); what waits and the full page: 2026-12-28, `references/search-full-page/`.
//

import SwiftUI

struct SearchAtRest: View {
    @Environment(TownFeed.self) private var townFeed
    @Environment(EventCalendarModel.self) private var calendar
    @Environment(FriendsBook.self) private var book
    @Environment(Notices.self) private var notices
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// What the X put away (`SearchWaiting.putAway`).
    @AppStorage("search.putAway") private var putAway = ""

    var body: some View {
        // Each minute, so the map's cards and its day keep up with the clock.
        TimelineView(.everyMinute) { context in
            let waiting = waiting(now: context.date)
            VStack(alignment: .leading, spacing: 0) {
                if let waiting {
                    SearchWaitingRow(waiting: waiting, now: context.date) {
                        putAway = waiting.putAway(by: auth.accountKey, now: context.date)
                    }
                    .padding(.top, NowMapFrame.top)
                    .id(waiting.id)
                    .transition(SearchWaitingRow.transition(reduceMotion: reduceMotion))
                }
                // The map on its own clock.
                SearchNowMap(now: TodayBubbleClock.now(context.date))
                SearchTiles(now: context.date)
                // Nothing read and the read failed: the quiet line, reading again by itself, so a map
                // with nothing on it isn't taken for a day with nothing on.
                if townFeed.failed && townFeed.entries == nil {
                    SectionFailedLine { await townFeed.refresh() }
                        .padding(.top, FriendsMetric.noteTop)
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.bentoExpand, value: waiting?.id)
        }
        .visitTask(id: auth.accountKey) { await book.refresh() }
        .visitTask(id: auth.accountKey) { await book.refreshSuggestions(marks: false) }
    }

    private func waiting(now: Date) -> SearchWaiting? {
        SearchWaiting.next(requests: book.requests, notice: notices.newest(HelloInbox.shared.recent(now: now)),
                           going: going(now: now), suggested: book.suggested,
                           below: SearchWaiting.below(putAway, account: auth.accountKey, now: now))
    }

    /// Events your friends are going to, soonest first, as the Friends page lists them.
    private func going(now: Date) -> [DailyEvent] {
        #if DEBUG
        if LaunchFlags.has(.friendsNone) { return [] }
        #endif
        return DailyEvent.sampleFriendsGoing(now: now)
            ?? calendar.friendsGoing(feed: townFeed.cards, hides: townFeed.hides, now: now)
    }
}
