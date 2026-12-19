//
//  AfterTheBest.swift
//  Block Party — where the Town feed's ranked list runs out (BP app docs/plans/town-feed, ticket 23;
//  Jesse, 2026-10-08 in ticket 10, and at Check-in 1 on 2026-11-01): Instagram's "You're all caught up"
//  with no checkmark. Past it comes the mix (town-feed 92), the next 30 days of Events round after round in
//  `get_town_more`'s order, in the cards the list uses; this draws the line.
//

import SwiftUI

/// Where the ranked list ends: the words between two hairlines, quiet, and nothing stops the scroll.
struct CaughtUpLine: View {
    var body: some View {
        HStack(spacing: 12) {
            hairline
            Text("You're all caught up")
                .font(.sansSemibold(15))
                .foregroundStyle(Hue.inkSecondary.onLightCanvas)
                .fixedSize()
            hairline
        }
        .padding(.horizontal, TownFeedMetric.cardInset)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var hairline: some View {
        Rectangle().fill(Hue.hairline.onLightCanvas).frame(height: 1).frame(maxWidth: .infinity)
    }
}
