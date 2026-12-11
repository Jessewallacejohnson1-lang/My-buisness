//
//  FriendsTop.swift
//  Block Party — the top of the Friends tab since the Block Party tab left (BP app docs/plans/five-tabs, ticket 17;
//  mock https://claude.ai/artifact/7UH5oYdUECwC99y2rq6g7A, option B): the Block Party tab's own top moved over, the
//  wordmark at the left and the Town's round logo at the right, Messages' paper plane beside the logo, and under them
//  the Week. A day in the Week opens the Event calendar on it; today keeps its ring.
//
//  The row is Apple News' Discover top as daily-tab 19 drew it (take 11, `references/daily-news/mock.html`).
//

import SwiftUI

/// Sizes from take 11, the mock Jesse picked (BP app `references/daily-news/mock.html`), drawn over Apple News'
/// Discover (`references/daily-news/refs/news-discover.jpg`).
nonisolated enum FriendsTopMetric {
    static let side: CGFloat = 20
    /// The wordmark's height, and the Town logo's circle: News' seal is about 60pt.
    static let wordmark: CGFloat = 38
    static let logo: CGFloat = 60
    /// From the logo row to the Week.
    static let toWeek: CGFloat = 4
    /// Between the paper plane's 44 pt target and the logo. Picked: the mock set the plane just left of the logo.
    static let planeGap: CGFloat = 4
}

/// What the Week shows, from the shell: each day's Events from the Event calendar's read, the friends going each day,
/// and where a tap goes.
struct FriendsWeekTop {
    /// The friends going each day (`DailyWeek.friendsGoing`).
    var friends: [String: [FeedFriend]] = [:]
    /// The Event calendar's Events by day (`SearchModel.calendarDays`); nil until read.
    var calendar: [Date: [DailyEvent]]? = nil
    /// The Event calendar on its own page, on a day.
    var open: (Date) -> Void = { _ in }
}

/// The wordmark, then whatever sits beside the logo (Messages' plane), then the Town's logo, on one line. The logo
/// opens the Town's own page (Jesse, 2026-10-26; follows 04); the wordmark does nothing (five-tabs 17).
struct FriendsMasthead<Trailing: View>: View {
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: FriendsTopMetric.planeGap) {
            // VoiceOver's heading for the tab, as the large title was.
            BlockPartyWordmark(height: FriendsTopMetric.wordmark)
                .foregroundStyle(Hue.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Friends")
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing
            NavigationLink(value: TownPageKind.town) {
                Image(Town.logo)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: FriendsTopMetric.logo, height: FriendsTopMetric.logo)
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel(TownPageKind.town.name)
        }
        .padding(.horizontal, FriendsTopMetric.side)
    }
}

/// The Week under the masthead: today and the six days after it, today's ring kept; a day opens the Event calendar
/// there, and the calendar button opens it on today.
struct FriendsWeek: View {
    let top: FriendsWeekTop

    var body: some View {
        TimelineView(.everyMinute) { context in
            let days = DailyWeek.days(from: DailyClock.now(context.date))
            DailyWeekRow(days: days, shown: days[0].id, friends: top.friends,
                         events: DailyWeek.photoFirst(days, in: top.calendar)) { day in
                top.open(day.start)
            } openCalendar: {
                top.open(days[0].start)
            }
        }
    }
}
