//
//  NoticesBell.swift
//  Block Party — the bell beside your name on your Profile, and beside your Place's or Organizer page's while you're
//  switched to it (BP app you-tab 20; on the Town bar until then): a tap opens Notifications, and its quiet dot says
//  something there is new.
//

import SwiftUI

struct NoticesBell: View {
    /// The name's.
    var ink: Color = Hue.ink
    /// What the dot's ring sits on; clear on glass.
    var ring: Color = Hue.paper
    @Environment(Notices.self) private var notices: Notices?
    @Environment(Opener.self) private var opener: Opener?

    /// How far the 44 pt box starts over the name's end: the ink stands 11 pt after it, as the mock has it.
    static let pull: CGFloat = 1
    /// What the box reaches past the name's line, above and below, so the head stands as it did without it.
    static let reach: CGFloat = 10

    var body: some View {
        let new = notices?.somethingNew == true
        Button { opener?.open(.notifications) } label: {
            BellGlyph()
                .foregroundStyle(ink)
                .overlay(alignment: .topTrailing) {
                    if new { UnreadDot(ring: ring) }
                }
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish, haptic: true))
        .padding(.vertical, -Self.reach)
        .padding(.leading, -Self.pull)
        .accessibilityLabel(new ? "Notifications, new" : "Notifications")
        .accessibilityHint("What you have missed")
        // The mark never grows with Dynamic Type, so a long press enlarges it.
        .accessibilityShowsLargeContentViewer { Text("Notifications") }
    }
}
