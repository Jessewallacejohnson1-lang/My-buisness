//
//  CommunityStories.swift
//  Block Party — the Friends tab's Community tab (BP app friends 23): the Town's Community stories, the good or new
//  things in the Town, newest first, each drawn as the Town feed draws the same News, a tap doing what it does there
//  (mock `references/community-tab/stories.html`, Jesse's yes 2026-12-20). Agents pick them (the community-stories
//  skill); the server keeps each 90 days.
//

import SwiftUI

/// The stories, read on each visit to the Community tab; a failed read keeps what was there.
@MainActor @Observable
final class CommunityStories {
    /// Nil until the first read lands.
    private(set) var stories: [TownNews]?
    private(set) var failed = false
    @ObservationIgnored private let api = CommunityAPI(.app)

    func read() async {
        do {
            stories = try await api.getCommunityStories()
            failed = false
        } catch {
            Log.network("CommunityStories: \(error)")
            failed = true
        }
    }
}

struct CommunityStoriesList: View {
    let model: CommunityStories
    @Environment(RealLifeActions.self) private var actions

    var body: some View {
        Group {
            if let stories = model.stories {
                if stories.isEmpty {
                    FriendsEmptyLine(words: "No Community stories yet") { EmptyView() }
                } else {
                    TownFeedColumn(items: stories.map(TownFeedItem.news), entrance: false)
                }
            } else if model.failed {
                ChatFailedLine { await read() }
            } else {
                // The Town feed's own skeleton of a card (never a spinner).
                VStack(spacing: TownFeedMetric.cardGap) {
                    ForEach(0..<2, id: \.self) { _ in
                        SkeletonBlock(cornerRadius: Radius.card).aspectRatio(4.0 / 5.0, contentMode: .fit)
                    }
                }
                .padding(.horizontal, TownFeedMetric.cardInset)
                .padding(.top, 12)
                .shimmering()
                .accessibilityLabel("Loading Community stories")
            }
        }
        .task { await read() }
    }

    private func read() async {
        await model.read()
        // Their hearts, every account's and yours, as the read sent them.
        if let stories = model.stories { actions.read(news: stories) }
    }
}
