//
//  CardTime.swift
//  Block Party — when, on every Town card: plain words just under the title, as Instagram's feed puts its
//  time under the caption, with no chip and no pill (BP app inside-cards 25 and 26; Jesse, 2026-11-07,
//  "i agree with all" to the page that drew it), but for "HAPPENING NOW" while it's on (happening-now 08). The photo's top keeps only its credit and the host's logo.
//

import SwiftUI

/// The time's one look on the photo card, the poster, the white card, News and the game card: SF Pro
/// SemiBold 14, white over a picture (under the title's shadow, which the caller's words carry), the small
/// line's grey on white, white on the poster too (BP app backlog 90). On now, "HAPPENING NOW" (milk white over a picture) cross-fades in at the start
/// minute (BP app happening-now 08), a long Event's part named after it. At accessibility sizes it may take a second line: never cut off.
struct CardTime: View {
    let text: String
    var spoken: String? = nil
    /// On right now: "HAPPENING NOW", in place of `text`.
    var now = false
    /// A long Event's part on now: "HAPPENING NOW", then "Artist talk" (BP app happening-now 04).
    var part: String? = nil
    /// Its Event, so a game on now says plain "Now" (`HappeningNow.item`); nil for News and a Schedule's part. No
    /// default, so no card can leave it out.
    let item: FeedCardItem?
    let color: Color
    /// Over a picture "HAPPENING NOW" is milk white; false on a white card, grey.
    var onPicture = true
    /// Lines at the default text sizes, one more at accessibility sizes: the game card's day over its time is 2.
    var lines = 1
    /// A Friends Event: the line ends with the Friends mark (`WhenWords`), after `tight` when `text` and the mark
    /// have no room.
    var friends = false
    var tight: String? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // A ZStack, not a Group: a Group hands the transition to each line, and the one coming in never
        // sees `now` change, so it would cut.
        ZStack(alignment: .leading) {
            if now {
                live.transition(.opacity)
            } else {
                words(text, spoken: spoken ?? text).transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: now)
    }

    private var live: some View {
        HStack(spacing: PhotoChip.dotGap) {
            HappeningNow(item: item, onPicture: onPicture)
            if let part {
                Text(part)
                    .font(.sansSemibold(14))
                    .foregroundStyle(color)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? lines + 1 : lines)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WhenWords.spoken([FeedWhenLine.now.spoken, part].compactMap { $0 }.joined(separator: ", "),
                                             friends: friends))
    }

    private func words(_ text: String, spoken: String) -> some View {
        WhenWords(text: text, tight: tight, friends: friends)
            .font(.sansSemibold(14))
            .foregroundStyle(color)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? lines + 1 : lines)
            .accessibilityElement(children: .ignore)
        .accessibilityLabel(WhenWords.spoken(spoken, friends: friends))
    }
}

/// A time line's words, ending on a Friends Event with the Friends mark, "Fri · 7 PM · (two people) Friends": Apple's
/// two people, as New post's Friends and the Friends tab (Jesse, 2026-12-27: "switch the tab back to two people three
/// looks off"), and the word a Friends post says, in the line's own size and colour (BP app backlog 113). A Public Event's line is its words alone. The line's age gives way when the mark
/// has no room (`tight`, the line without it); where a line may wrap and still has none, its last part (the time) goes
/// down whole with the mark, which is never on a line alone. While the Event is on, "HAPPENING NOW" shows alone, as it
/// does without an age (picked); VoiceOver still says "Friends only".
struct WhenWords: View {
    let text: String
    /// `text` without its age; nil when it has none.
    var tight: String? = nil
    let friends: Bool

    /// What VoiceOver says of the mark, after the line's own words.
    static let spoken = "Friends only"

    var body: some View {
        if friends, let tight, tight != text {
            ViewThatFits(in: .horizontal) {
                Self.words(text, friends: true)
                Self.words(tight, friends: true)
            }
        } else {
            Self.words(text, friends: friends)
        }
    }

    /// `words`, then on a Friends Event a dot, the two people and "Friends", held to `words` by spaces that don't break.
    static func words(_ words: String, friends: Bool) -> Text {
        guard friends else { return Text(words) }
        return Text("\(Text(glued(words)))\u{00A0}·\u{00A0}\(Image(systemName: "person.2"))\u{00A0}\(Text(NewPostCopy.friends))")
    }

    /// `words` with its last part unbreakable, "Wed, Dec 30 · 10:30 AM": a line that wraps breaks before the time, not
    /// inside it. A line of one part breaks where it likes.
    static func glued(_ words: String) -> String {
        guard let dot = words.range(of: " · ", options: .backwards) else { return words }
        return words[..<dot.upperBound] + words[dot.upperBound...].replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// `spoken`, with the mark's words after it on a Friends Event.
    static func spoken(_ spoken: String, friends: Bool) -> String {
        friends ? "\(spoken), \(Self.spoken)" : spoken
    }
}
