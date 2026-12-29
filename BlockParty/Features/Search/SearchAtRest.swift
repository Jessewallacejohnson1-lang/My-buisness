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
    @Environment(RealLifeActions.self) private var actions
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// What the X put away (`SearchWaiting.putAway`).
    @AppStorage("search.putAway") private var putAway = ""
    #if DEBUG
    /// Which of `-search-waiting`'s is up.
    @State private var turn = 0
    #endif

    var body: some View {
        // Each minute, so the map's cards and its day keep up with the clock.
        TimelineView(.everyMinute) { context in
            let waiting = self.waiting(now: context.date)
            VStack(alignment: .leading, spacing: 0) {
                if let waiting {
                    SearchWaitingRow(waiting: waiting, now: context.date) {
                        putAway = waiting.putAway(by: auth.userId, now: context.date)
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
        #if DEBUG
        .task {
            for _ in Self.debugWaiting.dropFirst() {
                try? await Task.sleep(for: .seconds(3))
                turn += 1
            }
        }
        #endif
    }

    private func waiting(now: Date) -> SearchWaiting? {
        let notice = notices.newest(HelloInbox.shared.recent(now: now))
        let below = SearchWaiting.below(putAway, account: auth.userId, now: now)
        #if DEBUG
        if Self.debugWaiting.indices.contains(turn) {
            let kind = Self.debugWaiting[turn], going = self.going(now: now)
            return SearchWaiting.next(
                requests: kind == "request" ? Array(book.requests.prefix(1)) : kind == "requests" ? book.requests : [],
                notice: kind == "notice" ? notice : nil,
                going: going.filter { kind == ($0.item.friendsGoing.count == 1 ? "friend" : "friends") },
                suggested: kind == "suggested" ? book.suggested : [], below: below)
        }
        #endif
        // A friend going and suggestions wait for the friends read, so a request never takes their place under a finger;
        // the calendar is looked through only when nothing comes before it.
        let known = book.loaded || book.failed
        let looks = known && book.requests.isEmpty && notice == nil && below > 2
        return SearchWaiting.next(requests: book.requests, notice: notice, going: looks ? going(now: now) : [],
                                  suggested: known ? book.suggested : [], below: below)
    }

    #if DEBUG
    private static let debugWaiting = LaunchFlags.value(.searchWaiting)?.components(separatedBy: ",") ?? []
    #endif

    /// Events your friends are going to and you aren't yet, soonest first, as the Friends page lists them.
    private func going(now: Date) -> [DailyEvent] {
        #if DEBUG
        if LaunchFlags.has(.friendsNone) { return [] }
        #endif
        let events = DailyEvent.sampleFriendsGoing(now: now)
            ?? calendar.friendsGoing(feed: townFeed.cards, hides: townFeed.hides, now: now)
        return events.filter { !actions.going($0.item).isGoing }
    }
}
