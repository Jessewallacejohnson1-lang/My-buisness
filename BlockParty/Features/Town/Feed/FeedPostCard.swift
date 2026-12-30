//
//  FeedPostCard.swift
//  Block Party — a neighbour's post in the Town feed (BP app docs/plans/town-feed, ticket 29).
//
//  Facebook's post, picked at post-screen's Check-in 1 (Jesse: "A yes"; mock
//  https://claude.ai/artifact/9M6EyMvnwRZk8d1AGL8vjD, BP app references/post-screen/checkin1.py, card A):
//  their picture, the name line and when, then the words, then the photo edge to edge in its own shape
//  (several swipe sideways as Instagram's do, town-feed 46), then the heart and send, with the feed's
//  own thin line before the next card (Jesse, 2026-12-28: no grey band). The ••• is Report for someone
//  else's post; on your own it is Apple's menu with Edit and Delete (town-feed 44).
//

import SwiftUI

struct FeedPostCard: View {
    /// The post as its list holds it; `post` lays this session's edit over it (town-feed 44).
    private let given: TownPost
    /// Off in the share sheet's picture, which draws the post without its controls.
    var sendable = true
    /// Its comments open as it lands: a comment row on the bell (backlog 38).
    var opensComments = false

    init(post: TownPost, sendable: Bool = true, opensComments: Bool = false) {
        given = post
        self.sendable = sendable
        self.opensComments = opensComments
    }

    @Environment(RealLifeActions.self) private var actions: RealLifeActions?
    @Environment(TownFeed.self) private var feed: TownFeed?
    /// Its photo swipes and place taps (feed-learns 02).
    @Environment(\.feedViews) private var taps
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Where an `@` name or a `#` tag in the words goes (town-feed 60).
    @Environment(\.hostOpener) private var opener
    /// On a neighbour's Profile, Photo glass (BP app backlog 71, pick A): frosted cards with white words, no lift.
    @Environment(\.pageGlass) private var glass
    /// The Profile it's on: a tap on that person's own name there opens nothing.
    @Environment(\.postsOf) private var postsOf
    /// The Community tab, which "In Community" opens (friends 24).
    @Environment(Opener.self) private var shell: Opener?
    /// An Owner's bar has no Friends tab, so there "In Community" opens nothing.
    @Environment(OwnerModel.self) private var owner: OwnerModel?
    /// A link just opened: the tap under it doesn't also fold or open See more.
    @State private var linkTappedAt = Date.distantPast
    @State private var menuPresented = false
    @State private var deleting = false
    @State private var expanded = false
    /// The words as shown and in full, for See more.
    @State private var shownHeight: CGFloat = 0
    @State private var fullHeight: CGFloat = 0
    /// The photo on show of several (town-feed 46).
    @State private var photoPage: Int?
    /// Its comments (backlog 38), read the first time the sheet opens and kept per post, so the pill follows the sheet.
    private var thread: CommentThread? { CommentThread.existing(post.id) }
    @State private var commentsOpen = false
    @State private var openedComments = false
    /// The post card's photos, full screen (post-card 04), and its heart burst.
    @State private var photosOpen = false
    @State private var likeBurst = FeedLikeBurst()
    @Namespace private var zoom

    /// Card A's measurements (checkin1.py `.fb`): 16 pt sides, a 40 pt picture 10 pt from the name, words
    /// 16 on 22 with 10 above and 12 below, the row 14 pt in. A business's News with no photo takes them
    /// too (`TownNewsCard`, post-card 03).
    enum Metric {
        static let side: CGFloat = 16
        static let picture: CGFloat = 40
        static let pictureGap: CGFloat = 10
        static let wordsTop: CGFloat = 10
        static let wordsBottom: CGFloat = 12
        /// The heart's ink lines up with the words above, 16 from the edge (post-card 01).
        static let rowSide: CGFloat = 16
        /// Facebook's See more: past six lines.
        static let lines = 6
        /// On glass, the card with no photo is rounded, 12 pt inside at the top and bottom (the mock's `.list .classic`).
        static let glassPad: CGFloat = 12
    }

    /// Ink on white, white on glass; the grey words white at the glass's share.
    private var ink: Color { glass?.ink ?? Hue.ink }
    private var sub: Color { glass?.subInk ?? Hue.inkSecondary }
    /// The cards' sides: the Town feed's 8, or the Profile's 20 on glass, as its Going and Groups cards.
    private var inset: CGFloat { glass == nil ? TownFeedMetric.cardInset : ProfileMetric.pictureSide }

