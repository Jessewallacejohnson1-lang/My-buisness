//
//  ProfilePage.swift
//  Block Party — a profile's page, yours (the You tab, five-tabs 03) and a neighbour's, with
//  Instagram's own profile head (BP app references/profile-simple, you-tab 15, Jesse 2026-12-14): no
//  cover, the picture at the top left with the counts beside it, the name and the bio under it, then
//  two equal buttons (yours: Edit profile and Share profile; a neighbour's: where you stand and
//  Message). Under yours, Instagram's tab strip: Going (your Calendar and Agenda), Groups and Liked,
//  one at a time; under a neighbour's, Going as the Group page's "Coming up" date tiles and Groups,
//  each list in a white card. The top buttons are flat white circles. The text under the name is SF
//  Pro (`Font.apple`).
//
//  Going is per Event, never a person's agenda (friends spec, 2026-10-13): your own is your full
//  Calendar and Agenda, which only you see; a friend's only the Events you're both Going to, a
//  stranger's not at all.
//
//  Once read, the three counts show, a zero too ("0 followers"), so the columns never jump (Jesse,
//  you-tab 15). Every list is absent when its data is.
//

import SwiftUI

/// What one profile shows.
struct ProfileFace {
    var name: String
    var avatarUrl: String?
    var bio: String?
    var friends: Int?
    /// How many they follow (`get_profile`); nil until read, or from a server without the count.
    var following: Int?
    /// How many follow them (`get_profile`); nil until read, or from a server without the count.
    var followers: Int?
    /// The counts' read is out (a real account, no answer yet): their place holds a skeleton.
    var countsLoading = false
    var groups: [TownGroup] = []
    /// Your own page while you're in no Group: the Friends tab's first two Groups to join, under Start a group, with
    /// Join (BP app first-look 07). Empty on a neighbour's page.
    var toJoin: [TownGroup] = []
    /// The Going rows, soonest first; nil leaves the section out (a stranger, and your own page).
    var going: [DailyEvent]?
    /// Your own page with no bio: "+ Add bio" where the bio would be.
    var addsBio = false
    /// Their LinkedIn (BP app friends 10): yours, or theirs when you both picked Business & networking.
    var linkedin: URL?
    /// The time the Going rows' "Now" and start times are read at.
    var now = Date()
    /// A neighbour's color isn't known yet (`get_profile` is out): the glass keeps Block Party's fixed colour, so their
    /// photo never shows only to give way to their color (BP app backlog 133).
    var groundWaits = false

    /// The counts' parts, "24 friends", "9 following", "3 followers": three numbers at most, the
    /// same on every Profile (Jesse, 2026-11-17, BP app references/followers-count). A zero shows, as
    /// Instagram's does (Jesse, you-tab 15); an unknown (not read yet, or an older server) is left out.
    static func counts(friends: Int?, following: Int?, followers: Int?) -> [(number: Int, word: String)] {
        var parts: [(number: Int, word: String)] = []
        if let friends { parts.append((friends, friends == 1 ? "friend" : "friends")) }
        if let following { parts.append((following, "following")) }
        if let followers { parts.append((followers, followers == 1 ? "follower" : "followers")) }
        return parts
    }

    /// A neighbour's followers with your own Follow or Unfollow laid over `get_profile`'s number, so it moves the
    /// moment you tap, as a Place's does (break-it 23). `countsYou`: you followed them at that read, so the number
    /// already has you; nil when that isn't known, and the number shows as it was sent.
    static func followers(read: Int?, countsYou: Bool?, following: Bool) -> Int? {
        guard let read, let countsYou else { return read }
        return max(0, read + (following ? 1 : 0) - (countsYou ? 1 : 0))
    }

    /// The next plans of a list in the Calendar's order (`YouCalendar.going`): those not over
    /// yet, three at most.
    static func nextPlans(_ events: [DailyEvent], now: Date) -> [DailyEvent] {
        Array(events.filter { !$0.isOver(now) }.prefix(3))
    }

