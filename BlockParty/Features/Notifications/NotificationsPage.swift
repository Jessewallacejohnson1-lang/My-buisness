//
//  NotificationsPage.swift
//  Block Party — what the Town bar's bell pushes (BP app docs/plans/school-activities, ticket 04):
//  the Events you follow or are Going to that were canceled or moved (`Notices`), and everything
//  the hello pill said this past week (`HelloInbox`, hello-drop 05), in Instagram's list: Today,
//  Yesterday, Last 7 days, a round picture, the name in bold, what happened and how long ago. A
//  change opens its Event, a contact who joined their page. Under the Friends page's own large
//  title and bar.
//
//  On glass (BP app backlog 92, Jesse 2026-12-20: "same with when you press notifications"): the newest row's picture,
//  blurred, under the page, Block Party's fixed colour without one; white words, the bar the glass itself.
//
//  Reference: Instagram's Notifications (BP app references/moved-alert/mobbin/ig-4.jpg, 375pt at
//  1:1): 44pt pictures, 12pt gap, 16pt bold sections. Mock Jesse said yes to on 2026-10-26:
//  https://claude.ai/artifact/NYCPR86rDx4j7W8828TQMz
//

import SwiftUI
import UserNotifications

nonisolated enum NoticeMetric {
    static let face: CGFloat = 44
    /// The clock or x inside a waiting or turned-down Event's disc (BP app break-it 03): the mock's 24 pt sign.
    static let sign: CGFloat = 20
    /// A team's logo inside its 44 pt white disc, as the mock's 5 pt inset (hello-drop 05).
    static let logo: CGFloat = 34
    /// An added Event's thumbnail corners, as Instagram's post thumbnail (hello-drop 07).
    static let thumbRadius: CGFloat = 6
    static let gap: CGFloat = 12
    static let rowPad: CGFloat = 8
    static let sectionTop: CGFloat = 18
    static let sectionBottom: CGFloat = 8
    /// The empty page's bell (85 × 84 pt, the Reference's traced at 1.5×) to its words.
    static let bellToWords: CGFloat = 26
    /// The Reference's bell and words sit this far below the page's middle.
    static let emptyDrop: CGFloat = 42
}

/// The page's glass: its words and rings (BP app backlog 92).
private let look = PageGlass.notifications

extension BellRow {
    /// The picture under the page on glass (BP app backlog 92, look A): the first row's, newest first, that has one (a
    /// face, a logo or an Event's photo); nil, Block Party's fixed colour, when none has.
    @MainActor static func ground(_ rows: [BellRow], now: Date, town: [DailyEvent]) -> URL? {
        rows.lazy.compactMap { row -> URL? in
            switch row {
            case .change(let notice): return notice.picture
            case .named(let named): return named.photo
            case .item(let item):
                switch item.row(now: now, town: town).picture {
                case .photo(let url): return url.flatMap(URL.init(string:))
                case .logo(let url), .place(let url): return url
                case .tick, .clock, .turnedDown: return nil
                }
            }
        }.first
    }
}

/// The bell's page, as a route on the shell's stack.
struct NotificationsRoute: Hashable {}

/// An Event opened from the bell's page: its Event page, not counted as a Town feed open.
struct NoticeEventRoute: Hashable {
    let item: FeedCardItem
}

/// A post opened from the bell's page (town-feed 60): its card alone on a page of its own.
struct PostRoute: Hashable {
    let post: TownPost
    /// From a comment row (backlog 38): its comments open over it.
    var comments = false
}

struct NotificationsPage: View {
    /// The session's hello pill, whose read of what you follow the "added" rows' pictures take.
    let pill: HelloPill
    @Environment(Notices.self) private var notices
    /// For an Event from something you follow: its card, while the feed has it (hello-drop 07).
    @Environment(TownFeed.self) private var townFeed
    private let inbox = HelloInbox.shared
    /// The large title has gone under the bar: the bar shows the small one.
    @State private var titleUnder = false
    /// The rows have moved up at all: what passes under the bar is hidden, the bar being see-through glass.
    @State private var scrolled = false
    /// The iPhone's own answer for BlockParty's alerts: after a Don't Allow, a row on top leads back (notifications 06).
    @State private var alerts: UNAuthorizationStatus?
    @Environment(\.scenePhase) private var scenePhase
    /// A person opened it, not DEBUG `-open-cycle`, which leaves the dot and the hello pill as they were.
    private let looking = !LaunchFlags.has(.openCycle)

