//
//  TownNewsCard.swift
//  Block Party — town news in the Town feed (BP app docs/plans/town-feed, ticket 35).
//
//  A Town card that says News, the short white card (BP app references/no-photo-cards): the place's
//  logo on the left, else its first letter with its name starting the facts; the headline, "News · 2d"
//  under it in plain words, and the facts beside them. Nothing under it: held, it opens a Town card's menu (`TownCardHold`,
//  inside-cards 24), Share, then Not interested and Mute its place (news-menu), no Report. The heart in its bottom right
//  corner, signed in only (inside-cards 22). Never its place's cover (Jesse, 2026-11-04, BP app town-feed 40); its post's
//  own photo, when the photo step kept one, puts it on the Town photo card with that card's grey glass heart (Jesse,
//  2026-11-08, town-feed 53). A tap opens its News page when its post is the place's own and its words are read
//  (`NewsPage`, town-feed 65); else the post in Instagram or Facebook when that app is on the phone, else in Apple's
//  in-app browser. It holds still under a finger, as an event card does (BP app
//  town-feed 86).
//
//  In the Town feed itself it is Nextdoor's local news card (BP app news 02, round 3 of
//  `references/news-small-big/`): a white card, the place's logo, name and "News · 2d", the
//  headline, then its post's own photo edge to edge with the place's name on it (large), else its short line
//  (small); under them a post's heart and comment pills and share (comments: news 03). Liked keeps the photo or
//  white card. A tap on it grows the card into its page, its website's story too, whose site opens from the page's Read
//  article button (BP app news 07, mock `references/news-card-grows/`).
//
//  A business's, a school's or a team's News with its own photo is a post instead, in the Town feed and Liked alike
//  (BP app post-card 02, mock `references/post-opens-page/`): the photo card on top, and under it, on the same rounded
//  card, the Strip: heart, comment and share, the place's name and its words cut at two lines with "… more", then the
//  day and where it was posted. A tap on the photo opens the photos alone, a double tap hearts it; the place's logo and
//  name on its top right are their own button over it and open the place's page (post-card 05).
//  A Newsroom's News keeps the cards above.
//
//  With no photo of its own, a business's News in the Town feed is a neighbour's no-photo post (`FeedPostCard`'s
//  measures; BP app post-card 03): the place's logo and name, "News · 2h", its words cut at two lines with "… more",
//  then the row. The logo and name open the place's page; nothing else opens a page.
//
//  Past "You're all caught up", an ad of a place you don't follow is the small Event card's row (BP app town-feed 108).
//

import SwiftUI

struct TownNewsCard: View {
    let news: TownNews
    /// Its sides' room: the Town feed's, or none where the page already keeps it (Liked).
    var inset: CGFloat = TownFeedMetric.contentInset
    /// The Town feed's own card, Nextdoor's local news (BP app news 02); off, the photo or white card (Liked).
    var nextdoor = false
    /// A row of its Newsroom's own page (`LatestNewsSection`, BP app area-news 11), which already says whose it is.
    var pageRow = false
    /// A tap goes straight to its post: the Town feed no longer holds this News, so its page would show no hearts and no
    /// comments it may have.
    var opensPost = false
    /// An ad past "You're all caught up" (BP app town-feed 108): `SmallEventCard`'s row, no heart and no age.
    var adRow = false

    /// The headline keeps 26 pt clear on its right for the heart: 242 pt of a 402 pt phone's 268 (BP app
    /// inside-cards SPEC.md, "The Town cards").
    static let heartRoom: CGFloat = 26

    @Environment(RealLifeActions.self) private var actions
    /// A tap straight to its story goes up with the Town feed's views (feed-learns 02).
    @Environment(\.feedViews) private var taps
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The shell's stack, where its News page goes; nil where nothing can push.
    @Environment(\.hostOpener) private var opener
    /// The shell's own, which the zoom's mark is kept on.
    @Environment(Opener.self) private var shell: Opener?
    @Environment(\.openURL) private var openURL
    private var words: NewsPostWords { .shared }
    @State private var link: SafariLink?
    @State private var tap = NewsTap()
    @State private var commentsOpen = false
    /// When a web address in the words was tapped, so the same tap doesn't also open or fold them.
    @State private var linkTappedAt = Date.distantPast
    /// The post card's photos, full screen (post-card 02), and the one on show.
    @State private var photosOpen = false
    @State private var photoPage: Int?
    /// The post card's photo is on screen, so its pill shows the photo's credit.
    @State private var photoShown = false
    @State private var likeBurst = FeedLikeBurst()
    @Namespace private var zoom
    /// This card's own key as its page's zoom source: the same News can show twice (`CardZoom`).
    @State private var zoomKey = UUID()

