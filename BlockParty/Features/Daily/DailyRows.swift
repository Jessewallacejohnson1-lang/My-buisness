//
//  DailyRows.swift
//  Block Party — the title over a sideways row (Suggested for you's people cards, `DailyPeople.swift`), from the
//  Block Party tab's rows (BP app docs/plans/daily-tab, ticket 21). The row of Town cards itself left with the page
//  that drew it (codebase-health-5 05).
//

import SwiftUI

/// Sizes from the Check-in 1 page Jesse said yes to (BP app `references/daily-rows/mock.html`),
/// drawn after the Daily inspo board's Town cards.
nonisolated enum DailyRowMetric {
    /// The page's own margin, so the cards line up with the titles.
    static let side = DailyMetric.side
    /// The row's title, Font Dubai, 18 in and 10 over the cards.
    static let titleSize: CGFloat = 24
    static let titleInset = DailyMetric.side
    static let titleToCards: CGFloat = 10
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