    /// The read answered with nothing, and the phone kept nothing either.
    private var isEmpty: Bool {
        notices.list?.isEmpty == true && inbox.recent(now: Date()).isEmpty && notices.named.isEmpty
    }

    /// The page's sections, newest first.
    private func sections(now: Date) -> [(title: String, rows: [BellRow])] {
        Notices.sections(BellRow.merged(notices.list ?? [], inbox.recent(now: now), named: notices.named), now: now)
    }

    var body: some View {
        let now = Date()
        let sections = sections(now: now)
        let ground = BellRow.ground(sections.flatMap(\.rows), now: now, town: townFeed.events)
        ZStack(alignment: .top) {
            GlassGround(picture: ground)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // Empty, the bar's small title says it, as the Reference's does.
                    if !isEmpty {
                        Text("Notifications")
                            .font(.display(34))
                            .foregroundStyle(look.ink)
                            .frame(height: FriendsMetric.titleLine)
                            .padding(.horizontal, FriendsMetric.side)
                            .accessibilityAddTraits(.isHeader)
                    }
                    // Above Today, or under the bar when empty (Jesse's yes, 2026-12-12); never a pop-up or a badge.
                    if AlertsOffRow.onBell(alerts) {
                        AlertsOffRow(asked: true)
                            .padding(.horizontal, FriendsMetric.side)
                            .padding(.top, 6)
                    }
                    let items = inbox.recent(now: now)
                    // Nothing read yet and nothing kept on the phone: the rows' own shape, shimmering.
                    if notices.list == nil && !notices.failed && items.isEmpty && notices.named.isEmpty { LoadingNotices() }
                    ForEach(sections, id: \.title) { section in
                        Text(section.title)
                            .font(.displaySemi(16))
                            .foregroundStyle(look.ink)
                            .padding(.horizontal, FriendsMetric.side)
                            .padding(.top, NoticeMetric.sectionTop)
                            .padding(.bottom, NoticeMetric.sectionBottom)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(section.rows) { row in
                            switch row {
                            case .change(let notice): NoticeRow(notice: notice, now: now)
                            case .named(let named): NamedRow(named: named, now: now)
                            case .item(let item):
                                HelloItemRow(item: item, now: now, card: {
                                    switch item.what {
                                    case .added(let added): return townFeed.cards.first { $0.id == added.eventId }
                                    // Your own Event (inside-cards 29): the feed's card, else the one read for it.
                                    case .posted(let posted):
                                        return inbox.card(posted.eventId, feed: townFeed.cards, or: posted.card)
                                    default: return nil
                                    }
                                }())
                            }
                        }
                    }
                }
                .padding(.top, PageMetric.bar)
            }
            // Pull to read again, as Instagram's list does; also the way to retry a failed read.
            .refreshable { await notices.refresh() }
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > FriendsMetric.titleLine
            } action: { _, under in
                titleUnder = under
            }
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > 0
            } action: { _, moved in
                scrolled = moved
            }
            // The bar is see-through: once the rows move up, what passes under it (and the clock) is hidden, so the
            // glass shows there as it does at rest. A pull down keeps the whole page, its spinner included.
            .mask(alignment: .top) {
                VStack(spacing: 0) {
                    Color.black.opacity(scrolled ? 0 : 1).frame(height: PageMetric.bar)
                    Color.black
                }
                .ignoresSafeArea(edges: .bottom)
            }
            // Drawn last so it sits over the rows, read first so Back comes first.
            FriendsTitleBar(title: "Notifications", titleUnder: titleUnder, alwaysTitle: isEmpty)
                .accessibilitySortPriority(1)
        }
        .glassClockBand(ground)
        // Nothing yet: the Reference's bell and one line, once the read has answered; never over
        // what the phone kept.
        .overlay {
            if !inbox.recent(now: Date()).isEmpty || !notices.named.isEmpty {
                // The rows say it.
            } else if notices.list?.isEmpty == true {
                EmptyNotifications()
            } else if notices.failed {
                // The Town feed's words for a read that failed.
                ContentUnavailableView("Couldn't load", systemImage: "bell",
                                       description: Text(FeedStateCopy.retryMessage))
                    .allowsHitTesting(false)
                    // Light words on the glass.
                    .environment(\.colorScheme, .dark)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.pageGlass, look)
        // A white clock over the glass, as on a neighbour's page (BP app backlog 92): Town's black-clock hold let go.
        .onAppear { AppearanceStore.shared.releaseClock() }
        // Read on every visit; once drawn, the bell's dot goes. What the phone kept is drawn at
        // once, so the pill never says it after this, even offline.
        .task {
            if looking { inbox.toldAll() }
            await notices.refresh()
            if looking { notices.opened() }
        }
        .task { await readAlerts() }
        // Back from the iPhone's Settings: the row goes once they're on.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await readAlerts() } }
        }
        // Your own Events' cards, read again on every visit, so their rows open with today's hearts.
        // Review's answer for your waiting Events comes with it (break-it 03): shown here, so the pill doesn't say it.
        .task {
            await inbox.freshen()
            if looking { inbox.toldAll() }
        }
        // What you follow, read on every visit through the pill's own read (the session's client and account), so an
        // "added" row shows its own follow's picture, as the pill does (added-pill 01). A failed read keeps the
        // pictures the rows have.
        .task {
            await pill.readFollows(again: true)
            // Jesse may have decided your Claim since the last open (business-accounts 04).
            await pill.readClaims()
        }
        // One found while the page was up was shown on it too.
        .onDisappear { if looking { inbox.toldAll() } }
    }

    private func readAlerts() async {
        alerts = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}

