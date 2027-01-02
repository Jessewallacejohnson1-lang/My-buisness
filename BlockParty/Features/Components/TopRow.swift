//
//  TopRow.swift
//  Block Party — the one top of Town, Friends and Search (BP app you-tab 20, references/pinterest-top-logo): the house
//  and BlockParty. at the left at Pinterest's logo size and spot, your Profile's round button at the right. On Town
//  the bell is at its left (`NoticesBell`; Jesse, 2027-01-01); the Event calendar opens from Search.
//

import SwiftUI

/// The row's sizes, measured on Pinterest's home at 402 pt, from the safe area's top.
nonisolated enum TopRowMetric {
    /// The house where Pinterest's mark is: 26.4 pt wide, 16.3 from the left, its middle 32 down.
    static let house: CGFloat = 26.4
    static let lead: CGFloat = 16.3
    static let middle: CGFloat = 32
    /// The house to the B.
    static let gap: CGFloat = 4.7
    /// The wordmark's picture, its capitals 20.6 pt tall. They fill the picture from 4% to 79% down, so it sits 8%
    /// of its height low for them to centre on the house.
    static let wordmark: CGFloat = 27.1
    static let wordmarkDrop: CGFloat = wordmark * 0.0833
    /// Everything above what comes under it, on all three.
    static let height: CGFloat = TownBarRules.contentHeight
    /// The bell's middle to your picture's, as Pinterest's + to its chat mark.
    static let bellToYou: CGFloat = 48
}

struct TopRow: View {
    /// The tab's word, for VoiceOver alone: no page word shows (Jesse, 2026-12-10: "i want the page words gone"). Town
    /// has none.
    var word: String? = nil
    /// Town's: the bell.
    var bell = false
    /// Optional, so the Town bar renders alone in a test.
    @Environment(Opener.self) private var opener: Opener?

    var body: some View {
        HStack(spacing: 0) {
            logo
            Spacer(minLength: 0)
            if bell {
                NoticesBell()
                    .padding(.trailing, TopRowMetric.bellToYou - (PageMetric.tapMin + YouButtonMetric.ring) / 2)
            }
            YouButton()
        }
        .padding(.leading, TopRowMetric.lead)
        .padding(.trailing, YouButtonMetric.side)
        .frame(height: TopRowMetric.middle * 2)
        .frame(height: TopRowMetric.height, alignment: .top)
    }

    /// Opens the Town's own page, What's happening (BP app backlog 102; Jesse, 2026-12-21: "you can access it by
    /// pressing the block party up top"). The real artwork, in ink on the page, never text.
    private var logo: some View {
        Button { opener?.open(.townPage(.town)) } label: {
            HStack(spacing: TopRowMetric.gap) {
                HouseMark()
                    .frame(width: TopRowMetric.house, height: TopRowMetric.house * HouseMark.aspect)
                BlockPartyWordmark(height: TopRowMetric.wordmark)
                    .offset(y: TopRowMetric.wordmarkDrop)
            }
            .foregroundStyle(Hue.ink)
            .frame(height: PageMetric.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(word.map { "Block Party \($0)" } ?? "Block Party")
        .accessibilityHint("Opens what's happening in \(TownPageKind.town.name)")
        .accessibilityAddTraits(.isHeader)
        // The mark never grows with Dynamic Type, so a long press enlarges it.
        .accessibilityShowsLargeContentViewer { Text("Block Party") }
    }
}
