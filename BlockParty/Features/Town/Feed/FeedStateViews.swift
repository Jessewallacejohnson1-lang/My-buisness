//
//  FeedStateViews.swift
//  Block Party — the Town feed's words and its skeleton section. "Didn't load" and empty pages are drawn once, by
//  `PageNote` (BP app codebase-health-5 08).
//
//  Rules encoded here:
//   • A section HEADING is chrome, not data. It is known before the fetch, so the
//     skeleton renders the real heading and only stands in for what is unknown.
//     That is also what stops the heading from jumping when content swaps in.
//   • An error is calm: house voice, sentence case, no code, no red, one verb.
//   • The button says what happens when it is tapped.
//

import SwiftUI

/// The words. Shared so the feed's states cannot drift apart a sentence at a time.
nonisolated enum FeedStateCopy {
    /// The same second line everywhere. It names the likeliest cause and the fix,
    /// and nothing else — a neighbour telling you the wifi dropped.
    static let retryMessage = "Check your connection and try again."

    /// A label that matches what tapping it does: it runs the load again.
    static let retryAction = "Try again"

    /// VoiceOver, once the cards come in after it (BP app backlog 20).
    static let townEventsLoaded = "Events loaded"
    /// The Town feed's pill when a read fails over a kept list: the map sheet's words
    /// (Jesse, 2026-10-09).
    static let offline = "You’re offline."
    /// The pill when the server failed or was too slow: Instagram's words (Jesse, 2026-11-20,
    /// BP app town-feed 68).
    static let serverFault = "Couldn’t refresh feed."
}

/// Why a read over a kept list failed, as the Town feed's pill says it (BP app town-feed 68).
nonisolated enum FeedFault: Equatable {
    /// The phone has no connection.
    case offline
    /// The server failed or was too slow; the phone may be fine.
    case server

    var words: String { self == .offline ? FeedStateCopy.offline : FeedStateCopy.serverFault }
    var symbol: String { self == .offline ? "wifi.slash" : "exclamationmark.arrow.circlepath" }
}

/// A section heading rendered for real above a set of skeleton shapes. The heading
/// is known before the fetch resolves, so standing in for it would be a lie that
/// also costs a layout jump on swap-in. Only the placeholder shapes shimmer, and
/// only they are hidden from VoiceOver — the heading is real content.
struct FeedSkeletonSection<Heading: View, Content: View>: View {
    var spacing: CGFloat
    @ViewBuilder var heading: () -> Heading
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            heading()

            content()
                .shimmering()
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