    /// A row's line: "Sat, Oct 31 · 9 AM", the Group page's words with the card's time.
    static func goingLine(_ event: DailyEvent, now: Date) -> String {
        [GroupPage.meetingLine(TownGroup.Meeting(what: "", day: Town.day(event.starts))), event.startTime(now: now)]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// Changes when a section comes or goes, so it fades rather than pops.
    fileprivate var shape: [Int] {
        [bio == nil ? 0 : 1, addsBio ? 1 : 0, linkedin == nil ? 0 : 1, friends ?? -1, following ?? -1, countsLoading ? 1 : 0, groups.count,
         going?.count ?? -1, toJoin.count]
    }
}

/// The agreed mock's sizes on a 402 pt phone (BP app references/profile-left, `SPEC.md` and
/// `make_mock.py`'s CSS): the picture on the left, the buttons beside it, no cover.
enum ProfileMetric {
    /// A picture on the left, a person's or (profile-left 03) a Place's logo: 80 pt, 20 pt from the
    /// side, Luma's, measured on both References.
    static let picture: CGFloat = 80
    static let pictureSide: CGFloat = 20
    /// A person's picture starts 56 pt under the safe area's top (Luma's 118 under a 62 pt safe area).
    static let pictureTop: CGFloat = 56
    /// The buttons beside the picture, at the right, 20 pt in (`pictureSide`): 36 pt drawn and 44 to
    /// the finger (the agent's pick; Luma's are 32), 10 pt apart. A capsule's words 16 pt in, its icon
    /// 7 pt after them; the round one's glyph 16 pt.
    static let side: CGFloat = 36
    static let sideGap: CGFloat = 10
    static let sidePad: CGFloat = 16
    /// At least 6 pt above and below its words, so it grows with large text (picked).
    static let sideTextPad: CGFloat = 6
    static let sideIconGap: CGFloat = 7
    static let sideGlyph: CGFloat = 16
    /// The round one's lift, the mock's: black at 8%, 4 pt down with a 16 pt blur (SwiftUI's radius is half).
    static let sideShadow: Double = 0.08
    static let sideBlur: CGFloat = 8
    static let sideDrop: CGFloat = 4
    /// At the largest text sizes, where they no longer fit beside it, they drop 12 pt under the picture
    /// (picked).
    static let sideUnder: CGFloat = 12
    /// The side buttons' middle, down the page: 27 pt under a cover's foot when the picture sits over one
    /// (a Place), else 13 pt above the picture's foot.
    static func sideMiddle(pictureTop: CGFloat, coverFoot: CGFloat?) -> CGFloat {
        coverFoot.map { $0 + picture / 2 - sideRise } ?? pictureTop + picture - sideRise
    }
    static let sideRise: CGFloat = 13
    /// How far the buttons reach under the picture's foot as drawn (5 pt): any further, as a capsule grows
    /// with large text, and the row grows with them, so they never cover the name.
    static let sideOverhang: CGFloat = side / 2 - sideRise

    /// The name 12 pt under the picture, Inter Tight SemiBold 26 a touch tight, the mock's -0.2.
    static let nameUnder: CGFloat = 12
    static let nameTracking: CGFloat = -0.2
    /// The bio 4 pt under the name, Apple 16 on 22: SF's own line at 16 is about 19, so 3 between lines.
    static let bioTop: CGFloat = 4
    static let bioLineSpacing: CGFloat = 3
    /// "+ Add bio": its 44 pt tap box 4 pt under the name.
    static let addBioTop: CGFloat = 4
    /// The counts beside the picture, Instagram's own profile (BP app references/profile-simple, Mobbin
    /// q09-1): three columns sharing the room right of the picture, 10 pt from it, each its number (Apple 17
    /// semibold) 2 pt over its word (Apple 15, grey), the mock's.
    static let countsGap: CGFloat = 10
    static let countWordGap: CGFloat = 2
    /// The LinkedIn pill under the bio (mock v3 `.lpill`): 34 pt tall, 12 in, its 18 pt logo; 44 to the finger.
    static let linkedinTop: CGFloat = 10
    static let linkedinPill: CGFloat = 34
    static let linkedinPad: CGFloat = 12
    static let linkedinLogo: CGFloat = 18
    /// Their skeleton while the read is out (picked): a block 12 pt tall where each number will be.
    static let countSkeletonHeight: CGFloat = 12
    /// The two equal buttons 14 pt under the bio, 8 pt apart: the Friends buttons' 36 pt with 12 pt corners
    /// (`RelationButtons.rowButton`), Instagram's Edit profile and Share profile (the mock's).
    static let buttonsTop: CGFloat = 14
    static let buttonsGap: CGFloat = 8
    /// Your tab strip 22 pt under the buttons, edge to edge, 46 pt tall: its 22 pt glyphs ink when picked, grey
    /// else; an ink line 1.5 pt tall under the picked third, over a 1 pt rule; the tab's page 18 pt under it (the
    /// mock's).
    static let tabsTop: CGFloat = 22
    static let tabHeight: CGFloat = 46
    static let tabGlyph: CGFloat = 22
    static let tabLine: CGFloat = 1.5
    static let tabRule: CGFloat = 1
    static let tabsToPage: CGFloat = 18

    /// A Place's logo disc keeps a 4 pt ring of the page's colour round it.
    static let ring: CGFloat = 4

    /// A list's title 28 pt under what's above it (picked); its white card 12 pt under the title,
    /// the rows 12 pt in from its sides and foot, the Agenda card's 0.5 pt hairline round it.
    static let sectionTop: CGFloat = 28
    static let cardTop: CGFloat = 12
    static let cardInset: CGFloat = 12
    static let cardLine: CGFloat = 0.5
    static let rowText: CGFloat = 3
    /// Posts (backlog 71): on glass the frosted cards 12 pt apart (the mock's `.list .card`); on white the Town feed's 8.
    static let postGap: CGFloat = 12
    /// The top circles, Hypelist's measured: 42 pt in a 44 pt tap box, 16 pt from the side, 8 pt
    /// apart, their tops at the safe area's top.
    static let glass: CGFloat = 42
    static let glassSide: CGFloat = 16
    static let glassGap: CGFloat = 8
    /// Between two tap boxes, so the circles sit `glassGap` apart.
    static let glassBoxGap: CGFloat = glassGap - (PageMetric.tapMin - glass)
    /// The glass over a Place's cover, the mock's CSS: white at 74% with a white rim at 70%, or black at
    /// 60% with a white rim at 16%, over the thin material, a 1 pt rim; each lifted by black at 12%, 2 pt
    /// down with a 10 pt blur (SwiftUI's radius is half of it).
    static let whiteGlass: Double = 0.74
    static let whiteRim: Double = 0.7
    static let darkGlass: Double = 0.6
    static let darkRim: Double = 0.16
    static let glassRim: CGFloat = 1
    static let glassShadow: Double = 0.12
    static let glassBlur: CGFloat = 5
    static let glassDrop: CGFloat = 2
}

/// Your page's four tabs, Instagram's grid and Tagged in BP's words (you-tab 15): Going opens first; Posts second
/// (backlog 71).
enum ProfileTab: CaseIterable {
    case going, posts, groups, liked

