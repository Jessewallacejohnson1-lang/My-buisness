//
//  PostRows.swift
//  Block Party — a list of posts as the Town feed draws them, with their read (BP app backlog 71): a #tag's page
//  (`TagPage`), your Profile's Posts tab, the Posts on a neighbour's Profile (`ProfilePage`) and a post alone on its
//  own page (`PostPage`). What you hide, delete or edit here changes as it does in Town (`TownFeed.hides`).
//

import SwiftUI

/// A list's read: nil until it first answers; a failed read keeps what it had and says so.
@MainActor @Observable
final class PostsRead {
    private(set) var posts: [TownPost]?
    private(set) var failed = false
    /// Whose posts: a Profile's person, nil for a tag's.
    let person: String?
    private let read: () async throws -> [TownPost]

    init(of person: String? = nil, _ read: @escaping () async throws -> [TownPost]) {
        self.person = person
        self.read = read
    }

    func load() async {
        do {
            let fresh = try await read()
            // A Profile's read and a #tag's each send every post's comment count (BP app break-it 29, 24).
            CommentThread.read(posts: fresh)
            posts = fresh
            failed = false
        } catch {
            // A page left mid-read cancels it: nothing failed.
            if !Task.isCancelled { failed = true }
        }
    }

    /// The posts, less any you took out or deleted since the read (a post's menu has no Mute).
    func shown(_ feed: TownFeed?) -> [TownPost] {
        (posts ?? []).filter { !(feed?.hides.isHidden($0) ?? false) }
    }

    /// What the page shows: its posts, nothing while it reads, Couldn't load, or its empty note once the read
    /// answered with none to show (BP app break-it 61).
    func show(_ feed: TownFeed?) -> ReadShow {
        ReadShow.of(kept: posts.map { _ in !shown(feed).isEmpty }, failed: failed)
    }
}

extension EnvironmentValues {
    /// The person whose Profile the posts are on: a tap on their own name there opens nothing (it would push the
    /// same page again).
    @Entry var postsOf: String? = nil
}

/// The posts, each the Town feed's card; one taken out folds into the feed's Undo line, then away.
struct PostRows: View {
    let posts: [TownPost]
    var spacing = TownFeedMetric.cardGap
    /// A post alone on its page opens its comments as it lands (`PostPage`).
    var opensComments = false
    @Environment(TownFeed.self) private var feed: TownFeed?

    var body: some View {
        LazyVStack(spacing: spacing) {
            ForEach(posts, id: \.id) { post in
                if let feed, let hide = feed.hides.undo, hide.id == post.id {
                    FeedUndoLine(hide: hide, feed: feed)
                } else {
                    FeedPostCard(post: post, opensComments: opensComments)
                }
            }
        }
        .animation(Motion.sheet, value: feed?.hides.undo)
        .animation(Motion.sheet, value: feed?.hides.gone)
    }
}