    private var post: TownPost { feed?.hides.edited(given) ?? given }
    private var mine: Bool {
        #if DEBUG
        // `-town-posts-yours`: Marlene's sample post is yours, for its own menu's frames (friends 24).
        if LaunchFlags.has(.townPostsYours), given.id == "sample-post-1" { return true }
        #endif
        return given.editable(by: AuthStore.shared.userId)
    }
    /// An agent picked it as a Community story (friends 24).
    private var inCommunity: Bool { CommunityPosts.shared.ids.contains(post.id) }

    var body: some View {
        Group {
            if sendable && post.drawsAsPostCard { postCard } else { classic }
        }
        .sheet(isPresented: $commentsOpen) {
            if let thread { FeedCommentSheet(thread: thread) }
        }
        .modifier(FeedCardMenuSheet(isPresented: $menuPresented, post: post))
        .confirmationDialog("Delete post?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Haptics.light()
                Task { await feed?.hides.delete(post) }
            }
        } message: {
            Text("You can't undo this.")
        }
        .task { await CommunityPosts.shared.readOnce() }
        .task {
            guard opensComments, !openedComments else { return }
            openedComments = true
            openComments()
        }
    }

    /// Facebook's post: with no photo, and in the share sheet's picture.
    private var classic: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Metric.side)
            if !post.words.isEmpty {
                words
                    .padding(.horizontal, Metric.side)
                    .padding(.top, Metric.wordsTop)
                    .padding(.bottom, post.photo == nil ? 0 : Metric.wordsBottom)
            }
            // A poll's choices under its question (BP app backlog 95); a poll has no photo.
            if let poll = post.poll {
                PollChoices(post: post.id, given: poll, votes: sendable && actions?.hasAccount == true)
                    .padding(.horizontal, Metric.side)
                    .padding(.top, PollChoices.Metric.top)
                    .padding(.bottom, PollChoices.Metric.bottom)
            }
            // Under the words here, out of the header's button, so a tap and VoiceOver reach it (friends 24).
            if inCommunity && sendable {
                communityLink
                    .font(.sans(13))
                    .padding(.horizontal, Metric.side)
                    .padding(.top, post.words.isEmpty ? Metric.wordsTop : 0)
                    .padding(.bottom, Metric.wordsBottom)
            }
            if post.photos.count > 1 && sendable {
                PostPhotos(urls: post.photos, aspect: post.photoAspect, page: $photoPage, zooms: true,
                           label: post.words.isEmpty ? "Photos from \(post.poster.name)" : "Photos")
                    .padding(.top, post.words.isEmpty ? Metric.wordsTop : 0)
                    // A photo swiped to (feed-learns 02); VoiceOver's pages too. The first is where it starts.
                    .onChange(of: photoPage) { _, page in if (page ?? 0) > 0 { taps?.tapped(post.id, .photo) } }
            } else if let url = post.photo {
                // One photo as it always was; the share's picture takes the first of several.
                photo(url)
                    .padding(.top, post.words.isEmpty ? Metric.wordsTop : 0)
            }
            if sendable, let actions {
                actionRow(actions)
                    .padding(.horizontal, Metric.rowSide)
            }
            if glass == nil {
                // The share's picture stands alone: its room, no line.
                if sendable { FeedLine() } else { Color.clear.frame(height: Metric.wordsBottom) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(GlassCard(glass: glass, pad: Metric.glassPad, side: inset))
    }

    private func openComments() {
        _ = CommentThread.of(post, api: CommunityAPI(.app))
        commentsOpen = true
    }

    // MARK: - The post card (post-card 04)

    /// A neighbour's post with a photo reads as a business's News post (BP app post-card 04; Jesse, 2026-12-15, "Yes to
    /// number 2"): the photo in its own shape (several swipe, with the dots under them), their face and name on its top
    /// right, the ••• white on its top left; under it, on the same rounded card, the Strip (`PostCardMetric`).
    private var postCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A tap opens the photos once the double tap's window has closed; a double tap hearts it instead.
            Button(action: openPhotos) {
                PostPhotos(urls: post.photos, aspect: post.photoAspect, page: $photoPage, counterAt: .bottomTrailing, zooms: true,
                           label: post.words.isEmpty ? "Photos from \(post.poster.name)" : "Photos")
                    .contentShape(Rectangle())
                    .gesture(PhotoDoubleTap { heartFromPhoto(at: $0) })
                    // Inside the button, so a hold that fires keeps the tap from opening the photos too.
                    .modifier(HoldOpensMenu(on: !mine) { menuPresented = true })
            }
                .buttonStyle(FeedCardLinkStyle())
                // On the photos alone: after the overlays, the ••• and the pill said it too.
                .accessibilityHint("Opens the photos")
                .feedCardLikeBurst(likeBurst, reduceMotion: reduceMotion)
                // On their own page it opens nothing: the tap goes to the photo.
                .overlay(alignment: .topTrailing) { posterPill.allowsHitTesting(posterRow?.targetId != postsOf) }
                .overlay(alignment: .topLeading) { photoMenu }
                // The photos alone take the card's top corners: the Strip stays unclipped, so a like's floating
                // hearts can rise past the card's edge (BP app backlog 150).
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: Radius.postCard, topTrailingRadius: Radius.postCard,
                                                  style: .continuous))
                .matchedTransitionSource(id: "photos", in: zoom)
                .onChange(of: photoPage) { _, page in if (page ?? 0) > 0 { taps?.tapped(post.id, .photo) } }
            strip
                .modifier(HoldOpensMenu(on: !mine) { menuPresented = true })
        }
        .background(glass == nil ? Hue.surface : Hue.glassInk.opacity(GlassMetric.card),
                    in: RoundedRectangle(cornerRadius: Radius.postCard, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.postCard, style: .continuous)
                .strokeBorder(glass == nil ? Hue.ink.opacity(PostCardMetric.hairline) : Hue.glassInk.opacity(GlassMetric.cardRim),
                              lineWidth: 0.5)
        }
        // On glass no lift, as the page's other cards.
        .shadow(color: Hue.ink.opacity(glass == nil ? PostCardMetric.shadow : 0), radius: PostCardMetric.shadowBlur / 2,
                y: PostCardMetric.shadowY)
        // A hold opens the same menu as the ••• (the ticket): your own post's Apple menu, Edit and Delete, the card lifting
        // as itself; someone else's sheet, Report in it (`HoldOpensMenu` on the photo and the Strip).
        .modifier(OwnPostHold(mine: mine, own: { ownItems }))
        .padding(.horizontal, inset)
        .fullScreenCover(isPresented: $photosOpen) {
            CoverPhotoViewer(photos: post.photos.map { PlacePicture(url: $0, kind: .photo) }, page: $photoPage,
                             fallbackAspect: CGFloat(post.photoAspect), zooms: true)
                .navigationTransition(.zoom(sourceID: "photos", in: zoom))
        }
        .accessibilityIdentifier("post-card")
    }

    /// The row, their name line and words (two lines and "… more"), then when and who sees it: "2h · Public".
    private var strip: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let actions {
                actionRow(actions)
                    .padding(.top, PostCardMetric.rowTop)
            }
            StripWords(text: stripText, opens: { Date().timeIntervalSince(linkTappedAt) > 0.4 }, color: ink)
                .padding(.top, PostCardMetric.wordsTop)
                .environment(\.openURL, OpenURLAction { url in
                    guard let target = PostWords.target(url, names: post.atNames) else { return .discarded }
                    linkTappedAt = Date()
                    open(target)
                    return .handled
                })
                .accessibilityElement(children: .combine)
                .accessibilityActions {
                    ForEach(links, id: \.self) { target in
                        Button(PostWords.label(target)) { open(target) }
                    }
                }
            whenLine
                .appleFont(12)
                .padding(.top, PostCardMetric.whenTop)
        }
        .padding(.horizontal, PostCardMetric.side)
        .padding(.bottom, PostCardMetric.bottom)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Facebook's name line ("**Marlene** is with **Sam** at **Sal's**."), the names and the Place in semibold, then the words.
    private var stripText: Text {
        var line = Text("")
        var rest = Substring(post.line)
        let bolds = boldNames
        while let r = bolds.compactMap({ rest.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound }) {
            line = Text("\(line)\(String(rest[..<r.lowerBound]))\(Text(String(rest[r])).fontWeight(.semibold))")
            rest = rest[r.upperBound...]
        }
        line = Text("\(line)\(String(rest))")
        guard !post.words.isEmpty else { return line }
        return Text("\(line) \(Text(PostWords.attributed(post.words, names: post.atNames)))")
    }

    /// Their name on the photo's credit pill and their face beside it, as a business's News post card has its place's
    /// (post-card 02); a tap opens their page (or the Place's, for a post as a Place).
    private var posterPill: some View {
        Button(action: openPoster) {
            HStack(spacing: HostMarkDisc.gap) {
                PhotoCredit(names: [post.poster.name], spoken: false)
                    .padding(-PhotoCredit.edgeInset)
                Avatar(post.posterPhoto, size: HostMarkDisc.side)
                    .overlay(Circle().strokeBorder(Hue.surface, lineWidth: HostMarkDisc.ring))
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
            }
            .frame(minHeight: PhotoChip.height)
            .padding(PhotoChip.inset)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        // A long name cuts short of the ••• on the left.
        .padding(.leading, PostCardMetric.side + 44)
        .accessibilityLabel(post.poster.name)
        .accessibilityHint("Opens their page")
    }

    /// Whose page the pill opens: the Place's for a post as a Place, else the neighbour's own.
    private var posterRow: FollowRow? {
        if let host = post.host { return host }
        return FollowRow(targetType: .profile, targetId: post.poster.id, name: post.poster.name, kind: nil,
                         picture: nil, pictureKind: nil)
    }

    private func openPoster() {
        guard let row = posterRow, row.targetId != postsOf, let opener, opener.opens(row) else { return }
        opener.open(row)
    }

    /// The ••• white on the photo's top left (44 pt to the finger): Report stays one tap away (App Review).
    @ViewBuilder private var photoMenu: some View {
        Group {
            if mine {
                Menu {
                    ownItems
                } label: {
                    FeedCardMenuGlyph(color: .white)
                }
                .menuStyle(.button)
                .buttonStyle(MenuPressStyle())
                .accessibilityLabel("More options")
            } else {
                FeedCardMenuButton(color: .white) { menuPresented = true }
            }
        }
        // Two shadows, so it holds its edge on a pale sky.
        .shadow(color: .black.opacity(0.45), radius: 2, y: 0.5)
        .shadow(color: .black.opacity(0.3), radius: 6, y: 1)
        .padding(.leading, PostCardMetric.side - 4)
        .padding(.top, PhotoChip.inset - (MeetupPillStyle.minTarget - PhotoChip.height) / 2)
    }

    @ViewBuilder private var ownItems: some View {
        // A poll's question stays as its votes answered it (BP app backlog 95): no Edit, the database's rule too.
        if let feed, post.poll == nil {
            Button(PostEditCopy.edit, systemImage: "pencil") { feed.hides.editing = post }
        }
        // Between Edit and Delete, with the C2 picture (friends 24): no confirm, it removes nothing of theirs.
        if inCommunity {
            Button {
                Haptics.light()
                Task { await CommunityPosts.shared.takeOut(post.id) }
            } label: {
                Label { Text("Take out of Community") } icon: { Image(.tabCommunity) }
            }
        }
        Button(PostEditCopy.delete, systemImage: "trash", role: .destructive) { deleting = true }
    }


    private func openPhotos() {
        taps?.tapped(post.id, .photo)
        photosOpen = true
    }

    /// The photo's double tap: hearts, never un-hearts, with the heart burst where it landed; signed out, nothing.
    private func heartFromPhoto(at point: CGPoint) {
        guard let actions, actions.canAct else { return }
        if !actions.heart(post).isHearted { actions.toggleHeart(post) }
        likeBurst.fire(at: point)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Metric.pictureGap) {
            // A Place's post (BP app business-accounts 09): its logo and name open the Place's page, as a card's Host mark
            // does, with the same squish under the finger.
            Button {
                guard let host = post.host, let opener, opener.opens(host) else { return }
                opener.open(host)
            } label: {
            HStack(spacing: Metric.pictureGap) {
                Avatar(post.posterPhoto, size: Metric.picture)
                VStack(alignment: .leading, spacing: 0) {
                    Text(nameLine)
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subLine)
                        .font(.sans(13))
                        .foregroundStyle(sub)
                        .lineLimit(1)
                }
            }
            .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .allowsHitTesting(post.host != nil)
            .accessibilityElement(children: .combine)
            .accessibilityRemoveTraits(post.host == nil ? .isButton : [])
            Spacer(minLength: 0)
            if sendable && mine {
                // Your own post (town-feed 44; Jesse at Check-in 1: "i agree"): Apple's menu from the •••, Edit and then
                // Delete in red, which asks first in Apple's dialog (the `isPresented` form 26.5 has).
                Menu {
                    ownItems
                } label: {
                    FeedCardMenuGlyph(color: ink)
                }
                // The •••'s own press, as every other ••• has (taste.md, press): Apple's menu takes the button's style.
                .menuStyle(.button)
                .buttonStyle(MenuPressStyle())
                .accessibilityLabel("More options")
            } else if sendable {
                FeedCardMenuButton(color: ink) { menuPresented = true }
            }
        }
    }

    /// "**Jesse** is with **Sam Lee** at **Sal's**.": the names and the Place in semibold, as Facebook's.
    private var nameLine: AttributedString {
        var line = AttributedString(post.line)
        line.font = .sans(15)
        for bold in boldNames {
            if let range = line.range(of: bold) { line[range].font = .sansSemibold(15) }
        }
        return line
    }

    /// The poster, the friends they're with and the Place, as the name line says them.
    private var boldNames: [String] {
        let tagged = post.tagged.count > 2 ? [post.tagged[0].name, "\(post.tagged.count - 1) others"] : post.tagged.map(\.name)
        return ([post.poster.name] + tagged + [post.place ?? ""]).filter { !$0.isEmpty }
    }

    /// When and who sees it; picked as a Community story, then " · ", the C2 picture and "In Community" in semibold ink,
    /// which opens the Community tab (friends 24, mock `references/community-tab/in-community.html`). Everyone sees it.
    private var whenLine: some View {
        HStack(spacing: PostCardMetric.communityGap) {
            Text(inCommunity ? subLine + " ·" : subLine)
                .foregroundStyle(sub)
            if inCommunity { communityLink }
        }
        .lineLimit(1)
    }

    /// The C2 picture and "In Community" in semibold ink; a tap opens the Community tab.
    private var communityLink: some View {
        Button { shell?.open(.friendsTab(.community)) } label: {
            HStack(spacing: PostCardMetric.communityGap) {
                Image(.tabCommunity)
                    .resizable()
                    .frame(width: PostCardMetric.communityPicture.width, height: PostCardMetric.communityPicture.height)
                Text("In Community")
                    .fontWeight(.semibold)
                    .foregroundStyle(ink)
            }
            // A 44 pt reach that grows down and sideways, clear of the words' last line just above.
            .padding(PostCardMetric.communityReach)
            .contentShape(Rectangle())
            .padding(-PostCardMetric.communityReach)
        }
        .buttonStyle(.press(.dim))
        .disabled(!sendable || owner?.business == true)
        .accessibilityHint("Opens Community stories")
    }

    /// "2h · Public", or "· Friends" when only friends see it.
    private var subLine: String {
        DateHelpers.ago(post.posted) + " · " + (post.friendsOnly ? NewPostCopy.friends : NewPostCopy.everyone)
    }

    // MARK: - Words and photo

    /// Facebook's words: past six lines they fold, with See more under them to open. An `@` name or a `#` tag in
    /// them is a link in Instagram's blue (town-feed 60).
    private var words: some View {
        let folds = !expanded && !dynamicTypeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: 2) {
            wordsText
                .lineLimit(folds ? Metric.lines : nil)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shownHeight = $0 }
                // The whole of it, measured unseen, says whether the fold hides any.
                .background(alignment: .top) {
                    wordsText.hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
                }
            if folds && fullHeight > shownHeight + 1 {
                Button { withAnimation(reduceMotion ? nil : Motion.snappy) { expanded = true } } label: {
                    Text("See more")
                        .font(.sansSemibold(16))
                        .foregroundStyle(sub)
                }
                .buttonStyle(.press(.dim))
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            guard Date().timeIntervalSince(linkTappedAt) > 0.4 else { return }
            withAnimation(reduceMotion ? nil : Motion.snappy) { expanded.toggle() }
        }
        .environment(\.openURL, OpenURLAction { url in
            guard let target = PostWords.target(url, names: post.atNames) else { return .discarded }
            linkTappedAt = Date()
            open(target)
            return .handled
        })
        .accessibilityElement(children: .combine)
        // Each link, for VoiceOver: the words read as one, so a double tap can't reach them.
        .accessibilityActions {
            ForEach(links, id: \.self) { target in
                Button(PostWords.label(target)) { open(target) }
            }
        }
    }

    /// The words' links, each target once.
    private var links: [PostWords.Target] { PostWords.targets(post.words, names: post.atNames) }

    private var wordsText: some View {
        Text(PostWords.attributed(post.words, names: post.atNames))
            .font(.sans(16))
            .lineSpacing(3)
            .foregroundStyle(ink)
            .tint(link)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Instagram's link blue, or the mock's pale blue on glass.
    private var link: Color { glass == nil ? Hue.link : Hue.glassLink }

    /// A friend's page, a place's page, or the tag's own page.
    /// No haptic: opening a page isn't a commit (taste.md, haptics).
    private func open(_ target: PostWords.Target) {
        guard let opener, opener.openWords(target) else { return }
        if case .name(let name) = target, name.kind == .place { taps?.tapped(post.id, .place) }
    }

    /// Edge to edge in its own shape (4:5 to 1.91:1), known before it loads.
    private func photo(_ url: URL) -> some View {
        FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
            .settlesAtLaunch()
            .aspectRatio(CGFloat(post.photoAspect), contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipped()
            // Two fingers lift it where it sits (BP app photo-zoom).
            .pinchToZoom(slot: Hue.paper)
            .accessibilityLabel(post.words.isEmpty ? "Photo from \(post.poster.name)" : "Photo")
    }

    // MARK: - Heart, comments and send

    private func actionRow(_ actions: RealLifeActions) -> some View {
        FeedEventCardActionRow(
            kind: .posting,
            commentCount: thread?.count ?? post.comments,
            showsHeart: actions.canAct,
            heartFailures: actions.heartFailureCount(post.id),
            state: Binding {
                let heart = actions.heart(post)
                return FeedCardActionState(likeCount: heart.count, isLiked: heart.isHearted)
            } set: { new in
                if new.isLiked != actions.heart(post).isHearted { actions.toggleHeart(post) }
            },
            reduceMotion: reduceMotion,
            autoplayStep: 0,
            onLike: nil,
            onComment: openComments,
            onShare: share
        )
    }

    private func share() {
        ShareCenter.shared.present(.post(words: post.words, name: post.poster.name, photo: post.photo,
                                         face: post.posterPhoto, choices: post.poll?.choices ?? [],
                                         sends: .init(id: post.id, friendsOnly: post.friendsOnly, mine: mine)))
    }
}

/// A post's photos (BP app town-feed 46; Jesse at Check-in 1, 2026-11-14: "yes" to Instagram's several-photo post,
/// `references/several-photos/`): one alone fills the post's shape as a single photo always has; several swipe sideways
/// in the Event page's pager, each in the first one's shape and filled around where the eye goes, with the Event
/// page's counter in Instagram's spot, 14 pt in from the top right, and Instagram's dots under them, ink on paper,
/// centred 15 pt under the photo in a 20 pt row (SPEC.md). New post shows its picks through it too, from their files,
/// so what you pick is what neighbours see.
struct PostPhotos: View {
    let urls: [URL]
    /// The first photo's shape, width over height.
    let aspect: Double
    @Binding var page: Int?
    /// The "2/4" pill: Instagram's top right on a post; New post's at the bottom right, its trash in the top corner
    /// (Jesse at Check-in 2, 2026-11-14: "i agree").
    var counter = true
    var counterAt: Alignment = .topTrailing
    /// Two fingers lift it where it sits (BP app photo-zoom), as a post's one photo does.
    var zooms = false
    var label = "Photos"
    /// A finger rests on it: it shades, where a tap does more than open it (New post's Adjust).
    var held = false

    @State private var shown: Set<URL> = []
    /// On glass the dots are white, as over a photo.
    @Environment(\.pageGlass) private var glass
    /// Two fingers have lifted the photo: its counter steps aside till it lands.
    @State private var lifted = false
    /// A photo that can't load leaves the set rather than holding a grey page.
    @State private var failed: Set<URL> = []

    private enum Metric {
        static let counterInset: CGFloat = 14
        static let dotsCentre: CGFloat = 15
        static let dotsRow: CGFloat = 20
    }

    var body: some View {
        let urls = self.urls.filter { !failed.contains($0) }
        let on = min(page ?? 0, max(urls.count - 1, 0))
        VStack(spacing: 0) {
            pager(urls, on: on)
                .aspectRatio(CGFloat(aspect), contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay {
                    Color.black.opacity(held ? FeedMotion.pressDim : 0)
                        .animation(.easeOut(duration: Press.inSeconds), value: held)
                        .allowsHitTesting(false)
                }
                .overlay(alignment: counterAt) {
                    if counter && urls.count > 1 {
                        PhotoCounter(text: "\(on + 1)/\(urls.count)")
                            .padding(Metric.counterInset)
                            .stepsAside(lifted)
                    }
                }
                .modifier(Zooms(on: zooms, lifted: $lifted))
            if urls.count > 1 {
                EventPageDots(count: urls.count, page: CGFloat(on), onPaper: glass == nil)
                    .padding(.top, Metric.dotsCentre - EventPageDots.side / 2)
                    .frame(maxWidth: .infinity, minHeight: Metric.dotsRow, alignment: .top)
            }
        }
        .animation(Motion.smooth, value: urls)
    }

    @ViewBuilder private func pager(_ urls: [URL], on: Int) -> some View {
        if urls.count > 1 {
            PhotoPager(urls: urls, page: $page, shown: $shown, value: "\(on + 1) of \(urls.count)",
                       onFailure: { failed.insert($0) }, skeleton: false, loadingFill: Hue.fill)
                .accessibilityLabel(label)
        } else if let url = urls.first {
            FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
                .settlesAtLaunch()
                .clipped()
                .accessibilityLabel(label == "Photos" ? "Photo" : label)
        } else {
            Hue.fill
        }
    }

    private struct Zooms: ViewModifier {
        let on: Bool
        let lifted: Binding<Bool>
        func body(content: Content) -> some View {
            if on { content.pinchToZoom(slot: Hue.paper, lifted: lifted) } else { content }
        }
    }
}

/// The thin line under a post with no photo: a small card's own, from the words to the screen's edge. It took the place of
/// Facebook's 8 pt grey band, which read as dark empty space between cards (Jesse, 2026-12-28).
struct FeedLine: View {
    var body: some View {
        Rectangle()
            .fill(Hue.hairline)
            .frame(height: SmallCardMetric.divider)
            .padding(.leading, FeedPostCard.Metric.side)
            .accessibilityHidden(true)
    }
}

/// A post with no photo on glass (BP app backlog 71, pick A): a rounded frosted card, as the page's Going and Groups
/// cards, 12 pt inside at the top and bottom; on white, Facebook's edge-to-edge post, as it is.
private struct GlassCard: ViewModifier {
    let glass: PageGlass?
    let pad: CGFloat
    let side: CGFloat

    func body(content: Content) -> some View {
        if glass != nil {
            let shape = RoundedRectangle(cornerRadius: Radius.postCard, style: .continuous)
            content
                .padding(.vertical, pad)
                .background(Hue.glassInk.opacity(GlassMetric.card), in: shape)
                .clipShape(shape)
                .overlay { shape.strokeBorder(Hue.glassInk.opacity(GlassMetric.cardRim), lineWidth: 0.5) }
                .padding(.horizontal, side)
        } else {
            content
        }
    }
}

/// Your own held post card (post-card 04): Apple's menu with its •••'s Edit and Delete.
private struct OwnPostHold<Own: View>: ViewModifier {
    let mine: Bool
    @ViewBuilder let own: () -> Own

    func body(content: Content) -> some View {
        if mine {
            // It lifts in its own round corners.
            content
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: Radius.postCard, style: .continuous))
                .contextMenu { own() }
        } else {
            content
        }
    }
}

/// Someone else's held post card (post-card 04) opens its ••• sheet. A UIKit long press, which fails as soon as the finger
/// moves, so it never holds up the feed's scroll (`FeedMotion`); inside a button, the button waits for it to fail.
private struct HoldOpensMenu: ViewModifier {
    let on: Bool
    let open: () -> Void

    func body(content: Content) -> some View {
        if on { content.gesture(LongPress { Haptics.light(); open() }) } else { content }
    }

    private struct LongPress: UIGestureRecognizerRepresentable {
        let onPress: () -> Void

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            UILongPressGestureRecognizer()
        }

        func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
            if recognizer.state == .began { onPress() }
        }
    }
}
