//
//  HappeningNowPill.swift
//  Block Party — "HAPPENING NOW" in a pill, wherever an Event that isn't a game is on right now
//  (BP app happening-now 08). Modelled on the App Store's event tag, measured off Mobbin: 24 pt tall,
//  7 pt corners, white at 95%, semibold capitals with a little letter spacing. Apple's green dot stays
//  in front, the app's "on now" mark. Jesse at Check-in 1: "I like the white, and then I want the
//  uppercase happening now." A game keeps its own "Live" chip.
//

import SwiftUI

struct HappeningNowPill: View {
    /// White at 95% over a photo or the poster; `Hue.fill` on a white card, where white wouldn't show.
    var fill: Color = Self.onPicture

    static let onPicture = Color.white.opacity(0.95)
    static let height: CGFloat = 24
    static let corner: CGFloat = 7
    static let side: CGFloat = 10
    static let dot: CGFloat = 7
    static let gap: CGFloat = 5

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: Self.gap) {
            Circle().fill(Hue.now).frame(width: Self.dot, height: Self.dot)
            Text("Happening now")
                .font(.sansSemibold(12))
                .tracking(0.4)
                .textCase(.uppercase)
                .foregroundStyle(Hue.ink.onLightCanvas)
                // At accessibility sizes it may take a second line, never spilling past its card.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        }
        .padding(.horizontal, Self.side)
        .frame(minHeight: Self.height)
        .background(RoundedRectangle(cornerRadius: Self.corner, style: .continuous).fill(fill))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FeedWhenLine.now.spoken)
    }
}

#Preview {
    VStack(spacing: 16) {
        HappeningNowPill()
        HappeningNowPill(fill: Hue.fill)
    }
    .padding()
    .background(Color.gray)
}
