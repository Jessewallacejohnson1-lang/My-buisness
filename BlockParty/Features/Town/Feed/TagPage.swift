//
//  TagPage.swift
//  Block Party — a #tag's own page (BP app docs/plans/town-feed, ticket 63).
//
//  Jesse, 2026-11-14: "yes, I agree to all" to the mock (https://claude.ai/artifact/MbsdhHE9YETGJhs9s2LhZ3, BP app
//  references/tag-page/): a tap on a #tag in a post pushes this page, the tag as its title over every post that carries
//  it, newest first, at any age, as the Town feed shows a post (A on the mock, over Instagram's grid: many posts are
//  words alone). No count. Back and the edge swipe return to the post. Who sees which post is the Town feed's rule
//  (`get_tag_posts`); what you hide, delete or edit here changes as it does in Town (`TownFeed.hides`).
//
//  A post is also on the page when a shown comment on it carries the tag (BP app break-it 53; Jesse, 2026-12-27, "Yes
//  to all": the page "also shows the post that has the comment"), so a tag tapped in a comment always lands on its post.
//

import SwiftUI

/// The tag tapped, as it was written in the post ("JoeTownNights").
struct TagRoute: Hashable {
    let tag: String
}

struct TagPage: View {
    let tag: String
    @Environment(TownFeed.self) private var feed
    @State private var posts: PostsRead

    init(tag: String) {
        self.tag = tag
        _posts = State(initialValue: PostsRead { try await CommunityAPI(.app).tagPosts(tag) })
    }

    var body: some View {
        let shown = posts.shown(feed)
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                PostRows(posts: shown)
                    .padding(.top, PageMetric.bar + 8)
            }
            // Pull to read again; also the way to retry a failed read.
            .refreshable { await posts.load() }
            // Drawn last so it sits over the posts, read first so Back comes first.
            FriendsTitleBar(title: "#" + tag, titleUnder: true).accessibilitySortPriority(1)
        }
        // A read that failed with nothing to show: Couldn't load, in the middle. Nothing while it reads (no spinner on
        // content). An answer with nothing (a tag in a News's comment, its last post gone): the empty note, with no
        // pill, since there is nothing to try again (BP app break-it 61; Jesse, 2026-12-28, "yes").
        .overlay {
            switch posts.show(feed) {
            case .failed: PageNote.failed { await posts.load() }
            case .empty: PageNote(title: "No posts yet", line: "Posts with this tag show here.")
            case .loading, .shown: EmptyView()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { if posts.posts == nil { await posts.load() } }
    }
}
