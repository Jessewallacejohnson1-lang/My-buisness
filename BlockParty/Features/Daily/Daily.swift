//
//  Daily.swift
//  Block Party — what the Block Party tab (code name Daily) left behind when it went (BP app five-tabs 17): the page's
//  margin and tab bar room the Friends tab and Profile still use, the Town clock, the sample flag and You's section
//  label. Event of the day stays on the Town feed (`DailyEventOfTheDay.swift`), the Week on Friends.
//

import SwiftUI

/// The sizes Daily's page shared with the pages that took its parts.
nonisolated enum DailyMetric {
    static let side: CGFloat = 18
    /// Clears the floating tab bar: the same 96 the other tab scrollers reserve.
    static let tabBarClearance: CGFloat = 96
}

#if DEBUG
/// `-daily-samples`: sample Events of the day, Friends are going and the Week's faces, for design work. Without it a
/// test build shows only what's real, as the App Store build does (Jesse, 2026-10-20).
nonisolated enum DailySamples {
    static let on = LaunchFlags.has(.dailySamples)
}
#endif

/// The Town clock as Event of the day reads it.
nonisolated enum DailyClock {
    static func now(_ date: Date) -> Date {
        #if DEBUG
        // `-daily-hour <h>` holds it at that hour of today in the Town, so morning and
        // evening can be shot at any time of day.
        if let hour = LaunchFlags.value(.dailyHour).flatMap({ Double($0) }) {
            let calendar = Town.gregorian
            return calendar.startOfDay(for: date).addingTimeInterval(hour * 3600)
        }
        #endif
        return date
    }
}

/// A section's small label, centred: SF Mono, as in the Reference's typewriter-style
/// label (Jesse, 2026-09-30). The names are working names; Jesse writes the final words.
struct DailySectionLabel: View {
    let title: String
    let ink: Color

    var body: some View {
        Text(title.uppercased())
            .font(.monoMedium(11).monospaced()).tracking(1.5)
            .foregroundStyle(ink)
            .accessibilityAddTraits(.isHeader)
    }
}
