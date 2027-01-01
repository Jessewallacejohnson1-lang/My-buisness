//
//  CommunityStories.swift
//  Block Party — the Friends tab's Community tab (BP app friends 23): the Town's Community stories, the good or new
//  things in the Town, newest first, each drawn as the Town feed draws the same News, a tap doing what it does there
//  (mock `references/community-tab/stories.html`, Jesse's yes 2026-12-20). Agents pick them (the community-stories
//  skill); the server keeps each 90 days. A neighbour's town-wide post can be one too (friends 24), drawn as the Town
//  feed draws it, among the News by when it was posted.
//

import SwiftUI

/// The stories, read on each visit to the Community tab; a failed read keeps what was there.
@MainActor @Observable
final class CommunityStories {
    /// Nil until the first read lands.
    private(set) var stories: [TownNews]?
    /// The neighbours' posts picked (friends 24), as `get_post` shows them to you, within the stories' 90 days.
    private(set) var posts: [TownPost] = []
    private(set) var failed = false
    @ObservationIgnored private let api = CommunityAPI(.app)

    func read(now: Date = Date()) async {
        do {
            let fresh = try await api.getCommunityStories()
            stories = fresh
            // The read's comment counts, for each story and post whose comments were opened (BP app break-it 52).
            CommentThread.read(news: fresh)
            failed = false
        } catch {
            Log.network("CommunityStories: \(error)")
            failed = true
            return
        }
        // The News shows first; the picked posts join as they land. One read each: an agent picks a few a week (none
        // yet on 2026-12-21).
        await CommunityPosts.shared.read()
        var posts: [TownPost] = []
        for id in CommunityPosts.shared.ids {
            if let post = await api.post(id), post.posted > now.addingTimeInterval(-90 * 86_400) { posts.append(post) }
        }
        CommentThread.read(posts: posts)
        self.posts = posts
    }

    /// News and posts together, newest first; a post its poster just took out leaves at once, and a warning at its end.
    var items: [TownFeedItem]? {
        guard let stories = stories?.filter({ ($0.warning?.ends).map { $0 > .now } ?? true }) else { return nil }
        let picked = posts.filter { CommunityPosts.shared.ids.contains($0.id) }
        return Self.merged(news: stories, posts: picked)
    }

    /// The News in the server's order (newest first), each picked post put in before the first story older than it. A
    /// live warning stays on top, as the server sends it (friends 35).
    static func merged(news: [TownNews], posts: [TownPost]) -> [TownFeedItem] {
        let warnings = news.prefix { $0.warning != nil }
        var items = news.dropFirst(warnings.count).map(TownFeedItem.news)
        for post in posts.sorted(by: { $0.posted > $1.posted }) {
            let at = items.firstIndex { item in
                switch item {
                case .news(let story): (story.published ?? .distantPast) < post.posted
                case .post(let other): other.posted < post.posted
                default: false
                }
            } ?? items.count
            items.insert(.post(post), at: at)
        }
        return warnings.map(TownFeedItem.news) + items
    }
}

/// The neighbours' posts picked as Community stories (friends 24), by id, for each one's "In Community" line wherever a
/// post is drawn. Read once a launch, and again on each visit to the Community tab.
@MainActor @Observable
final class CommunityPosts {
    static let shared = CommunityPosts()
    private(set) var ids: Set<String> = []
    @ObservationIgnored private var asked = false

    /// Until a read lands: a failed one is tried again by the next post drawn.
    func readOnce() async {
        guard !asked else { return }
        asked = true
        asked = await read()
    }

    /// A failed read keeps what was there.
    @discardableResult func read() async -> Bool {
        do {
            ids = try await CommunityAPI(.app).communityPostIDs()
            return true
        } catch {
            Log.network("CommunityPosts: \(error)")
            return false
        }
    }

    /// Take out of Community: the line leaves at once; a refused delete puts it back.
    func takeOut(_ postID: String) async {
        ids.remove(postID)
        do { try await CommunityAPI(.app).takeOutOfCommunity(postID) } catch {
            Log.network("CommunityPosts take out: \(error)")
            ids.insert(postID)
        }
    }
}

struct CommunityStoriesList: View {
    let model: CommunityStories
    @Environment(RealLifeActions.self) private var actions
    @Environment(TownFeed.self) private var feed: TownFeed?

    /// Less what you hid, muted or deleted since the read, as in the Town feed.
    private var items: [TownFeedItem]? {
        model.items?.filter { !(feed?.hides.isHidden($0) ?? false) }
    }

    var body: some View {
        PageRead(kept: items.map { !$0.isEmpty }, failed: model.failed, retry: read,
                 empty: PageNote(title: "No Community stories yet")) {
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
        } content: {
            TownFeedColumn(items: items ?? [], entrance: false)
                // One taken out folds into its Undo line, then away, as in Town.
                .animation(Motion.sheet, value: feed?.hides.undo)
                .animation(Motion.sheet, value: feed?.hides.gone)
                .animation(Motion.sheet, value: feed?.hides.mutedNames)
        }
        // On every visit: the tab stays built and now opens here (BP app friends 30), so a plain task read once.
        .visitTask { await read() }
    }

    func read() async {
        await model.read()
        // Their hearts, every account's and yours, as the read sent them.
        if let stories = model.stories { actions.read(news: stories) }
        actions.read(posts: model.posts)
    }
}
