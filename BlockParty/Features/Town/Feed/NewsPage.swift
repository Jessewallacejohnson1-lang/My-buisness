//
//  NewsPage.swift
//  Block Party — a News on its own page, with its post's own words (BP app docs/plans/town-feed, ticket 65).
//
//  Jesse, 2026-11-13: "copy their description and be able to click card and read more", then "i agree" to the mock
//  (https://claude.ai/artifact/V8D2dU5Pmqhx2XHzBmDUSs, BP app references/news-page/): a tap on a News card whose post
//  is the place's own opens this page, our post page's look (`PostPage`, Facebook's post): the place's logo and name,
//  "27m · Facebook", every word they posted, their photo edge to edge, the heart and send, then "View on Facebook". The
//  logo and name open the place's page. A News with no words of its own still opens its post (`TownNewsCard.open`).
//
//  A Newsroom's story on its own website has the page too (BP app news 07; Jesse, 2026-12-31: "grow into the news card …
//  not taking them to the link"; mock `references/news-card-grows/`, Nextdoor's story page): the headline, what happened
//  in a few sentences of Block Party's own (`board_items.summary`), a Read article button to the site, then its photo
//  and the row. With no summary, the card's short line stands in for it.
//

import SwiftUI

/// A News's post's own words, as the place wrote them (`board_items.post_words`), and its place's `places.id`.
nonisolated struct NewsCaption: Hashable, Sendable {
    let text: String
    let placeID: String?
    /// Block Party's own summary of a website's story (`board_items.summary`, news 07); nil for a post.
    let summary: String?
    /// The words with their web addresses as links (BP app post-card 13), found once as they're read: finding them takes
    /// about 0.6 ms, too long for each time a card draws.
    let linked: AttributedString

    init(text: String, placeID: String?, summary: String? = nil) {
        self.text = text
        self.placeID = placeID
        self.summary = summary
        linked = PostWords.web(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// The News words the app has read (town-feed 65). A card asks as it comes on screen, and every card asking within
/// `gather` goes in one read, so a feed's News cost one request, not one each. Only an answer is kept: a read that fails
/// is asked again the next time a card asks.
@MainActor @Observable
final class NewsPostWords {
    static let shared = NewsPostWords { try await CommunityAPI(.app).getNewsWords($0) }

    /// Each read News with words of its own, by id.
    private(set) var words: [String: NewsCaption] = [:]
    /// Each read News with none: its card opens its post.
    private(set) var none: Set<String> = []
    /// Each read News's place id, words or none: its card's logo and name open the place (BP app news-card-deals).
    private(set) var places: [String: String] = [:]
    /// Each read website story's summary (news 07).
    private(set) var summaries: [String: String] = [:]
    /// A read is on its way.
    private(set) var reading = false
    @ObservationIgnored private var waiting: Set<String> = []
    @ObservationIgnored private let load: ([String]) async throws -> [String: NewsCaption]
    /// How long a read waits for the other cards coming on screen with this one.
    @ObservationIgnored var gather: Duration = .milliseconds(80)

    init(load: @escaping ([String]) async throws -> [String: NewsCaption]) {
        self.load = load
    }

    /// Its words, asking for them now when they aren't read and waiting up to `wait` for the answer: a card tapped or
    /// a hello pill opened before its read landed, or after one failed, still finds its page. A second at most.
    func caption(_ id: String, wait: Duration = .seconds(1)) async -> NewsCaption? {
        want(id)
        let end = ContinuousClock.now + wait
        // ponytail: looks every 30 ms; a continuation per id if a tap ever needs the answer sooner.
        while words[id] == nil, !none.contains(id), ContinuousClock.now < end {
            try? await Task.sleep(for: .milliseconds(30))
        }
        return words[id]
    }

    func want(_ id: String) {
        guard words[id] == nil, !none.contains(id), waiting.insert(id).inserted, !reading else { return }
        reading = true
        Task { await read() }
    }

    private func read() async {
        while !waiting.isEmpty {
            try? await Task.sleep(for: gather)
            let ids = waiting
            if let got = try? await load(ids.sorted()) {
                let said = got.filter { !$0.value.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                words.merge(said) { $1 }
                places.merge(got.compactMapValues(\.placeID)) { $1 }
                summaries.merge(got.compactMapValues(\.summary)) { $1 }
                none.formUnion(ids.subtracting(said.keys))
            }
            waiting.subtract(ids)
        }
        reading = false
    }
}

/// A News pushed onto the shell's stack.
struct NewsRoute: Hashable {
    let news: TownNews
    /// Its comments open over it as it lands: an @ of you in one, from the bell (BP app news 03).
    var comments = false
}

extension TownNews {
    /// Its place's page, once its words are read with the place's id; the News page's header and a no-photo post's
    /// (post-card 03) open it.
    @MainActor var placeRow: FollowRow? {
        NewsPostWords.shared.places[id].map {
            FollowRow(targetType: .place, targetId: $0, name: place, kind: nil, picture: picture?.url.absoluteString,
                      pictureKind: picture?.kind == .logo ? "logo" : nil)
        }
    }

    /// Where its post was made, for the page's line and its last row; nil for a website story.
    var via: String? { LinkSite(post)?.app?.word }

    /// A Newsroom's story on its own website: a tap opens its page in the app, its summary and a Read article button,
    /// never the site at once (BP app news 07; Jesse, 2026-12-31: "grow into the news card … not taking them to the link").
    var opensStoryPage: Bool { newsroom && via == nil }
}

struct NewsPage: View {
    let news: TownNews
    /// Its comments open over it as it lands (a comment row on the bell, BP app news 03).
    var comments = false

    /// Our post page's measurements (`FeedPostCard`, card A): 16 pt sides, a 40 pt mark 10 pt from the name, words
    /// 16 on 22 with 10 above and 12 below, the row 14 pt in.
    private enum Metric {
        static let side: CGFloat = 16
        static let mark: CGFloat = 40
        static let markGap: CGFloat = 10
        static let wordsTop: CGFloat = 10
        static let wordsBottom: CGFloat = 12
        /// The heart's ink lines up with the words above, 16 from the edge (post-card 01).
        static let rowSide: CGFloat = 16
        static let row: CGFloat = 44
        /// A website story's (news 07's mock): the headline 12 under the header, the summary 8 under it, the button and
        /// the photo 16 under what's above each.
        static let headlineTop: CGFloat = 12
        static let summaryTop: CGFloat = 8
        static let storyGap: CGFloat = 16
    }

    @Environment(RealLifeActions.self) private var actions
    /// Its open and taps go up with the Town feed's views (feed-learns 02).
    @Environment(\.feedViews) private var taps
    @Environment(\.hostOpener) private var opener
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The picture on show, when its post has several.
    @State private var photoPage: Int?
    @State private var commentsOpen = false
    @State private var openedComments = false
    /// Its post opens one at a time, as from its card: two fast taps could raise the browser twice.
    @State private var tap = NewsTap()
    private var store: NewsPostWords { .shared }

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.horizontal, Metric.side)
                    if news.opensStoryPage { story } else { postWords }
                    if let photo = news.photoSource, let url = photo.url {
                        // Every picture of its post, swiped as a neighbour's post's (town-feed 77); one alone as before.
                        // Two fingers lift it where it sits (BP app photo-zoom).
                        let urls = news.photos.isEmpty ? [url] : news.photos
                        PostPhotos(urls: urls, aspect: photo.cardAspect, page: $photoPage, zooms: true,
                                   label: urls.count > 1 ? "Photos from \(news.place)" : "Photo from \(news.place)")
                            .onChange(of: photoPage) { _, page in if (page ?? 0) > 0 { tapped(.photo) } }
                    }
                    actionRow(actions)
                        .padding(.horizontal, Metric.rowSide)
                    if let via = news.via {
                        Button(action: openPost) {
                            Text("View on \(via)")
                                .font(.sansSemibold(15))
                                .foregroundStyle(Hue.inkSecondary)
                                .frame(maxWidth: .infinity, minHeight: Metric.row, alignment: .leading)
                                .padding(.horizontal, Metric.side)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(.dim))
                    }
                }
                .padding(.top, PageMetric.bar + 8)
                .padding(.bottom, 24)
                // A summary read after the page opened (the hello pill, a slow network) takes its room smoothly.
                .animation(reduceMotion ? nil : Motion.smooth, value: store.summaries[news.id])
            }
            FriendsTitleBar(title: "News", titleUnder: true).accessibilitySortPriority(1)
        }
        .toolbar(.hidden, for: .navigationBar)
        // Only while it's open does a heart the server turns back shake here, as on its card.
        .onAppear {
            actions.cardOpened(news.id)
            tapped(.open)
            // From the hello pill or a shared link, no card asked for its summary yet.
            if news.opensStoryPage { store.want(news.id) }
        }
        .onDisappear { actions.cardClosed(news.id) }
        .sheet(isPresented: $commentsOpen) {
            if let thread = CommentThread.existing(news.id) { FeedCommentSheet(thread: thread) }
        }
        .task {
            guard comments, !openedComments else { return }
            openedComments = true
            openComments()
        }
    }

    /// The post's own words, as its place wrote them.
    private var postWords: some View {
        Text(words)
            .font(.sans(16))
            .lineSpacing(3)
            .foregroundStyle(Hue.ink)
            .tint(Hue.link)
            // A web address in them (post-card 13): the shell opens it, as any website.
            .environment(\.openURL, OpenURLAction { url in
                tapped(.link)
                openURL(url)
                return .handled
            })
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metric.side)
            .padding(.top, Metric.wordsTop)
            .padding(.bottom, Metric.wordsBottom)
    }

    /// A website's story: the headline, what happened, and the button to the site.
    private var story: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(news.headline)
                .font(.sansSemibold(22))
                .foregroundStyle(Hue.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Metric.headlineTop)
            if let summary = store.summaries[news.id] ?? news.facts {
                Text(summary)
                    .font(.sans(16))
                    .lineSpacing(3)
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Metric.summaryTop)
            }
            Button(action: openPost) {
                Text("Read article")
                    .font(.displaySemi(16))
                    .foregroundStyle(Hue.paper)
                    .frame(maxWidth: .infinity, minHeight: Metric.row)
                    .background(Hue.ink, in: Capsule())
            }
            .buttonStyle(.press(.squish))
            .accessibilityHint(news.place.isEmpty ? "Opens the website" : "Opens \(news.place)'s website")
            .padding(.top, Metric.storyGap)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metric.side)
        .padding(.bottom, news.photo == nil ? 0 : Metric.storyGap)
    }

    private func openComments() {
        _ = CommentThread.of(news, api: CommunityAPI(.app))
        commentsOpen = true
    }

    /// An open or a tap here, for the Feed to learn from (feed-learns 02).
    private func tapped(_ kind: FeedAction.Kind) {
        taps?.tapped(news.id, kind, news: true)
    }

    /// The post's own words; while they aren't read, the card's own, so the page is never empty.
    private var words: AttributedString {
        store.words[news.id]?.linked ?? AttributedString([news.headline, news.facts].compactMap { $0 }.joined(separator: "\n"))
    }

    /// Its place's logo (else its first letter), its name, and when · where it was posted. Opens the place's page
    /// when Search can, as a card's mark does.
    private var header: some View {
        let mark = HStack(spacing: Metric.markGap) {
            HostMarkDisc(picture: news.picture, name: news.place, size: Metric.mark)
            VStack(alignment: .leading, spacing: 0) {
                Text(news.place)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subLine)
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: Metric.row)
        .accessibilityElement(children: .combine)
        return Group {
            if let row = placeRow, opener?.opens(row) == true {
                Button {
                    tapped(.place)
                    opener?.open(row)
                } label: { mark.contentShape(Rectangle()) }
                    .buttonStyle(.press(.dim))
                    .accessibilityHint("Opens \(news.place)")
            } else {
                mark
            }
        }
    }

    /// "27m · Facebook": how long ago Block Party found it, and where it was posted; a website story's says what its card
    /// does, "News · 2h" or "Sartell · 2d".
    private var subLine: String {
        news.opensStoryPage ? news.when() : [news.published.map { DateHelpers.ago($0) }, news.via].compactMap { $0 }.joined(separator: " · ")
    }

    private var placeRow: FollowRow? { news.placeRow }

    /// A post's row: the heart, the comment pill (BP app news 03) and the bare share.
    private func actionRow(_ actions: RealLifeActions) -> some View {
        FeedEventCardActionRow(
            kind: .posting,
            commentCount: CommentThread.existing(news.id)?.count ?? news.comments,
            showsHeart: actions.canAct,
            heartFailures: actions.newsHeartFailureCount(news.id),
            state: Binding {
                let heart = actions.heart(news)
                return FeedCardActionState(likeCount: heart.count, isLiked: heart.isHearted)
            } set: { new in
                if new.isLiked != actions.heart(news).isHearted { actions.toggleHeart(news) }
            },
            reduceMotion: reduceMotion,
            autoplayStep: 0,
            onLike: nil,
            onComment: openComments,
            onShare: { TownNewsCard.share(news) }
        )
    }

    /// The post in its own app when it's on the phone, else Apple's in-app browser, as the card opened it before.
    private func openPost() {
        let post = news.post
        tap.post {
            tapped(.link)
            if await !UIApplication.shared.open(post, options: [.universalLinksOnly: true]) {
                InAppBrowser.open(post)
            }
        }
    }
}