    var body: some View {
        Group {
            if pageRow { row } else if adRow { smallRow } else if nextdoor, let warning = news.warning { warningCard(warning) }
            else if news.drawsAsPost { postCard } else if nextdoor && news.drawsAsTextPost { textPost }
            else if nextdoor { newsroomCard } else { classic }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Only while it's on screen does a heart the server turns back shake here.
        .onAppear {
            actions.cardOpened(news.id)
            // Its post's words, read with the other cards on screen, so a tap finds them (town-feed 65).
            if !opensPost { words.want(news.id) }
        }
        .onDisappear { actions.cardClosed(news.id) }
        .sheet(item: $link) { link in SafariView(url: link.url).ignoresSafeArea() }
        .sheet(isPresented: $commentsOpen) {
            if let thread = CommentThread.existing(news.id) { FeedCommentSheet(thread: thread) }
        }
    }

    private var classic: some View {
        Button(action: open) {
            face(heart: actions.canAct)
                .contentShape(Rectangle())
        }
        .buttonStyle(FeedCardLinkStyle())
        // The title first, then when, as on an Event card. On the button itself: a container around it made
        // VoiceOver's list hold the card twice, this and the button's own words (backlog 20).
        .accessibilityLabel(spoken)
        .accessibilityHint(opensPage ? "Opens the story" : "Opens the post")
        // The heart in the card's bottom right corner, its own button over the post's, as an Event card's.
        .overlay(alignment: .bottomTrailing) {
            if actions.canAct {
                TownCardHeart(news: news, onWhite: news.photoSource == nil)
                    .wakesAtLaunch(2)
                    .padding(TownCardHeart.inset)
            }
        }
        .modifier(TownCardHold(id: news.id, hostName: news.place, why: news.why, share: { Self.share(news) },
                               story: { Self.story(news) }))
        .padding(.horizontal, inset)
    }

    /// The headline, its short line, then "2d" or "Sartell · 2d"; the News's own photo at the right when it has one
    /// (mock `references/newsroom-latest/`, version B).
    private var row: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: LatestNewsMetric.photoGap) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(news.headline)
                        .font(.sansSemibold(17))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(3)
                    if let facts = news.facts {
                        Text(facts)
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(2)
                            .padding(.top, LatestNewsMetric.lineTop)
                    }
                    if let when = LatestNews.when(news) {
                        Text(when)
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                            .padding(.top, LatestNewsMetric.whenTop)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                PhotoOr(news.photo) { url, failed in
                    Hue.fill
                        .frame(width: LatestNewsMetric.photo, height: LatestNewsMetric.photo)
                        .overlay { FeedCardURLPhoto(url: url, onFailure: failed, loadingFill: Hue.fill) }
                        .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                } fallback: {
                    EmptyView()
                }
            }
            .padding(.vertical, LatestNewsMetric.rowPad)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.softRow()))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([news.headline, news.facts, news.town, news.published?.formatted(.relative(presentation: .named))]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint(opensPage && !opensPost ? "Opens the story" : "Opens the post")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .accessibilityIdentifier("latest-news-row")
    }

    /// The ad's row (mock `references/ads-after-caught-up/`, version A): its flyer or photo, else its place's logo, else
    /// its initials; its place, its headline and its short line. A tap opens it as its card's does.
    private var smallRow: some View {
        let logo = news.picture?.kind == .logo ? news.picture : nil
        return SmallCardLayout {
            SmallCardPicture(photo: news.photo, flyer: news.photoIsFlyer, logo: logo?.url, name: news.place)
        } words: {
            HStack(spacing: SmallCardMetric.faceGap) {
                HostMarkDisc(picture: logo, name: news.place, size: SmallCardMetric.face, ringColor: .clear,
                             corner: Radius.hostSquare)
                Text(news.place)
                    .font(.sansSemibold(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
            Text(news.headline)
                .font(.sansBold(17))
                .foregroundStyle(Hue.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .padding(.top, SmallCardMetric.titleTop)
                .padding(.bottom, SmallCardMetric.titleBottom)
            if let facts = news.facts {
                Text(facts)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        // A tap, not a button, as `SmallEventCard`'s: a sideways drag across the row must not open it.
        .onTapGesture(perform: open)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["News from \(news.place)", news.headline, news.facts].compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint(opensPage ? "Opens the story" : "Opens the post")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .modifier(TownCardHold(id: news.id, hostName: news.place, why: news.why, share: { Self.share(news) },
                               story: { Self.story(news) }))
        .accessibilityIdentifier("news-ad-row")
    }

    private var spoken: String {
        [news.place.isEmpty ? "News" : "News from \(news.place)" + (news.town.map { ", \($0)" } ?? ""),
         news.headline, news.facts,
         news.published?.formatted(.relative(presentation: .named))]
            .compactMap { $0 }.joined(separator: ". ")
    }

    /// Nextdoor's local news card (news 02), on the paper with the post card's edge and shadow (Jesse, 2026-12-28: no grey
    /// round it). The words and photo open it on a tap, not a
    /// button, as a small Event row does, so the heart and share in its row keep their own taps.
    private var newsroomCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                newsroomHeader
                Text(news.headline)
                    .font(.sansSemibold(17))
                    .lineHeight(.multiple(factor: NewsCardMetric.headlineLine))
                    .textRenderer(WholeLetters())
                    .foregroundStyle(Hue.ink)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, NewsCardMetric.headlineTop)
                if news.large, let photo = news.photo {
                    NewsCardPhoto(news: news, url: photo)
                        .padding(.horizontal, -NewsCardMetric.side)
                        .padding(.top, NewsCardMetric.photoTop)
                } else if let facts = news.facts {
                    if news.opensStoryPage {
                        // A tap anywhere opens the page, which says the rest: nothing here unfolds.
                        Text(facts)
                            .appleFont(15)
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(PostCardMetric.lines)
                            .multilineTextAlignment(.leading)
                            .padding(.top, NewsCardMetric.lineTop)
                    } else {
                        // A long line (a deal's every price) folds at two lines with "… more"; a tap opens and closes it.
                        StripWords(text: Text(facts), size: 15, color: Hue.inkSecondary, lineFactor: nil)
                            .padding(.top, NewsCardMetric.lineTop)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityHint(opensPage ? "Opens the story" : "Opens the post")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open() }
            // The header's place button sits inside the words VoiceOver reads as one: its place, as an action.
            .accessibilityActions {
                if let row = news.placeRow, opener?.opens(row) == true {
                    Button("Open \(news.place)") { opener?.open(row) }
                }
            }
            actionRow
                .padding(.top, NewsCardMetric.rowTop)
        }
        .padding(.horizontal, NewsCardMetric.side)
        .padding(.top, NewsCardMetric.top)
        .padding(.bottom, NewsCardMetric.bottom)
        .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.newsCard, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.newsCard, style: .continuous)
                .strokeBorder(Hue.ink.opacity(PostCardMetric.hairline), lineWidth: 0.5)
        }
        // Its page grows out of the whole card and shrinks back into it (news 07).
        .cardZoomSource(zoomKey, corner: Radius.newsCard)
        // The shadow is the card's alone, on its own shape: on the whole view its logo and words cast one too, and inside
        // the zoom source its corner cuts the shadow off.
        .background {
            RoundedRectangle(cornerRadius: Radius.newsCard, style: .continuous)
                .fill(Hue.surface)
                .shadow(color: Hue.ink.opacity(PostCardMetric.shadow), radius: PostCardMetric.shadowBlur / 2,
                        y: PostCardMetric.shadowY)
        }
        .modifier(TownCardHold(id: news.id, hostName: news.place, why: news.why, share: { Self.share(news) },
                               story: { Self.story(news) }))
        .padding(.horizontal, inset)
        .accessibilityIdentifier(news.large ? "news-card-large" : "news-card-small")
    }

    // MARK: - A live warning (BP app friends 35)

    /// The mock's first card (`references/community-news/mock.html`, Jesse's yes 2026-12-31): the sign in a BP yellow
    /// circle where a logo goes, the warning's name, "Stearns County · Until 11 AM", its words, then a News card's row.
    /// Built on the newsroom card's measures; a tap does what it does on a small News card.
    private func warningCard(_ warning: TownWarning) -> some View {
        let line = warning.line()
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: NewsCardMetric.markGap) {
                    Image(systemName: TownWarning.symbol(news.headline))
                        .font(.glyph(NewsCardMetric.sign, weight: .semibold))
                        .foregroundStyle(Hue.onBrandDisc)
                        .frame(width: NewsCardMetric.mark, height: NewsCardMetric.mark)
                        .background(Hue.brandDisc, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(news.headline)
                            .font(.sansSemibold(17))
                            .foregroundStyle(Hue.ink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(line)
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                }
                if news.words != news.headline {
                    Text(news.words)
                        .appleFont(15)
                        .foregroundStyle(Hue.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, NewsCardMetric.warningWordsTop)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(news.headline), \(line). \(news.words == news.headline ? "" : news.words)")
            .accessibilityHint("Opens the Weather Service page")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open() }
            actionRow
                .padding(.top, NewsCardMetric.rowTop)
        }
        .padding(.horizontal, NewsCardMetric.side)
        .padding(.top, NewsCardMetric.top)
        .padding(.bottom, NewsCardMetric.bottom)
        .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.newsCard, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.newsCard, style: .continuous)
                .strokeBorder(Hue.ink.opacity(PostCardMetric.hairline), lineWidth: 0.5)
        }
        .background {
            RoundedRectangle(cornerRadius: Radius.newsCard, style: .continuous)
                .fill(Hue.surface)
                .shadow(color: Hue.ink.opacity(PostCardMetric.shadow), radius: PostCardMetric.shadowBlur / 2,
                        y: PostCardMetric.shadowY)
        }
        .modifier(TownCardHold(id: news.id, hostName: news.place, why: news.why, share: { Self.share(news) },
                               story: { Self.story(news) }))
        .padding(.horizontal, inset)
        .accessibilityIdentifier("warning-card")
    }

    // MARK: - The post card (post-card 02)

    /// Today's photo card on top, its heart gone to the Strip under it, on one rounded white card.
    private var postCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let photo = news.photoSource {
                // A tap opens the photos once the double tap's window has closed; a double tap hearts it instead.
                Button(action: openPhotos) {
                    NewsPhotoFace(news: news, photo: photo, heartRoom: 0, inPost: true, onShown: { photoShown = true })
                        .id(photo.url)
                        .contentShape(Rectangle())
                        .gesture(PhotoDoubleTap { heartFromPhoto(at: $0) })
                }
                .buttonStyle(FeedCardLinkStyle())
                .feedCardLikeBurst(likeBurst, reduceMotion: reduceMotion)
                .accessibilityLabel(spoken)
                .accessibilityHint("Opens the photos")
                .overlay(alignment: .topTrailing) { placePill(photo) }
                // The photo alone takes the card's top corners: the Strip stays unclipped, so a like's floating
                // hearts can rise past the card's edge (BP app backlog 150).
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: Radius.postCard, topTrailingRadius: Radius.postCard,
                                                  style: .continuous))
                .matchedTransitionSource(id: "photos", in: zoom)
                .onChange(of: photo.url) { photoShown = false }
            }
            strip
        }
        .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.postCard, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.postCard, style: .continuous)
                .strokeBorder(Hue.ink.opacity(PostCardMetric.hairline), lineWidth: 0.5)
        }
        .shadow(color: Hue.ink.opacity(PostCardMetric.shadow), radius: PostCardMetric.shadowBlur / 2, y: PostCardMetric.shadowY)
        .modifier(TownCardHold(id: news.id, hostName: news.place, why: news.why, share: { Self.share(news) },
                               story: { Self.story(news) }))
        .padding(.horizontal, inset)
        .fullScreenCover(isPresented: $photosOpen) {
            CoverPhotoViewer(photos: news.viewerPhotos, page: $photoPage,
                             fallbackAspect: CGFloat(news.photoAspect ?? 4.0 / 5.0), zooms: true)
                .navigationTransition(.zoom(sourceID: "photos", in: zoom))
        }
        .accessibilityIdentifier("news-post-card")
    }

    /// The Strip: the row, the words, then the day and where it was posted (the mock's measures, `PostCardMetric`).
    private var strip: some View {
        VStack(alignment: .leading, spacing: 0) {
            actionRow
                .padding(.top, PostCardMetric.rowTop)
            postWords()
                .padding(.top, PostCardMetric.wordsTop)
            // The day and where it was posted opens that post (post-card 11); the look stays the plain grey line.
            Button(action: openPost) {
                Text(news.postedLine())
                    .appleFont(12)
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
                    .padding(PostCardMetric.whenReach)
                    .contentShape(Rectangle())
                    .padding(-PostCardMetric.whenReach)
            }
            .buttonStyle(.press(.dim))
            .padding(.top, PostCardMetric.whenTop)
            .accessibilityLabel(news.postedSpoken())
            .accessibilityHint("Opens the post")
        }
        .padding(.horizontal, PostCardMetric.side)
        .padding(.bottom, PostCardMetric.bottom)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The place's name in semibold (`named`), then its post's own words (else its short line, under its title with
    /// no photo), two lines and "… more",
    /// which opens the rest in place. A web address in them is a link in Instagram's blue, as a neighbour's `@` names are
    /// (post-card 13): the shell opens it, as any website.
    private func postWords(named: Bool = true) -> some View {
        StripWords(text: wordsText(named: named), opens: { Date().timeIntervalSince(linkTappedAt) > 0.4 })
            .environment(\.openURL, OpenURLAction { url in
                linkTappedAt = Date()
                taps?.tapped(news.id, .link, news: true)
                openURL(url)
                return .handled
            })
    }

    private func wordsText(named: Bool) -> Text {
        // The store keeps only News with words of their own.
        let own = words.words[news.id]?.linked
        // No photo and no words of its own: its title leads, on its own line (BP app backlog 169).
        if !named, own == nil, let lead = news.lead, let facts = news.facts {
            return Text("\(Text(lead).fontWeight(.semibold))\n\(facts)")
        }
        let rest = Text(own ?? AttributedString(news.facts ?? news.words))
        return named ? Text("\(Text(news.place).fontWeight(.semibold)) \(rest)") : rest
    }

    // MARK: - With no photo (post-card 03)

    /// A neighbour's no-photo post (`FeedPostCard`): edge to edge, the header, the words, the row, the thin line.
    private var textPost: some View {
        VStack(alignment: .leading, spacing: 0) {
            textPostHeader
                .padding(.horizontal, FeedPostCard.Metric.side)
                // The grey line's touch area reaches down over the top of the words.
                .zIndex(1)
            postWords(named: false)
                .padding(.horizontal, FeedPostCard.Metric.side)
                .padding(.top, FeedPostCard.Metric.wordsTop)
            actionRow
                .padding(.horizontal, FeedPostCard.Metric.rowSide)
            FeedLine()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TownCardHold(id: news.id, hostName: news.place, why: news.why, share: { Self.share(news) },
                               story: { Self.story(news) }))
        .accessibilityIdentifier("news-text-post")
    }

    /// The place's logo (else its first letter) and name, each a button to the place's page once its words have brought the
    /// place's id, as the News page's header is. Under the name "News · 2h · Instagram" opens the post there, as the
    /// photo post's day line does (post-card 12, mock `references/news-no-photo-source/`, A).
    private var textPostHeader: some View {
        let row = placeTarget
        // Only the logo, the name and the grey line press, as on a neighbour's post: the rest of the row is the card's.
        return HStack(spacing: FeedPostCard.Metric.pictureGap) {
            Button(action: openPlace) {
                HostMarkDisc(picture: news.picture?.kind == .logo ? news.picture : nil,
                             name: news.place.isEmpty ? "News" : news.place, size: FeedPostCard.Metric.picture)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .allowsHitTesting(row != nil)
            // The name beside it says and does the same.
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                if !news.place.isEmpty {
                    Button(action: openPlace) {
                        Text(news.place)
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(PostCardMetric.nameReach)
                            .contentShape(Rectangle())
                            .padding(-PostCardMetric.nameReach)
                    }
                    .buttonStyle(.press(.squish))
                    .allowsHitTesting(row != nil)
                    .accessibilityRemoveTraits(row == nil ? .isButton : [])
                }
                Button(action: openPost) {
                    Text(news.whenAndWhere())
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .lineLimit(1)
                        .padding(PostCardMetric.sourceReach)
                        .contentShape(Rectangle())
                        .padding(-PostCardMetric.sourceReach)
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel(news.postedSpoken())
                // Voice Control's "tap News" says what the screen shows.
                .accessibilityInputLabels([news.whenAndWhere(), news.town ?? "News"])
                .accessibilityHint("Opens the post")
            }
            Spacer(minLength: 0)
        }
    }

    /// The place's logo and name on the photo's top right, its own button over the photo as a neighbour's face and name
    /// are (post-card 05): a tap opens the place's page once its words have brought the place's id, as the no-photo
    /// post's header does; before, it takes no tap and the photo under it opens the photos.
    private func placePill(_ photo: FeedCardImageSource) -> some View {
        let row = placeTarget
        return Button(action: openPlace) {
            NewsPhotoMark(news: news, photo: photo, shown: photoShown)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .allowsHitTesting(row != nil)
        .accessibilityLabel(news.place)
        .accessibilityHint("Opens the place's page")
        // Until it opens anything, the photo's own words say the place.
        .accessibilityHidden(row == nil || news.place.isEmpty)
    }

    /// Its place, once its words have brought the place's id and the shell can open it (news-card-deals).
    private var placeTarget: FollowRow? { news.placeRow.flatMap { opener?.opens($0) == true ? $0 : nil } }

    /// The logo and name's tap: the place's page, counted as a tap on the place for the Town feed's views.
    private func openPlace() {
        guard let row = placeTarget else { return }
        taps?.tapped(news.id, .place, news: true)
        opener?.open(row)
    }

    private func openPhotos() {
        taps?.tapped(news.id, .photo, news: true)
        photoPage = 0
        photosOpen = true
    }

    /// The photo's double tap: hearts, never un-hearts, with the heart burst where it landed; signed out, nothing.
    private func heartFromPhoto(at point: CGPoint) {
        guard actions.canAct else { return }
        if !actions.heart(news).isHearted { actions.toggleHeart(news) }
        likeBurst.fire(at: point)
    }

    /// Its place's logo (never its cover, town-feed 40), else its first letter; its name and "News · 2d". A tap on them
    /// opens the place's page, as on the no-photo post (Jesse, 2026-12-19, `references/news-card-deals/`).
    private var newsroomHeader: some View {
        let row = placeTarget
        return HStack(spacing: 0) {
            Button(action: openPlace) {
                newsroomHeaderFace.contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .allowsHitTesting(row != nil)
            .accessibilityElement(children: .combine)
            .accessibilityRemoveTraits(row == nil ? .isButton : [])
            Spacer(minLength: 0)
        }
    }

    private var newsroomHeaderFace: some View {
        HStack(spacing: NewsCardMetric.markGap) {
            HostMarkDisc(picture: news.picture?.kind == .logo ? news.picture : nil,
                         name: news.place.isEmpty ? "News" : news.place, size: NewsCardMetric.mark)
            VStack(alignment: .leading, spacing: 0) {
                if !news.place.isEmpty {
                    Text(news.place)
                        .font(.sansSemibold(17))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                }
                Text(news.when())
                    .font(.sans(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
        }
    }

    /// A post's row (like-comment-share): the heart pill, signed in only, the comment pill (BP app news 03) and the bare
    /// share.
    private var actionRow: some View {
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
            onComment: {
                _ = CommentThread.of(news, api: CommunityAPI(.app))
                commentsOpen = true
            },
            onShare: { Self.share(news) }
        )
    }

    /// Its post's own photo on the Town photo card (town-feed 53), else the white card. `heart`: one sits in its corner.
    @ViewBuilder
    private func face(heart: Bool) -> some View {
        if let photo = news.photoSource {
            // The words keep clear of the heart as an Event photo card's do.
            NewsPhotoFace(news: news, photo: photo, heartRoom: heart ? TownCardHeart.side + TownCardHeart.inset - 8 : 0)
                // A new photo for this News starts over: not failed, its credit waiting for it.
                .id(photo.url)
        } else {
            Self.whiteFace(news, room: heart ? Self.heartRoom : 0)
        }
    }

    /// With no second line, its two lines go to the headline (BP app inside-cards 12). `room` is the heart's. Shared as
    /// this, photo or not: the share window draws at once, before any photo could load.
    private static func whiteFace(_ news: TownNews, room: CGFloat) -> some View {
        NoPhotoCard(logo: news.logo, name: news.place, when: news.when(),
                    title: news.headline, titleLines: news.facts == nil ? 4 : 2, facts: news.cardFacts, factsLines: 2,
                    trailingRoom: room)
    }

    /// A Newsroom's website story opens its page, its summary read or not (news 07); a row of the Newsroom's own page
    /// still opens its site.
    private var opensStory: Bool { news.opensStoryPage && !pageRow }

    /// Its own words are read, or it is a Newsroom's website story, and the shell can push: a tap opens its News page.
    private var opensPage: Bool { opener != nil && (opensStory || words.words[news.id] != nil) }

    /// The post in its own app, Instagram or Facebook, when that app is on the phone; else in
    /// Apple's in-app browser. Jesse at Check-in 2, after Instagram's web page showed "Watch this
    /// reel in the app" instead of the reel: "open the post in the Instagram or Facebook app when
    /// it's on the phone, else the in-app browser".
    private func open() {
        guard let opener, news.via != nil || opensStory, !opensPost else { return openPost() }
        tap.open(read: opensPage, words: { await words.caption(news.id) != nil }, page: {
            // Marked as it goes, not at the tap: the wait for a post's words can outlast the mark (`zoomFresh`).
            if nextdoor { shell?.markZoom(zoomKey, for: news.id) }
            opener.push(NewsRoute(news: news))
        }, post: openPost)
    }

    private func openPost() {
        // The browser is up, or on its way up.
        guard link == nil else { return }
        let post = news.post
        tap.post {
            taps?.tapped(news.id, .link, news: true)
            if await !UIApplication.shared.open(post, options: [.universalLinksOnly: true]) {
                link = SafariLink(url: post)
            }
        }
    }

    /// The share window, from its hold menu and its News page's send: the white card alone, no heart.
    /// What a sample's share says, as it has no page of its own: its headline, then the facts when they add to it, then
    /// the post (backlog 20).
    nonisolated static func shareText(_ news: TownNews) -> String {
        [news.place + ":", news.headline, news.facts, news.post.absoluteString].compactMap { $0 }.joined(separator: " ")
    }

    static func share(_ news: TownNews) {
        ShareCenter.shared.present(payload(news))
    }

    /// Its own link alone (share-sheet 04).
    static func payload(_ news: TownNews) -> SharePayload {
        var payload = SharePayload(story: story(news), shareText: shareText(news))
        payload.isNews = true
        payload.link = NewsLink.link(for: news.id)
        return payload
    }

    /// Its share card's headline, line and photo.
    static func story(_ news: TownNews) -> ShareStory {
        ShareStory(title: news.headline, line: "News · \(news.place)", photo: news.photo,
                   mark: .of(news.picture?.kind == .logo ? news.picture : nil, name: news.place))
    }
}

/// A tap on a News whose post has a page of its own (town-feed 65): its News page when its words are read, waiting up
/// to a second for a read still on its way, else its post. While one tap waits, another does nothing: it once went
/// past the wait and opened the post outside the app, under the page the first tap then pushed (BP app break-it 11).
/// The post itself opens one at a time too: two fast taps could raise the browser twice (BP app post-card 11).
@MainActor
final class NewsTap {
    private var waiting = false

    /// `read`: its words are here; `words`: the wait for them. The answer is that wait, for tests.
    @discardableResult
    func open(read: Bool, words: @escaping () async -> Bool, page: @escaping () -> Void,
              post: @escaping () -> Void) -> Task<Void, Never>? {
        guard !waiting else { return nil }
        if read { page(); return nil }
        waiting = true
        return Task {
            let read = await words()
            waiting = false
            if read { page() } else { post() }
        }
    }

    /// Its post, `open` being the wait for the app or the browser it goes to. The answer is that wait, for tests.
    @discardableResult
    func post(_ open: @escaping () async -> Void) -> Task<Void, Never>? {
        guard !waiting else { return nil }
        waiting = true
        return Task {
            await open()
            waiting = false
        }
    }
}

/// A post's words in its Strip (BP app post-card 02 and 04): cut at two lines, "… more" in grey at the second line's end
/// opening the rest in place, and a tap on them folds them again; as on Instagram, a tap anywhere on the folded words opens them too ("… more" alone is under
/// 44 pt). Links in the words (a neighbour's `@` names and `#` tags) take Instagram's blue.
struct StripWords: View {
    let text: Text
    /// False just after a link in the words took the tap, so the tap under it doesn't also open them.
    var opens: () -> Bool = { true }
    /// The News card's short line: SF 15 in grey on its own line height.
    var size: CGFloat = 14
    var color: Color = Hue.ink
    var lineFactor: CGFloat? = PostCardMetric.wordsLine

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// On glass (a neighbour's Profile, backlog 71) the card is see-through, so "… more" can't sit on white: the words
    /// under it fade out instead, and its grey and the links turn the glass's.
    @Environment(\.pageGlass) private var glass
    @State private var open = false
    /// The folded and whole heights, which say whether the fold hides any.
    @State private var foldedHeight: CGFloat = 0
    @State private var wholeHeight: CGFloat = 0

    private var hides: Bool { !open && wholeHeight > foldedHeight + 1 }

    var body: some View {
        styled
            .lineLimit(open ? nil : PostCardMetric.lines)
            // On glass only, so white cards in the Town feed's scroll take no extra pass.
            .modifier(MoreFade(on: hides && glass != nil, more: more))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { foldedHeight = $0 }
            .background(alignment: .top) {
                styled.hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wholeHeight = $0 }
            }
            .overlay(alignment: .bottomTrailing) {
                if hides {
                    HStack(spacing: 0) {
                        // The words under it fade out over 26 pt, then white under "… more" itself: both outside the
                        // button, whose press fades its own words alone, never what hides the words under them.
                        LinearGradient(colors: [Hue.surface.opacity(0), Hue.surface], startPoint: .leading,
                                       endPoint: .trailing)
                            .frame(width: PostCardMetric.moreFade)
                            .opacity(glass == nil ? 1 : 0)
                            .allowsHitTesting(false)
                        Button(action: unfold) {
                            more
                                .foregroundStyle(glass?.subInk ?? Hue.inkSecondary)
                                .padding(.leading, PostCardMetric.moreGap)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(.dim))
                        .accessibilityLabel("More")
                        .background(glass == nil ? Hue.surface : .clear)
                    }
                    .fixedSize()
                }
            }
            .accessibilityAction(named: "Less") {
                if open { withAnimation(reduceMotion ? nil : Motion.snappy) { open = false } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            // Only while there is something to open or fold: else the tap goes on to the card around it (the News page).
            .gesture(TapGesture().onEnded {
                guard opens() else { return }
                // A tap on the opened words folds them again (Jesse, 2026-12-19: "opens and closes",
                // `references/news-card-deals/`).
                if open {
                    withAnimation(reduceMotion ? nil : Motion.snappy) { open = false }
                } else if hides {
                    unfold()
                }
            }, isEnabled: hides || open)
    }

    private var more: some View {
        Text("… more").appleFont(size)
    }

    /// The words cleared where "… more" sits, faded over the 26 pt before it: on glass there's no white to cover them.
    private struct MoreFade<More: View>: ViewModifier {
        let on: Bool
        let more: More

        func body(content: Content) -> some View {
            if on {
                content.mask {
                    Rectangle().overlay(alignment: .bottomTrailing) {
                        HStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                                .frame(width: PostCardMetric.moreFade)
                            more.hidden()
                                .padding(.leading, PostCardMetric.moreGap)
                                .background(.black)
                        }
                        .fixedSize()
                        .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
            } else {
                content
            }
        }
    }

    private var styled: some View {
        text
            .appleFont(size)
            .lineHeight(lineFactor.map { .multiple(factor: $0) })
            .foregroundStyle(color)
            .tint(glass == nil ? Hue.link : Hue.glassLink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func unfold() {
        withAnimation(reduceMotion ? nil : Motion.snappy) { open = true }
    }
}

/// The post card's Strip (BP app post-card 02), the approved mock's measures (`references/post-opens-page/mock.src.html`,
/// Instagram's feed post in points): 14 from the photo to the icons, 12 from the card's edge to the heart's drawn edge,
/// 16 from the icons to the words, SF 14 on 18 at two lines, 10 to the day, 14 under it.
enum PostCardMetric {
    /// The row is 44 with its 28 pt icons in the middle, each drawn 3 inside its box: 3 + 8 + 3 = 14 to the icons.
    static let rowTop: CGFloat = 3
    /// The mock's 12 from the icons' foot to the words' line box: 8 of the row and 3 of the box are under them already.
    static let wordsTop: CGFloat = 1
    static let whenTop: CGFloat = 7
    static let bottom: CGFloat = 14
    static let side: CGFloat = 12
    static let lines = 2
    static let wordsLine: CGFloat = 18.0 / 14.0
    /// "… more" fades the words under it out over 26 pt, then 2 pt of white before it (the mock's 28 pt run-in).
    static let moreFade: CGFloat = 26
    static let moreGap: CGFloat = 2
    /// The card's hairline (0.5 pt at 8% black) and its shadow (0 6 20 at 6%).
    static let hairline: Double = 0.08
    static let shadow: Double = 0.06
    static let shadowBlur: CGFloat = 20
    static let shadowY: CGFloat = 6
    /// "In Community" on a picked post (friends 24, mock `references/community-tab/in-community.html`): the C2 picture at
    /// 15 by 13, 4 from the dot before it and the words after it.
    static let communityPicture = CGSize(width: 15, height: 13)
    static let communityGap: CGFloat = 4
    /// Its tap reaches 44 pt tall: 6 up (the words end 7 above), 24 down, 14 to each side.
    static let communityReach = EdgeInsets(top: 6, leading: 14, bottom: 24, trailing: 14)
    /// A News post's day line reaches 44 pt in the feed: 8 up (1 into the words' foot), its 14 of text, then the 22 down to
    /// the next card, which takes the last 2 of the 24 (measured by taps, post-card 11).
    static let whenReach = EdgeInsets(top: 8, leading: 14, bottom: 24, trailing: 14)
    /// A no-photo News's grey line reaches 44 pt (post-card 12's mock): 6 up into the name, its 16 of text, then 22 down,
    /// over the gap and the top of the words. The name takes what is above it and the gap to the logo.
    static let sourceReach = EdgeInsets(top: 6, leading: 10, bottom: 22, trailing: 14)
    static let nameReach = EdgeInsets(top: 10, leading: 10, bottom: 0, trailing: 14)
}

/// Nextdoor's local news card, measured off its screens as the approved round 3 mock draws it (BP app news 02,
/// `references/news-small-big/`).
enum NewsCardMetric {
    static let side: CGFloat = 16
    static let top: CGFloat = 12
    /// The pills' foot 15 above the card's (Nextdoor's 14.7): the row's own 2 under its 40 pt pills, then this.
    static let bottom: CGFloat = 13
    static let mark: CGFloat = 40
    static let markGap: CGFloat = 8
    /// A warning's sign in its 40 pt circle, and its words under the name (the mock's 24 px icon and 9 px gap).
    static let sign: CGFloat = 20
    static let warningWordsTop: CGFloat = 9
    static let headlineTop: CGFloat = 12
    /// SF Semibold 17 on 19 (Jesse picked SF over Dubai for these cards, round 3).
    static let headlineLine: CGFloat = 19.0 / 17.0
    static let lineTop: CGFloat = 6
    static let photoTop: CGFloat = 11
    static let photoAspect: CGFloat = 16.0 / 9.0

    /// The photo's frame, width over height: 16:9, but a flyer keeps its own shape, at most 4:5 tall, so its words stay
    /// readable (Jesse at news 02's Check-in 2); square for a flyer of unknown size.
    static func photoAspect(_ news: TownNews) -> CGFloat {
        news.photoIsFlyer ? max(CGFloat(news.photoAspect ?? 1), 4.0 / 5.0) : photoAspect
    }
    /// The pills 12 under what's above them: the row is 44 with its 40 pt pills in the middle.
    static let rowTop: CGFloat = 10
    /// The place's name on the photo: Nextdoor's white chip, 16 in and 10 up.
    static let chip: CGFloat = 26
    static let chipSide: CGFloat = 11
    static let chipBottom: CGFloat = 10
}

/// Draws a text's letters past its box: at a line height under the font's own, Text cuts the tails of its last line (the p of
/// "pickup" on a News card's headline, news 07).
private nonisolated struct WholeLetters: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: 16, trailing: 0) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout { context.draw(line) }
    }
}

/// A large News card's photo (news 02): edge to edge in the card at 16:9, a flyer whole in its own shape over its blur (taste
/// 2026-11-10), the place's name on a white chip at its bottom left as Nextdoor credits its publisher. A photo that
/// can't load keeps the frame, grey, so the feed never jumps.
private struct NewsCardPhoto: View {
    let news: TownNews
    let url: URL

    var body: some View {
        Hue.fill
            .aspectRatio(NewsCardMetric.photoAspect(news), contentMode: .fit)
            .overlay { FeedCardURLPhoto(url: url, loadingFill: Hue.fill, whole: news.photoIsFlyer ? 0 : nil).settlesAtLaunch() }
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if !news.place.isEmpty {
                    Text(news.place)
                        .font(.sans(15))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                        .padding(.horizontal, NewsCardMetric.chipSide)
                        .frame(minHeight: NewsCardMetric.chip)
                        .background(Hue.surface, in: Capsule())
                        .padding(.leading, NewsCardMetric.side)
                        .padding(.trailing, NewsCardMetric.side)
                        .padding(.bottom, NewsCardMetric.chipBottom)
                }
            }
            // The place's name is said once, in the card's own words.
            .accessibilityHidden(true)
            // A new photo for this News starts over.
            .id(url)
    }
}

/// A News with its post's own photo (town-feed 53): an Event photo card's face (`FeedEventCard`), the photo in its own
/// shape known before it loads (square at accessibility sizes), its shade, the headline, "News · 2d" and its words over
/// it, the place's mark with the photo's credit on its top right once the photo is on screen; the heart is the card's. A photo that
/// can't load keeps the frame, as ink, so the feed never jumps.
private struct NewsPhotoFace: View {
    let news: TownNews
    let photo: FeedCardImageSource
    /// The heart's room on the right of the words, none signed out.
    let heartRoom: CGFloat
    /// On a post card (post-card 02): its words go to the Strip, its mark is the card's own button (post-card 05), and
    /// the card's own corners hold it.
    var inPost = false
    /// The photo came on screen, for a mark drawn outside it.
    var onShown: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var shown = false
    @State private var failed = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Group {
                    if !failed, let url = photo.url {
                        FeedCardURLPhoto(url: url, onReady: { shown = true; onShown() }, onFailure: { failed = true })
                            .settlesAtLaunch()
                    } else {
                        Hue.ink
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                FeedCardPhotoScrim(imageHeight: proxy.size.height)
            }
        }
        .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 1 : photo.cardAspect, contentMode: .fit)
        .overlay(alignment: .bottomLeading) { words }
        .overlay(alignment: .topTrailing) {
            if !inPost { NewsPhotoMark(news: news, photo: photo, shown: shown) }
        }
        .clipShape(RoundedRectangle(cornerRadius: inPost ? 0 : Radius.card, style: .continuous))
    }

    /// As an Event's over its photo: the headline, 4 pt under it when, then its words (2 lines; Jesse at town-feed 53's
    /// Check-in 1), clear of the heart in the bottom right corner. Over the post's own graphic, no headline: its words
    /// say it (town-feed 77); the card's VoiceOver line still reads it. A graphic that never loads leaves plain ink, so
    /// the headline comes back.
    private var words: some View {
        let flyer = news.photoIsFlyer && !failed
        return VStack(alignment: .leading, spacing: 4) {
            if !flyer {
                Text(news.headline)
                    .font(.display(28))
                    .lineHeight(Font.cardTitleLine)
                    .foregroundStyle(.white)
                    .lineLimit(!dynamicTypeSize.isAccessibilitySize && photo.cardAspect > 1.5 ? 2 : 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CardTime(text: news.when(), item: nil, color: .white)
            if !inPost, let facts = flyer ? news.flyerWords : news.facts {
                Text(facts)
                    .font(.sans(13))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .padding(.trailing, heartRoom)
        .feedCardPhotoTypeShadow()
    }
}

/// The photo's credit (its place) once the photo is on screen, then the place's mark: its logo, else its first letter,
/// never its cover. On the photo card it only shows; on the post card it is the card's button to the place (post-card 05).
private struct NewsPhotoMark: View {
    let news: TownNews
    let photo: FeedCardImageSource
    let shown: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: HostMarkDisc.gap) {
            PhotoCredit(names: shown ? photo.attribution.map { [$0] } ?? [] : [], spoken: false)
                .padding(-PhotoCredit.edgeInset)
                .animation(reduceMotion ? nil : Motion.smooth, value: shown)
            if !news.place.isEmpty {
                HostMarkDisc(picture: news.picture?.kind == .logo ? news.picture : nil, name: news.place)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
            }
        }
        .frame(minHeight: PhotoChip.height)
        .padding(PhotoChip.inset)
    }
}

extension TownNews {
    /// Its post's photos for the viewer (post-card 02): every one in order, else its one photo.
    var viewerPhotos: [PlacePicture] {
        (photos.isEmpty ? photo.map { [$0] } ?? [] : photos).map { PlacePicture(url: $0, kind: .photo) }
    }

    /// The post card's last line (post-card 02): the day the place posted it and where, "November 11 · Instagram";
    /// a site's name without its ending, as a photo's credit says it (taste/town.md 2026-10-19).
    func postedLine() -> String {
        [published?.formatted(.dateTime.month(.wide).day()), Self.postedOn(post)].compactMap { $0 }.joined(separator: " · ")
    }

    /// The posted line read aloud (post-card 11): "Posted November 11 on Instagram".
    func postedSpoken() -> String {
        (["Posted", published?.formatted(.dateTime.month(.wide).day())] + [Self.postedOn(post).map { "on \($0)" }])
            .compactMap { $0 }.joined(separator: " ")
    }

    nonisolated static func postedOn(_ url: URL) -> String? {
        LinkSite(url).map { $0.app?.word ?? $0.short }
    }

    /// The place's logo; a photo is its cover, which News never shows (BP app town-feed 40).
    var logo: URL? { picture?.kind == .logo ? picture?.url : nil }

    /// Its post's own photo as a Town card shows one, credited to its place (town-feed 53).
    var photoSource: FeedCardImageSource? {
        photo.map { .placePhoto($0, credit: place.isEmpty ? nil : place, aspect: photoAspect) }
    }

    /// The card's small line. A first letter doesn't say whose post it is, so with no logo the place's
    /// name starts it, unless the card already names it (Jesse at town-feed 40's Check-in 2). "St." and
    /// "Saint" are one name: "St. John's Prep" is in "Saint John's Prep girls won".
    var cardFacts: String? {
        let saint = { (text: String) in text.replacing("Saint ", with: "St. ") }
        guard logo == nil, !place.isEmpty, !saint(facts ?? "").localizedCaseInsensitiveContains(saint(place)),
              !saint(headline).localizedCaseInsensitiveContains(saint(place)) else { return facts }
        return [place, facts].compactMap { $0 }.joined(separator: " · ")
    }

    /// "News · 2d" under the headline, in a neighbour's post's short form, from when Block Party found it
    /// (not when the place posted it); "News" with no date. Replaces NEW (Jesse, 2026-11-06, BP app
    /// inside-cards 12), and left its pill for plain words (inside-cards 26). An Area news says its town in News's
    /// place, "Sartell · 2d", as Nextdoor's posts say their neighbourhood (Jesse, 2026-12-22, BP app area-news 04).
    func when(now: Date = .now) -> String {
        let lead = town ?? "News"
        return published.map { "\(lead) · \(DateHelpers.ago($0, now: now))" } ?? lead
    }

    /// "News · 2d · Instagram", a no-photo post's grey line (post-card 12): where it was posted named as on `postedLine`.
    func whenAndWhere(now: Date = .now) -> String {
        [when(now: now), Self.postedOn(post)].compactMap { $0 }.joined(separator: " · ")
    }
}
