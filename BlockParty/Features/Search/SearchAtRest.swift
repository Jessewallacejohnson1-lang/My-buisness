//
//  SearchAtRest.swift
//  Block Party — Search with nothing typed: the map of today's Events (happening-now 09), then the five photo tiles
//  (BP app backlog 89), all on one screen, and nothing under them (BP app backlog 137; Jesse, 2026-12-25: "keep the map
//  card up top, and then the 5 different cards ... then just remove everything else on the search tab beneath it").
//
//  Reference: the mock Jesse said yes to (2026-12-25, https://claude.ai/artifact/NbJocnruPaNZxb1pP4GiDK, BP app
//  `references/search-only-tiles/`).
//

import SwiftUI

struct SearchAtRest: View {
    @Environment(TownFeed.self) private var townFeed

    var body: some View {
        // Each minute, so the map's cards and its day keep up with the clock.
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 0) {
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
        }
    }
}