/// "**Kennedy Volleyball** Tonight's game vs Sartell moved to 7 PM. 2h", opening its Event.
private struct NoticeRow: View {
    let notice: Notice
    let now: Date

    var body: some View {
        NavigationLink(value: NoticeEventRoute(item: FeedCardItem(notice.event))) {
            HStack(spacing: NoticeMetric.gap) {
                NoticeFace(url: notice.picture)
                Text("\(Text(notice.name).font(.sansSemibold(15))) \(notice.words(now: now)) \(Text(DateHelpers.ago(notice.changedAt, now: now)).foregroundStyle(look.subInk))")
                    .font(.sans(15))
                    .foregroundStyle(look.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, FriendsMetric.side)
            .padding(.vertical, NoticeMetric.rowPad)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
    }
}

/// "**Marlene Ostendorf** mentioned you in a post. 5m" with the post's photo as Instagram's thumbnail (town-feed 60),
/// opening the post; "**Ana** and **2 others** commented on your post. 12m" (backlog 38) opens it with its comments up.
private struct NamedRow: View {
    let named: NamedNotice
    let now: Date

    var body: some View {
        if let post = named.post {
            NavigationLink(value: PostRoute(post: post, comments: named.opensComments)) { row }
                .buttonStyle(.press(.row))
        } else if let news = named.news {
            // A comment on a News (BP app news 03): its page, comments up.
            NavigationLink(value: NewsRoute(news: news, comments: named.opensComments)) { row }
                .buttonStyle(.press(.row))
        }
    }

    private var row: some View {
        HStack(spacing: NoticeMetric.gap) {
            Avatar(named.photo, size: NoticeMetric.face, outlined: true)
            Text("\(who) \(named.words) \(Text(DateHelpers.ago(named.when, now: now)).foregroundStyle(look.subInk))")
                .font(.sans(15))
                .foregroundStyle(look.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let photo = named.thumbnail {
                FeedCardURLPhoto(url: photo, loadingFill: Hue.fill)
                    .frame(width: NoticeMetric.face, height: NoticeMetric.face)
                    .clipShape(RoundedRectangle(cornerRadius: NoticeMetric.thumbRadius, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.vertical, NoticeMetric.rowPad)
        .contentShape(Rectangle())
    }

    /// "**Ana**", or "**Ana** and **2 others**".
    private var who: Text {
        let name = Text(named.name).font(.sansSemibold(15))
        guard let others = named.othersLabel else { return name }
        return Text("\(name) and \(Text(others).font(.sansSemibold(15)))")
    }
}

/// A post on its own page, opened from the bell (town-feed 60): its card under a small "Post" bar, as Instagram opens
/// a post from its notifications. Deleted, said Not interested to or reported here, it goes as it does on a #tag's
/// page (`PostRows`; BP app break-it 13): the feed's Undo line, then nothing under the bar.
struct PostPage: View {
    let post: TownPost
    /// Its comments open over it as it lands (a comment row on the bell, backlog 38).
    var comments = false
    @Environment(TownFeed.self) private var feed: TownFeed?
    /// The card has left once (hidden, or a page pushed over it): one Undo brings back opens no comments again.
    @State private var landed = false

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                Group {
                    if let feed, let hide = feed.hides.undo, hide.id == post.id {
                        FeedUndoLine(hide: hide, feed: feed)
                    } else if feed?.hides.isHidden(id: post.id, host: "") != true {
                        FeedPostCard(post: post, opensComments: comments && !landed)
                            .onDisappear { landed = true }
                    }
                }
                .padding(.top, PageMetric.bar + 8)
            }
            .animation(Motion.sheet, value: feed?.hides.undo)
            .animation(Motion.sheet, value: feed?.hides.hiddenIDs)
            FriendsTitleBar(title: "Post", titleUnder: true).accessibilitySortPriority(1)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension HostOpener {
    /// Where the bell's "added" row goes (BP app added-pill 04; Jesse, 2026-12-01), never nowhere while anything is
    /// known (added-pill review): "ROCORI added 6 events." opens the page of what you follow (`followed`: your own
    /// follow of it, else the page kept on the item), whose Events card lists them, else its newest Event while the
    /// Town feed has it; "added an event: …" opens that Event, else the page. nil: neither is known, and the row
    /// stays still.
    /// It counts as the row's words do, the item's Events still on the Town feed (`town`, added-pill 07): one left opens
    /// that one.
    func bellRow(_ added: HelloItem.Added, town: [DailyEvent], follows: [FollowRow]?) -> (() -> Void)? {
        let shown = added.shown(in: town)
        let page = followed(added.name, in: shown.map(\.item), page: added.page, follows: follows)
        let newest: (() -> Void)? = (shown.first { $0.item.id == added.eventId } ?? shown.first).map { event in
            { push(NoticeEventRoute(item: event.item)) }
        }
        return shown.count > 1 ? page ?? newest : newest ?? page
    }
}

/// "**Sam Rivera** joined Block Party. 2h" with Add friend beside it, as Instagram's Follow back;
/// "**Johnnies** beat Gusties 33–23. 5h"; "**Kate Moore** accepted your friend request. 3d"
/// (hello-drop 06). A person opens their page, a final its team's page. Pressed, a row darkens as a change's does.
private struct HelloItemRow: View {
    let item: HelloItem
    let now: Date
    /// An added row's newest Event, while the Town feed has it; for your own Event, the card read for it.
    var card: FeedCardItem?
    /// What an added row opens (added-pill 04): the shell's host opener, as the Following list's rows.
    @Environment(\.hostOpener) private var opener
    @Environment(TownFeed.self) private var townFeed
    /// A linked Claim's row opens your Place's page; read only on its tap.
    @Environment(Opener.self) private var shell
    @Environment(\.openURL) private var openURL

    var body: some View {
        let town = townFeed.events
        let row = item.row(now: now, town: town)
        let words = HStack(spacing: NoticeMetric.gap) {
            HelloItemFace(picture: row.picture, name: row.name)
            Text("\(item.lead.map { "\($0) " } ?? "")\(Text(row.name).font(.sansSemibold(15)))\(item.lead == nil ? " " : "")\(row.words) \(Text(DateHelpers.ago(item.at, now: now)).foregroundStyle(look.subInk))")
                .font(.sans(15))
                .foregroundStyle(look.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            // Instagram's post thumbnail at the right: the Event's own picture.
            // Shown only while the Town feed has its Event, so the thumbnail never sits on a dead row. A flyer whole, as
            // the Event page shows it (BP app event-photos 18). The row keeps the picture it was
            // made with, so it's whole only while that is still the card's flyer.
            if case .added(let added) = item.what, let photo = added.photo, let card {
                FeedCardURLPhoto(url: photo, loadingFill: Hue.fill, whole: card.whole && card.image.url == photo ? 0 : nil)
                    .frame(width: NoticeMetric.face, height: NoticeMetric.face)
                    .clipShape(RoundedRectangle(cornerRadius: NoticeMetric.thumbRadius, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        switch item.what {
        case .joined(let person):
            HStack(spacing: 0) {
                NavigationLink(value: person) {
                    words
                        .padding(.leading, FriendsMetric.side)
                        .padding(.trailing, NoticeMetric.gap)
                        .padding(.vertical, NoticeMetric.rowPad)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.row))
                // The Contacts page's button, at its own width beside the words.
                RelationButtons(person: person)
                    .fixedSize()
                    .padding(.trailing, FriendsMetric.side)
            }
        case .accepted(let person):
            NavigationLink(value: person) { padded(words).contentShape(Rectangle()) }
                .buttonStyle(.press(.row))
        case .final(let final):
            if let team = final.teamPage {
                NavigationLink(value: team) { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else {
                padded(words).accessibilityElement(children: .combine)
            }
        // Your own Event, live: its page, wherever it sits on Town. Turned down in Review: New post with Event on, to
        // share it again (BP app break-it 03).
        case .posted(let posted):
            if posted.live {
                NavigationLink(value: NoticeEventRoute(item: card ?? posted.card)) { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else if !posted.waiting {
                Button { shell.newEvent(posted) } label: { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else {
                padded(words).accessibilityElement(children: .combine)
            }
        // Your post, up (backlog 64): its own page, from the Town feed or read by its id (backlog 20).
        case .post(let post):
            if post.up {
                Button { shell.openPost(post.id) } label: { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else {
                padded(words).accessibilityElement(children: .combine)
            }
        // "ROCORI added 6 events." opens ROCORI's page; one Event, or no page known, its Event (added-pill 04).
        case .added(let added):
            if let open = opener?.bellRow(added, town: town, follows: HelloInbox.shared.follows) {
                Button { open() } label: { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else {
                padded(words).accessibilityElement(children: .combine)
            }
        // Your Claim (business-accounts 04): linked opens your Place's page; turned down, an email to Jesse.
        case .claim(let claim):
            if claim.linked, let entry = claim.entry {
                Button { shell.openPlace(entry: entry) } label: { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else if !claim.linked {
                Button { openURL(claim.mail) } label: { padded(words).contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
            } else {
                padded(words).accessibilityElement(children: .combine)
            }
        // Your request turned down (business-accounts 21): Add your business at Find, to send a new one.
        case .request:
            Button { shell.open(hello: .addBusiness) } label: { padded(words).contentShape(Rectangle()) }
                .buttonStyle(.press(.row))
        // Your Event's crowd (business-accounts 28): its Insights.
        case .crowd(let crowd):
            Button { shell.openInsights(crowd) } label: { padded(words).contentShape(Rectangle()) }
                .buttonStyle(.press(.row))        // The pill's alone: never listed (`HelloInbox.recent`).
        case .attended:
            padded(words).accessibilityElement(children: .combine)
        }
    }

    private func padded(_ words: some View) -> some View {
        words
            .padding(.horizontal, FriendsMetric.side)
            .padding(.vertical, NoticeMetric.rowPad)
    }
}

/// A person's photo (the blank face without one), a team's logo on white, or the green tick.
private struct HelloItemFace: View {
    let picture: HelloItem.Picture
    let name: String

    var body: some View {
        switch picture {
        case .photo(let url):
            Avatar(avatarUrl: url, size: NoticeMetric.face, outlined: true)
        case .logo(let logo):
            LogoDisc(logo: logo, initial: String(name.prefix(1)), logoSide: NoticeMetric.logo,
                     letter: .sansSemibold(17))
                .frame(width: NoticeMetric.face, height: NoticeMetric.face)
                .overlay(Circle().strokeBorder(look.ringColor, lineWidth: GlassMetric.rim))
                .accessibilityHidden(true)
        case .place(let url):
            NoticeFace(url: url)
        case .tick:
            // The green tick, at the row's 44 pt.
            HelloTick()
                .scaleEffect(NoticeMetric.face / HelloTick.size)
                .frame(width: NoticeMetric.face, height: NoticeMetric.face)
        // Your Event waiting for Review, or turned down there (BP app break-it 03): a grey sign on the blank grey disc.
        case .clock, .turnedDown:
            Circle()
                .fill(Hue.glassInk.opacity(GlassMetric.tile))
                .overlay {
                    Image(systemName: picture == .clock ? "clock" : "xmark")
                        .font(.glyph(NoticeMetric.sign, weight: .semibold))
                        .foregroundStyle(look.subInk)
                }
                .frame(width: NoticeMetric.face, height: NoticeMetric.face)
                .accessibilityHidden(true)
        }
    }
}

/// The round picture: a school's logo or the Event's photo, a calendar when it has neither.
private struct NoticeFace: View {
    let url: URL?

    var body: some View {
        Circle()
            .fill(Hue.glassInk.opacity(GlassMetric.tile))
            .overlay {
                if let url {
                    FeedCardURLPhoto(url: url, loadingFill: .clear)
                } else {
                    Image(systemName: "calendar")
                        .font(.glyph(NoticeMetric.face * 0.42))
                        .foregroundStyle(look.subInk)
                }
            }
            .frame(width: NoticeMetric.face, height: NoticeMetric.face)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(look.ringColor, lineWidth: GlassMetric.rim))
            .accessibilityHidden(true)
    }
}

/// Three rows' shape while the first read is out (the Friends page's).
private struct LoadingNotices: View {
    var body: some View {
        ForEach(0..<3, id: \.self) { _ in
            HStack(spacing: NoticeMetric.gap) {
                SkeletonBlock(cornerRadius: NoticeMetric.face * Radius.faceShare, color: Hue.glassInk.opacity(GlassMetric.tile))
                    .frame(width: NoticeMetric.face, height: NoticeMetric.face)
                SkeletonBlock(cornerRadius: FriendsMetric.loadingLine / 2, color: Hue.glassInk.opacity(GlassMetric.tile))
                    .frame(width: FriendsMetric.loadingName * 1.6, height: FriendsMetric.loadingLine)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .padding(.vertical, NoticeMetric.rowPad)
            .shimmering()
            .accessibilityHidden(true)
        }
    }
}

/// "No notifications, yet!" under a yellow bell that rings once as it shows and again at a touch
/// (BP app references/notifications-empty: Hypelist's empty Notifications, mock Jesse said yes to
/// on 2026-11-19, https://claude.ai/artifact/A5me3JvFYXGWZjs8YPQVFB). The bell is placeholder art.
private struct EmptyNotifications: View {
    var body: some View {
        VStack(spacing: NoticeMetric.bellToWords) {
            RingingBell(height: 84)
            Text("No notifications, yet!")
                .appleFont(14)
                .foregroundStyle(look.ink)
                // A pull that starts on the words still refreshes.
                .allowsHitTesting(false)
        }
        .padding(.top, NoticeMetric.emptyDrop * 2)
    }
}

/// The yellow bell, `height` pt tall, that rings once as it shows and again at a touch: the bell page's empty state,
/// and onboarding's ask (BP app notifications 05). Drawn at 124 pt, so it is sharp up to that size.
struct RingingBell: View {
    let height: CGFloat
    /// How long after it shows it rings: onboarding's ask waits for its pop-in to land.
    var ringAfter: Duration = .zero

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rings = 0
    @State private var held = false

    var body: some View {
        Image("EmptyBell")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .keyframeAnimator(initialValue: 0.0, trigger: rings) { bell, degrees in
                bell.rotationEffect(.degrees(degrees), anchor: .top)
            } keyframes: { _ in
                // The mock's swing: 14°, −11°, 7°, −4°, 2°, rest, in 0.9 s.
                KeyframeTrack {
                    CubicKeyframe(14, duration: 0.11)
                    CubicKeyframe(-11, duration: 0.14)
                    CubicKeyframe(7, duration: 0.14)
                    CubicKeyframe(-4, duration: 0.15)
                    CubicKeyframe(2, duration: 0.15)
                    CubicKeyframe(0, duration: 0.21)
                }
            }
            .contentShape(Rectangle())
            // Rings on touch-down, once per touch.
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !held else { return }
                    held = true
                    if !reduceMotion { rings += 1 }
                }
                .onEnded { _ in held = false })
            .accessibilityHidden(true)
            .task {
                try? await Task.sleep(for: ringAfter)
                if !reduceMotion { rings += 1 }
            }
    }
}
