//
//  AddLinkedInRow.swift
//  Block Party — Add your LinkedIn, one quiet row under Edit profile on your own Profile (BP app onboarding-fixes
//  08, mock A `references/onboarding-fixes/mock.html`, Reference: Instagram's "Complete your profile"). Jesse,
//  2026-12-15: "LinkedIn underneath profiles", never a pop-up. Shown to someone LinkedIn is offered to with no link
//  yet (`LinkedIn.showsRow`); Add opens Connect LinkedIn, ✕ hides it for good.
//

import SwiftUI

/// The mock's measures: 20 pt under the buttons, 56 tall, LinkedIn's logo 40 pt, 12 pt gaps, a 34 pt ink Add
/// pill with 16 pt sides, the ✕ 28 pt.
private enum Metric {
    static let top: CGFloat = 20
    static let height: CGFloat = 56
    static let logo: CGFloat = 40
    static let gap: CGFloat = 12
    static let pill: CGFloat = 34
    static let pillSide: CGFloat = 16
    static let close: CGFloat = 28
}

struct AddLinkedInRow: View {
    let add: () -> Void
    let hide: () -> Void
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        HStack(spacing: Metric.gap) {
            // LinkedIn's own file, unchanged; the words say its name, so VoiceOver skips it.
            Image("LinkedInBug")
                .resizable()
                .scaledToFit()
                .frame(width: Metric.logo, height: Metric.logo)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Add your LinkedIn")
                    .font(.sansSemibold(16))
                    .foregroundStyle(glass.words)
                // The mock's 14 pt, between Apple's steps: `.sans(14)` snaps to 15 and cut the line short.
                Text("For neighbors into networking")
                    .appleFont(14)
                    .foregroundStyle(glass.greyWords)
            }
            .lineLimit(1)
            // Its column takes the room left, so the gap to Add stays 12 pt (a Spacer added a second gap).
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: add) {
                Text("Add")
                    .font(.displaySemi(15))
                    .foregroundStyle(glass == nil ? Hue.surface : Hue.ink)
                    .padding(.horizontal, Metric.pillSide)
                    .frame(height: Metric.pill)
                    .background(glass.words, in: Capsule())
                    .frame(minHeight: PageMetric.tapMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Add your LinkedIn")
            Button(action: hide) {
                Image(systemName: "xmark")
                    .font(.glyph(15))
                    .foregroundStyle(glass.greyWords)
                    .frame(width: Metric.close, height: Metric.close)
                    .frame(minWidth: PageMetric.tapMin, minHeight: PageMetric.tapMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .padding(.horizontal, -(PageMetric.tapMin - Metric.close) / 2)
            .accessibilityLabel("Hide Add your LinkedIn")
        }
        .frame(height: Metric.height)
        .padding(.top, Metric.top)
    }
}