    /// What VoiceOver says for each; the strip itself shows glyphs only, as Instagram's.
    var label: String {
        switch self {
        case .going: "Going"
        case .posts: "Posts"
        case .groups: "Groups"
        case .liked: "Liked"
        }
    }
}

struct ProfilePage<Buttons: View, Row: View>: View {
    let face: ProfileFace
    /// Your own page: your full Calendar and Agenda, the Going tab, where a neighbour's page has
    /// its Going rows (five-tabs 03). Nil on a neighbour's, which has no tabs.
    var calendar: YouPage?
    /// Your own page: what you hearted, the Liked tab (it left Settings, you-tab 15).
    var liked: LikedList? = nil
    /// Their posts, newest first (backlog 71): your Posts tab, or the Posts section last on a neighbour's page.
    var posts: PostsRead? = nil
    /// Your own page, as a business account: your Place's row under the buttons (business-accounts 03).
    var business: YourBusinessRow? = nil
    /// Your own page: Add your LinkedIn under the buttons, while it's offered and you have none (onboarding-fixes 08).
    var linkedIn: AddLinkedInRow? = nil
    /// Your name opens Switch (`switchName`): your own page once a Place is yours (business-accounts 09).
    var canSwitch = false
    /// Your own page with no Groups, once they're read: Find Groups over Start a group, every Group to join (you-tab 16).
    var findGroups: (() -> Void)? = nil
    /// The flat white circles at the top (`ProfileGlassButton`): your ☰ (and an Owner's paper plane), or a
    /// neighbour's Back and •••.
    @ViewBuilder let buttons: () -> Buttons
    /// The equal buttons under the bio: your Edit profile and Share profile, or a neighbour's
    /// `RelationButtons` and Message.
    @ViewBuilder let row: () -> Row
    /// Your own page: Edit profile, from "+ Add bio"; nil on a neighbour's.
    var edit: (() -> Void)? = nil
    /// A row's tap: the page that holds this one pushes the Event or the Group page.
    var openEvent: (FeedCardItem) -> Void = { _ in }
    var openGroup: (TownGroup) -> Void = { _ in }
    /// Your own page: a tap on a count opens that list; nil leaves it plain.
    var openFriends: (() -> Void)? = nil
    var openFollowing: (() -> Void)? = nil
    var openFollowers: (() -> Void)? = nil
    /// Your own page: Start a group, the last row of Groups (BP app start-a-group 02); nil on a neighbour's.
    var startGroup: (() -> Void)? = nil
    /// Your own page once a Place is yours: a tap on your name opens Switch (business-accounts 09).
    var switchName: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A page on glass (BP app backlog 92): a neighbour's, their color's fall or their photo blurred under it; yours
    /// once you picked a color (backlog 133). Nil on your own white one.
    @Environment(\.pageGlass) private var glass
    /// What you took out or deleted, which leaves the Posts too.
    @Environment(TownFeed.self) private var feed: TownFeed?
    @Namespace private var zoom
    @Namespace private var tabLine
    /// Your page's open tab: Going on every open of the app (picked), a tap away from the others.
    @State private var tab: ProfileTab = .going

