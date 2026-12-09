//
//  CardTime.swift
//  Block Party — when, on every Town card: plain words just under the title, as Instagram's feed puts its
//  time under the caption, with no chip and no pill (BP app inside-cards 25 and 26; Jesse, 2026-11-07,
//  "i agree with all" to the page that drew it), but for the "Happening now" pill while it's on (happening-now 08). The photo's top keeps only its credit and the host's logo.
//

import SwiftUI

/// The time's one look on the photo card, the poster, the white card, News and the game card: SF Pro
/// SemiBold 14, white over a picture (under the title's shadow, which the caller's words carry), the small
/// line's grey on white, BP yellow on the poster. On now, the "Happening now" pill cross-fades in at the start
/// minute (BP app happening-now 08), a long Event's part named after it. At accessibility sizes it may take a second line: never cut off.
struct CardTime: View {
    let text: String
    var spoken: String? = nil
    /// On right now: the "Happening now" pill, in place of `text`.
    var now = false
    /// A long Event's part on now: the pill, then "Artist talk" (BP app happening-now 04).
    var part: String? = nil
    let color: Color
    /// The pill's fill: white over a picture, `Hue.fill` on a white card.
    var pillFill: Color = HappeningNowPill.onPicture
    /// Lines at the default text sizes, one more at accessibility sizes: the game card's day over its time is 2.
    var lines = 1

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // A ZStack, not a Group: a Group hands the transition to each line, and the one coming in never
        // sees `now` change, so it would cut.
        ZStack(alignment: .leading) {
            if now {
                pill.transition(.opacity)
            } else {
                words(text, spoken: spoken ?? text).transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: now)
    }

    private var pill: some View {
        HStack(spacing: PhotoChip.dotGap) {
            HappeningNowPill(fill: pillFill)
            if let part {
                Text(part)
                    .font(.sansSemibold(14))
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([FeedWhenLine.now.spoken, part].compactMap { $0 }.joined(separator: ", "))
    }

    private func words(_ text: String, spoken: String) -> some View {
        HStack(spacing: PhotoChip.dotGap) {
            Text(text)
                .font(.sansSemibold(14))
                .foregroundStyle(color)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? lines + 1 : lines)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}
