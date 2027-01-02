//
//  NoticesBell.swift
//  Block Party — the bell at the left of your picture on Town's top row (`TopRow`, BP app you-tab 20): a tap opens
//  Notifications, and its quiet dot (`UnreadDot`) says something there is new. Bare ink, as Pinterest's marks are.
//

import SwiftUI

struct NoticesBell: View {
    /// Optional, so the Town bar renders alone in a test.
    @Environment(Notices.self) private var notices: Notices?
    @Environment(Opener.self) private var opener: Opener?

    var body: some View {
        let new = notices?.somethingNew == true
        Button { opener?.open(.notifications) } label: {
            BellGlyph()
                .foregroundStyle(Hue.ink)
                .overlay(alignment: .topTrailing) {
                    if new { UnreadDot(ring: Hue.paper) }
                }
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish, haptic: true))
        .accessibilityLabel(new ? "Notifications, new" : "Notifications")
        .accessibilityHint("What you have missed")
        // The mark never grows with Dynamic Type, so a long press enlarges it.
        .accessibilityShowsLargeContentViewer { Text("Notifications") }
    }
}