    private var nameText: some View {
        Text(face.name)
            .font(.displaySemi(26))
            .tracking(ProfileMetric.nameTracking)
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
    @State private var showingPhoto = false

    /// The words: ink on white, white on glass; the grey ones white at the glass's share.
    private var ink: Color { glass?.ink ?? Hue.ink }
    private var sub: Color { glass?.subInk ?? Hue.inkSecondary }
    /// A date tile's and a Group's square.
    private var tileFill: Color { glass.tile }
    /// The photo under the glass: none while a color is the ground, or may yet be.
    private var groundPicture: URL? {
        glass?.color != nil || face.groundWaits ? nil : face.avatarUrl.flatMap(URL.init(string:))
    }

    private typealias Event = EventPage.Metric
    private typealias Sizes = GroupPage.Metric

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                head

                business

                if let linkedIn { linkedIn.transition(.opacity) }

                if let calendar {
                    tabStrip
                    // A tap swaps the page under the strip at once; only the strip's line travels. Going stays
                    // built under the others, folded to nothing, so its picked day, its fold and its reads (your
                    // Groups' among them) carry on, as Instagram's grid keeps its place.
                    let going = tab == .going
                    // Edge to edge: the Calendar keeps Lapse's 18.5 pt sides, and the Agenda swipes across the
                    // whole width. The weekdays 18 pt under the strip (the mock's), the Calendar's own 12 in it.
                    calendar
                        .padding(.horizontal, -ProfileMetric.pictureSide)
                        .padding(.top, ProfileMetric.tabsToPage - YouMetric.calendarTop)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: going ? nil : 0, alignment: .top)
                        // Unclipped, so the Agenda's shadows stay whole; folded, it's see-through and takes no touch.
                        .opacity(going ? 1 : 0)
                        .allowsHitTesting(going)
                        .accessibilityHidden(!going)
                        .animation(nil, value: tab)
                    Group {
                        switch tab {
                        case .going:
                            EmptyView()
                        case .posts:
                            if let posts { postsTab(posts) }
                        case .groups:
                            if let findGroups, face.groups.isEmpty {
                                // Liked's empty line and Find button, then Start a group and Groups to join.
                                emptyLine("No groups yet")
                                FindButton(title: "Find groups", action: findGroups)
                                    .padding(.horizontal, YouMetric.findSide - ProfileMetric.pictureSide)
                                    .padding(.top, AgendaMetric.findAbove)
                                groupsCard(top: YouMetric.emptyLine)
                            } else {
                                groupsCard(top: ProfileMetric.tabsToPage)
                            }
                        case .liked:
                            liked
                                .padding(.horizontal, -ProfileMetric.pictureSide)
                                .padding(.top, ProfileMetric.tabsToPage)
                        }
                    }
                    .transition(.identity)
                } else {
                    if let going = face.going, !going.isEmpty {
                        section("Going")
                        card {
                            ForEach(going) { event in
                                Button { openEvent(event.item) } label: { goingRow(event) }
                                    .buttonStyle(.press(.squish))
                                    .padding(.top, Sizes.rowTop)
                            }
                        }
                    }

                    if !face.groups.isEmpty {
                        section("Groups")
                        groupsCard(top: ProfileMetric.cardTop)
                    }

                    // Last, and only once there's one you may see (a Friends post only for their friends).
                    if let posts, !posts.shown(feed).isEmpty || posts.failed {
                        section("Posts")
                        postList(posts, top: ProfileMetric.cardTop)
                    }
                }
            }
            .padding(.horizontal, ProfileMetric.pictureSide)
            .padding(.top, ProfileMetric.pictureTop)
            .padding(.bottom, Event.contentBottom)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: face.shape)
        }
        .background {
            if let glass {
                GlassGround(picture: groundPicture, color: glass.color)
            } else {
                Hue.paper.ignoresSafeArea()
            }
        }
        .modifier(ClockBand(on: glass != nil, picture: groundPicture, color: glass?.color))
        // Outside the scroll, so the buttons stay put; read first by VoiceOver, as they sit. The
        // circles' tops at the safe area's, 16 pt from the sides; their tap boxes reach 1 pt past.
        .overlay(alignment: .top) {
            buttons()
                .padding(.horizontal, ProfileMetric.glassSide - (PageMetric.tapMin - ProfileMetric.glass) / 2)
                .padding(.top, -(PageMetric.tapMin - ProfileMetric.glass) / 2)
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
        .toolbar(.hidden, for: .navigationBar)
        // Your Posts read each time the tab opens, and again once a post you sent is up.
        .task(id: tab == .posts ? "posts " + (PostOutbox.shared.justPosted ?? "") : nil) {
            if tab == .posts, calendar != nil { await posts?.load() }
        }
        .fullScreenCover(isPresented: $showingPhoto) {
            ProfilePhotoView(url: face.avatarUrl.flatMap(URL.init(string:)), name: face.name)
                .navigationTransition(.zoom(sourceID: "photo", in: zoom))
        }
    }

    // MARK: The head

    /// Instagram's own profile head: the picture at the left with the counts beside it, then the name, the bio
    /// or "+ Add bio", and the equal buttons, all on the left.
    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: ProfileMetric.countsGap) {
                photo
                counts
            }

            Group {
                if canSwitch {
                    // Facebook's name with an arrow: a tap opens Switch.
                    Button(action: switchName) {
                        HStack(spacing: 6) {
                            nameText
                            SwitchArrow()
                        }
                        .frame(minHeight: PageMetric.tapMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityHint("Switch accounts")
                } else {
                    nameText
                }
            }
            .padding(.top, ProfileMetric.nameUnder)

            if let bio = face.bio {
                Text(bio)
                    .font(.apple(16))
                    .lineSpacing(ProfileMetric.bioLineSpacing)
                    .foregroundStyle(glass == nil ? Hue.ink : Hue.glassInk.opacity(GlassMetric.bio))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, ProfileMetric.bioTop)
            } else if face.addsBio, let edit {
                // Nextdoor's "Add bio", where the bio will be.
                Button(action: edit) {
                    Label("Add bio", systemImage: "plus")
                        .font(.apple(15, weight: .semibold))
                        .foregroundStyle(sub)
                        .frame(minHeight: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .padding(.top, ProfileMetric.addBioTop)
            }

            if let link = face.linkedin { linkedinPill(link) }

            HStack(spacing: ProfileMetric.buttonsGap) { row() }
                .padding(.top, ProfileMetric.buttonsTop)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Your tab strip, Instagram's: four glyphs edge to edge, the picked one ink with the line under it, which
    /// slides to the next on a tap. Taps only, so the Agenda keeps its sideways swipe (Jesse, you-tab 15).
    private var tabStrip: some View {
        HStack(spacing: 0) {
            ForEach(ProfileTab.allCases, id: \.self) { item in
                Button {
                    guard tab != item else { return }
                    Haptics.selection()
                    withAnimation(reduceMotion ? nil : Motion.smooth) { tab = item }
                } label: {
                    tabGlyph(item)
                        .foregroundStyle(tab == item ? ink : sub)
                        .frame(maxWidth: .infinity, minHeight: ProfileMetric.tabHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                // Outside the press, so the line holds still while the glyph squishes.
                .overlay(alignment: .bottom) {
                    if tab == item {
                        ink
                            .frame(height: ProfileMetric.tabLine)
                            .matchedGeometryEffect(id: "line", in: tabLine)
                    }
                }
                .accessibilityLabel(item.label)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .background(alignment: .bottom) { glass.rule.frame(height: ProfileMetric.tabRule) }
        .padding(.horizontal, -ProfileMetric.pictureSide)
        .padding(.top, ProfileMetric.tabsTop)
    }

    @ViewBuilder
    private func tabGlyph(_ item: ProfileTab) -> some View {
        switch item {
        case .going: Image(systemName: "calendar").font(.glyph(ProfileMetric.tabGlyph))
        // Apple's speech bubble with lines, the mock's.
        case .posts: Image(systemName: "text.bubble").font(.glyph(ProfileMetric.tabGlyph))
        // Search's group icon, as a Group with no logo shows.
        case .groups: Image(systemName: "person.2").font(.glyph(ProfileMetric.tabGlyph))
        // The app's own heart, as the Liked row had it.
        case .liked: FeedActionGlyphView(glyph: .heart, size: ProfileMetric.tabGlyph)
        }
    }

    /// Your Posts tab: your post still in its check on top, as on Town, then your posts as the Town feed draws them.
    /// Nothing while it first reads; "No posts yet" on an empty answer.
    @ViewBuilder private func postsTab(_ posts: PostsRead) -> some View {
        let sending = PostOutbox.shared.sent.flatMap { sent in
            sent.asPlace || posts.shown(feed).contains { $0.id == sent.id } ? nil : sent
        }
        if let sending {
            // Its tap reopens New post from Town; here it only shows the post on its way, so it takes no touch.
            PostingPostCard(sent: sending) {}
                .allowsHitTesting(false)
                .padding(.horizontal, -ProfileMetric.pictureSide)
                .padding(.top, ProfileMetric.tabsToPage)
        }
        if sending == nil, posts.posts?.isEmpty == true, !posts.failed {
            emptyLine("No posts yet")
        } else {
            postList(posts, top: sending == nil ? ProfileMetric.tabsToPage : TownFeedMetric.cardGap)
        }
    }

    /// The posts edge to edge, as the Town feed's (the cards keep its 8 pt sides, or 20 on glass); a failed read
    /// with none to show says so.
    @ViewBuilder private func postList(_ posts: PostsRead, top: CGFloat) -> some View {
        let shown = posts.shown(feed)
        if shown.isEmpty && posts.failed {
            SectionFailedLine(side: 0, ink: ink, lineInk: sub) { await posts.load() }
                .padding(.top, ProfileMetric.tabsToPage + YouMetric.emptyLine)
        } else {
            PostRows(posts: shown, spacing: glass == nil ? TownFeedMetric.cardGap : ProfileMetric.postGap)
                .environment(\.postsOf, posts.person)
                .padding(.horizontal, -ProfileMetric.pictureSide)
                .padding(.top, top)
        }
    }

    /// A tab's or section's line when it has nothing: Groups' "No Groups yet".
    private func emptyLine(_ words: String) -> some View {
        Text(words)
            .font(.sans(15))
            .foregroundStyle(sub)
            .frame(maxWidth: .infinity)
            .padding(.top, ProfileMetric.tabsToPage + YouMetric.emptyLine)
    }

    /// Your Groups, Start a group and, until you're in one, Groups to join; a neighbour's Groups.
    private func groupsCard(top: CGFloat) -> some View {
        card(top: top) {
            ForEach(face.groups) { group in
                Button { openGroup(group) } label: { groupRow(group) }
                    // A logo or the glyph keeps its squish (framed-card 04).
                    .buttonStyle(.press(YouGroupPicture.isPhoto(group, placePhoto: true) ? .picture(corner: 0) : .squish))
                    .padding(.top, Sizes.rowTop)
            }
            if let startGroup {
                StartGroupRow(tile: Sizes.tile, corner: Sizes.tileCorner, font: .apple(16, weight: .semibold),
                              action: startGroup)
                    .padding(.top, Sizes.rowTop)
                ForEach(face.toJoin) { group in
                    GroupJoinRow(group: group, tile: Sizes.tile, corner: Sizes.tileCorner,
                                 font: .apple(16, weight: .semibold), side: 0, height: nil)
                        .padding(.top, Sizes.rowTop)
                }
            }
        }
    }

    /// LinkedIn's logo alone in a grey pill (LinkedIn's rules: never beside words). A tap opens their page in
    /// LinkedIn's app, else the in-app browser.
    private func linkedinPill(_ link: URL) -> some View {
        Button {
            Haptics.light()
            Task {
                if await !UIApplication.shared.open(link, options: [.universalLinksOnly: true]) { InAppBrowser.open(link) }
            }
        } label: {
            Image("LinkedInBug")
                .resizable()
                .scaledToFit()
                .frame(width: ProfileMetric.linkedinLogo, height: ProfileMetric.linkedinLogo)
                .padding(.horizontal, ProfileMetric.linkedinPad)
                .frame(height: ProfileMetric.linkedinPill)
                .background {
                    if glass != nil {
                        // Frosted on glass, as Friends and Message are (BP app backlog 92).
                        Capsule().fill(Hue.glassInk.opacity(GlassMetric.button))
                            .overlay { Capsule().strokeBorder(Hue.glassInk.opacity(GlassMetric.buttonRim), lineWidth: GlassMetric.rim) }
                    } else {
                        Capsule().fill(Hue.linkedInPill)
                    }
                }
                .frame(minHeight: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .padding(.top, ProfileMetric.linkedinTop - (PageMetric.tapMin - ProfileMetric.linkedinPill) / 2)
        .padding(.bottom, -(PageMetric.tapMin - ProfileMetric.linkedinPill) / 2)
        .accessibilityLabel("\(face.name)'s LinkedIn")
        .accessibilityHint("Opens LinkedIn")
    }

    /// The circle at the left. A tap opens it whole; it drags down to close.
    private var photo: some View {
        Button {
            Haptics.light()
            showingPhoto = true
        } label: {
            Avatar(avatarUrl: face.avatarUrl, size: ProfileMetric.picture, outlined: true)
        }
        .buttonStyle(.press(.squish))
        .disabled(face.avatarUrl == nil)
        // No photo to open: the blank picture says nothing, so VoiceOver skips it, never "dimmed".
        .accessibilityHidden(face.avatarUrl == nil)
        .matchedTransitionSource(id: "photo", in: zoom)
        .accessibilityLabel("\(face.name)'s photo")
        .accessibilityHint(face.avatarUrl == nil ? "" : "Opens it larger")
    }

    /// The counts beside the picture, or their skeleton while the read is out, in one place, cross-fading, so
    /// nothing under them moves when they land (docs/rules/design.md, "Loading"). A failed read or the quiet
    /// account: the room stays empty.
    private var counts: some View {
        let counts = ProfileFace.counts(friends: face.friends, following: face.following, followers: face.followers)
        return ZStack {
            if !counts.isEmpty {
                countColumns(counts).transition(.opacity)
            } else if face.countsLoading {
                countsSkeleton.transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        // Beside an 80 pt picture three words fit only up to the largest standard size (picked).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// Instagram's columns: each count its number over its word, sharing the room evenly. On your own page each
    /// opens its list, one button each to VoiceOver; on a neighbour's each reads as one line. Each is known by
    /// its word, so a count that arrives slides the others over.
    private func countColumns(_ counts: [(number: Int, word: String)]) -> some View {
        HStack(spacing: 0) {
            ForEach(counts, id: \.word) { part in
                let column = countColumn(number: Text("\(part.number)"), word: part.word)
                    .frame(maxWidth: .infinity, minHeight: PageMetric.tapMin)
                if let open = opens(part.word) {
                    Button(action: open) { column.contentShape(Rectangle()) }
                        .buttonStyle(.press(.squish))
                        .accessibilityLabel("\(part.number) \(part.word)")
                } else {
                    column
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(part.number) \(part.word)")
                }
            }
        }
    }

    private func countColumn(number: Text, word: String) -> some View {
        VStack(spacing: ProfileMetric.countWordGap) {
            number
                .font(.apple(17, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(ink)
            Text(word)
                .font(.apple(15))
                .foregroundStyle(sub)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    /// The list a count opens: your friends, your follows and your followers, on your own page only.
    private func opens(_ word: String) -> (() -> Void)? {
        switch word {
        case "friend", "friends": openFriends
        case "following": openFollowing
        case "follower", "followers": openFollowers
        default: nil
        }
    }

    /// The counts' place while their read is out: the three columns with a short block where each number will
    /// be, the words already there, so the columns that land take exactly this room.
    private var countsSkeleton: some View {
        HStack(spacing: 0) {
            ForEach(["friends", "following", "followers"], id: \.self) { word in
                countColumn(number: Text(verbatim: "24"), word: word)
                    .overlay(alignment: .top) {
                        SkeletonBlock(cornerRadius: ProfileMetric.countSkeletonHeight / 2,
                                      color: glass == nil ? Hue.onboardingField : tileFill)
                            .frame(width: 2 * ProfileMetric.picture / 5, height: ProfileMetric.countSkeletonHeight)
                            .padding(.top, ProfileMetric.countSkeletonHeight / 2)
                    }
                    .frame(maxWidth: .infinity, minHeight: PageMetric.tapMin)
            }
        }
        .shimmering()
        .accessibilityHidden(true)
    }

    /// A list's title, the Event page's About: Font Dubai 20.
    private func section(_ title: String) -> some View {
        Text(title)
            .font(.display(20))
            .foregroundStyle(ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, ProfileMetric.sectionTop)
    }

    /// A list's rows in a white card on the grey, the Agenda card's: its corners, shadow and hairline.
    private func card<Rows: View>(top: CGFloat = ProfileMetric.cardTop, @ViewBuilder _ rows: () -> Rows) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) { rows() }
            .padding(.horizontal, ProfileMetric.cardInset)
            .padding(.bottom, ProfileMetric.cardInset)
            .background {
                if glass != nil {
                    // Frosted on glass: white at 10%, a white rim at 18%, no lift.
                    shape.fill(Hue.glassInk.opacity(GlassMetric.card))
                        .overlay { shape.strokeBorder(Hue.glassInk.opacity(GlassMetric.cardRim), lineWidth: ProfileMetric.cardLine) }
                } else {
                    shape.fill(Hue.surface)
                        .modifier(CardShadow())
                        .overlay { shape.strokeBorder(Hue.hairline, lineWidth: ProfileMetric.cardLine) }
                }
            }
            .padding(.top, top)
    }

    /// The Group page's date tile ("OCT" over "31"), then the Event and when.
    private func goingRow(_ event: DailyEvent) -> some View {
        let tile = GroupPage.tile(Town.day(event.starts))
        return HStack(spacing: Sizes.rowGap) {
            VStack(spacing: 0) {
                Text(tile.month)
                    .font(.apple(11, weight: .semibold))
                    .foregroundStyle(glass == nil ? Hue.inkSecondary : Hue.glassMonth)
                Text(tile.day)
                    .font(.apple(20, weight: .semibold))
                    .foregroundStyle(ink)
                    .monospacedDigit()
            }
            .frame(width: Sizes.tile, height: Sizes.tile)
            .background(tileFill, in: RoundedRectangle(cornerRadius: Sizes.tileCorner, style: .continuous))
            .accessibilityHidden(true)
            rowWords(event.item.title) {
                Text(ProfileFace.goingLine(event, now: face.now))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The group's logo on its backdrop, else its starter's photo, else where it meets, else Search's group icon, in the
    /// date tile's square; its count from 3 members, as on Friends (first-look 04, 11).
    private func groupRow(_ group: TownGroup) -> some View {
        HStack(spacing: Sizes.rowGap) {
            tileFill
                .overlay { YouGroupPicture(group: group, placePhoto: true) }
                .frame(width: Sizes.tile, height: Sizes.tile)
                .pictureGrows()
                .clipShape(RoundedRectangle(cornerRadius: Sizes.tileCorner, style: .continuous))
                // Asks to join waiting on a Group you run (start-a-group 03): the quiet yellow dot.
                .overlay(alignment: .topTrailing) {
                    if (group.requests ?? 0) > 0 { UnreadDot(ring: Hue.surface, inkRight: 4, inkTop: 4) }
                }
                .accessibilityHidden(true)
            rowWords(group.name) {
                if group.memberCount >= GroupJoinRow.countFrom, let members = GroupPage.membersText(group.memberCount) {
                    Text(members)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func rowWords<Line: View>(_ title: String, @ViewBuilder line: () -> Line) -> some View {
        VStack(alignment: .leading, spacing: ProfileMetric.rowText) {
            Text(title)
                .font(.apple(16, weight: .semibold))
                .foregroundStyle(ink)
                .multilineTextAlignment(.leading)
            line()
                .font(.apple(13))
                .foregroundStyle(sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// The photo whole, on black, from a tap on the round one; it drags down to close (Apple's zoom).
private struct ProfilePhotoView: View {
    let url: URL?
    let name: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let url {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height)
                    ZStack {
                        // The round photo's bitmap, already decoded at its size, stands in
                        // until the whole one lands, so the zoom never opens on black.
                        FeedCardURLPhoto(url: url, loadingFill: Hue.ink)
                            .frame(width: ProfileMetric.picture, height: ProfileMetric.picture)
                            .scaleEffect(side / ProfileMetric.picture)
                        FeedCardURLPhoto(url: url, loadingFill: .clear)
                            .frame(width: side, height: side)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
                .accessibilityElement()
                .accessibilityLabel("\(name)'s photo")
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Close")
            .padding(.trailing, EventPage.Metric.inset - (PageMetric.tapMin - EventPage.Metric.button) / 2)
        }
    }
}

/// A button beside a Place's logo (profile-left), drawn 36 pt tall (taller only with large text) and 44 to
/// the finger, with round ends, as wide as its words, 16 pt in: white words on ink (Post, Follow), or
/// `light`, ink words on white with a hairline round it (Waiting for approval, Following), the mock's `.bk`
/// and `.wt`.
struct SideCapsule<Content: View>: View {
    var light = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: ProfileMetric.sideIconGap) { content() }
            .font(.displaySemi(15))
            .foregroundStyle(light ? Hue.ink : Hue.surface)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, ProfileMetric.sidePad)
            // Taller with the text at the largest sizes, never cut.
            .padding(.vertical, ProfileMetric.sideTextPad)
            .frame(minHeight: ProfileMetric.side)
            .background {
                Capsule()
                    .fill(light ? Hue.surface : Hue.ink)
                    .overlay { if light { Capsule().strokeBorder(Hue.hairline, lineWidth: ProfileMetric.glassRim) } }
            }
            .contentShape(TapArea())
    }
}

/// The round button beside the picture: an ink glyph on a white disc with a hairline and a soft lift,
/// 36 pt drawn and 44 to the finger. A Place's map (profile-left 03).
struct SideCircle<Glyph: View>: View {
    @ViewBuilder let glyph: () -> Glyph

    var body: some View {
        glyph()
            .font(.glyph(ProfileMetric.sideGlyph, weight: .semibold))
            .foregroundStyle(Hue.ink)
            .frame(width: ProfileMetric.side, height: ProfileMetric.side)
            .background {
                Circle()
                    .fill(Hue.surface)
                    .overlay { Circle().strokeBorder(Hue.hairline, lineWidth: ProfileMetric.glassRim) }
                    .shadow(color: .black.opacity(ProfileMetric.sideShadow), radius: ProfileMetric.sideBlur,
                            y: ProfileMetric.sideDrop)
            }
            .contentShape(TapArea())
    }
}

/// A round button at the top of a page, Hypelist's (BP app references/profile-middle): a 42 pt circle in
/// a 44 pt tap box. On a Profile (profile-left 01) and a Place with no photo it is `flat`: solid white with
/// a hairline. Over a Place's cover it is glass: white glass carries an ink glyph, dark glass (•••) a white one. A tint over the thin material, as the Event page's `EventGlassButton`, not
/// Liquid Glass: neither may change with the photo under it (taste.md, "Chrome over content"; Liquid
/// Glass went dark over a dark photo, `EventPage.circleButton`). Both pin the material's light scheme,
/// whatever the phone's mode: the dark one's black tint over the dark material came out nearly solid
/// black, where the mock's black at 60% lets the photo through.
struct ProfileGlassButton<Glyph: View>: View {
    let glyph: Glyph
    let label: String
    var dark = false
    var flat = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ProfileGlassCircle(glyph: glyph, dark: dark, flat: flat)
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(label)
    }
}

/// The glass circle in its 44 pt tap box, alone, so a menu's label draws it too (a place's •••, place-pages
/// 11). `flat`: on a page with no photo under it, solid white with a hairline round it, the mock's.
struct ProfileGlassCircle<Glyph: View>: View {
    let glyph: Glyph
    var dark = false
    var flat = false
    /// On a page on glass (a neighbour's, BP app backlog 92) a `flat` one is frosted instead: white at 16% over the thin
    /// material, a 1 pt white rim at 26%, a white glyph, no lift.
    @Environment(\.pageGlass) private var glass

    private var frosted: Bool { flat && glass != nil }

    var body: some View {
        glyph
            .font(.glyph(17, weight: .semibold))
            .foregroundStyle(dark || frosted ? Hue.glassInk : Hue.ink)
            .frame(width: ProfileMetric.glass, height: ProfileMetric.glass)
            // Over a pressed cover it dims with the page (the Picture press).
            .dimsOverPicture()
            .background {
                if frosted {
                    Circle()
                        .fill(Hue.glassInk.opacity(GlassMetric.circle))
                        // The material's dark look, so it frosts the dark page rather than greying it.
                        .background(.ultraThinMaterial, in: Circle())
                        .environment(\.colorScheme, .dark)
                        .overlay { Circle().strokeBorder(Hue.glassInk.opacity(GlassMetric.circleRim), lineWidth: GlassMetric.rim) }
                } else if flat {
                    Circle()
                        .fill(Hue.surface)
                        .overlay { Circle().strokeBorder(Hue.hairline, lineWidth: ProfileMetric.glassRim) }
                        .shadow(color: .black.opacity(ProfileMetric.glassShadow), radius: ProfileMetric.glassBlur,
                                y: ProfileMetric.glassDrop)
                } else {
                    Circle()
                        .fill(dark ? Color.black.opacity(ProfileMetric.darkGlass) : Color.white.opacity(ProfileMetric.whiteGlass))
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay {
                            Circle().strokeBorder(.white.opacity(dark ? ProfileMetric.darkRim : ProfileMetric.whiteRim),
                                                  lineWidth: ProfileMetric.glassRim)
                        }
                        .shadow(color: .black.opacity(ProfileMetric.glassShadow), radius: ProfileMetric.glassBlur,
                                y: ProfileMetric.glassDrop)
                }
            }
            .environment(\.colorScheme, .light)
            .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
            .contentShape(Rectangle())
    }
}

/// A page on glass lays its ground under the clock too, so iOS inks it white (`glassClockBand`).
private struct ClockBand: ViewModifier {
    let on: Bool
    let picture: URL?
    let color: OnboardingColor?

    func body(content: Content) -> some View {
        if on { content.glassClockBand(picture, color: color) } else { content }
    }
}
