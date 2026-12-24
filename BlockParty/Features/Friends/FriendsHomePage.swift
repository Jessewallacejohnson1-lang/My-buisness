//
//  FriendsHomePage.swift
//  Block Party — the Friends page and a neighbour's page (BP app docs/plans/friends, tickets
//  02, 03 and 04). Since 2026-11-01 the Friends page is a tab (BP app
//  docs/plans/five-tabs, ticket 02; mock https://claude.ai/artifact/29BVrCrrQ3WeWhS3egMozR): on
//  top the wordmark, Messages' plane and the Town's logo over the Week, which came from the
//  Block Party tab when it left (five-tabs 17, `FriendsTop.swift`). Since friends 11 the tab is three pills under its
//  top (`FriendsPills.swift`): Chats, the Friends page and Going chats. The Friends page: the Week, Friends are going
//  as cards with Message, the friend requests line, Your friends with Message, Groups (yours, then Groups to join),
//  Suggested for you and the ways-in card. The page Search's People title pushed keeps Search's field and the rows.
//  Typing finds neighbours by name; a name opens their page; one button on every row and
//  page follows where the two of you stand (`FriendsBook`).
//
//  Reference: Facebook's Friends screens (BP app references/friends): the friends-list row
//  measured at a 60pt photo, 12pt gap, 17pt semibold name, 76pt apart. Mock Jesse said yes
//  to on 2026-10-13: https://claude.ai/artifact/YW9WezLabBwQDBmmUKW8wN
//

import SwiftUI

extension FriendsMetric {
    /// Facebook's friends-list photo, measured; its row is 76 (`row`).
    static let neighborFace: CGFloat = 60
    static let resultsTop: CGFloat = 8
    static let noteTop: CGFloat = 18
    /// Stand-in rows while a search is asked, and how wide their name bar is.
    static let loadingRows = 3
    static let loadingName: CGFloat = 140
    static let loadingLine: CGFloat = 14

    // Ticket 03, off Facebook's Find friends and people search (BP app references/friends,
    // 375pt frames at 1:1): a 92pt request photo, 36pt buttons 8pt apart, 20pt bold section
    // titles, a 28pt face on the accepted line.
    static let requestFace: CGFloat = 92
    static let requestPad: CGFloat = 8
    static let button: CGFloat = 36
    static let buttonGap: CGFloat = 8
    static let buttonTop: CGFloat = 6
    static let buttonPad: CGFloat = 14
    static let resultPad: CGFloat = 10
    static let resultNameTop: CGFloat = 4
    static let sectionTop: CGFloat = 16
    static let sectionBottom: CGFloat = 8
    static let acceptedFace: CGFloat = 28
    static let acceptedPad: CGFloat = 12

    // Five-tabs 02, from the mock Jesse said yes to (rounds 1 to 3) and the parts it reuses.
    /// Friends are going looks this many days ahead, today included: You's three weeks.
    static let goingDays = 21
    /// Your friends and Groups to join show this many before See all (Facebook's lists). PICKED.
    static let friendsShown = 5
    static let groupsShown = 5
    /// A Group to join: its picture in a 56pt square with 12pt corners (the Group page's date
    /// tile's corner), the row as tall as a friend's, Join a 32pt pill (Follow's list size,
    /// taste buttons-and-pills 2026-10-19) in the charcoal of Join group.
    static let groupTile: CGFloat = 56
    static let groupTileRadius: CGFloat = 12
    static let joinPill: CGFloat = 32
    /// A Group just joined holds its Joined this long before it moves up into your row:
    /// Attend's hold (taste buttons-and-pills 2026-10-19).
    static let joinedHold: Duration = .milliseconds(750)
    /// Join's words in from each end: the pill's Club size (`MeetupPillStyle.sidePadding`).
    static let joinSide: CGFloat = 16
    /// "Groups to join" under your own Groups: 13pt grey, 6pt over the rows.
    static let subTop: CGFloat = 10
    static let subBottom: CGFloat = 6
    /// Ticket 04: Facebook's ••• on a friend's row ends 20pt from the screen's edge
    /// (fb-requests-4, 375pt at 1:1); its 44pt target leaves this much past it.
    static let moreTrail: CGFloat = 7
    /// The check before "Friends" on its button. (picked)
    static let iconGap: CGFloat = 6
}

struct FriendsHomePage: View {
    /// The Friends tab, the root of its tab: no back chevron, room under it for the tab bar.
    /// False on the page Search's People title still pushes (until five-tabs 04).
    var tab = false
    /// The session's, read here rather than worked out in the shell (codebase-health-4 04).
    @Environment(TownFeed.self) private var townFeed
    @Environment(EventCalendarModel.self) private var calendar
    @Environment(Opener.self) private var shell
    @EnvironmentObject private var auth: AuthStore
    @Environment(FriendsBook.self) private var book
    @Environment(ChatBook.self) private var chats
    /// The Town's Groups, each saying whether you're in it (`get_groups`).
    @Environment(GroupsModel.self) private var townGroups
    @Environment(RealLifeActions.self) private var actions
    /// Your Going, for Going chats (`RootView`'s).
    @Environment(YouModel.self) private var you
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var search = NeighborSearch()
    /// The pill tapped, or the one the tab opened on once your chats were read; nil until then (`shownPill`).
    @State private var pill: FriendsPill?
    /// This visit opened on Friends for something new there (BP app break-it 19). `pill` keeps the tab it turned
    /// from, so the next visit opens as before.
    @State private var turned = false
    /// A link asked for this visit's tab (`askFriendsTab`): it opens there, whatever waits on Friends.
    @State private var asked = false
    /// This page is the one on screen: its tab is, and no pushed page covers it (`onScreen`).
    @State private var onScreen = false
    @Environment(\.tabOnScreen) private var tabOnScreen
    /// Whether the last read of your chats found one (`shownPill`).
    @AppStorage("friends.hadChats") private var hadChats = false
    /// + New chat's sheet.
    @State private var newChat = false
    /// The list's width, for the faces and photos it reads ahead.
    @State private var width: CGFloat = 0
    @State private var words = Self.debugWords
    /// The large title has gone under the bar: the bar shows the small one.
    @State private var titleUnder = false
    /// The tab's top (BlockParty. and the Town's logo): gone as you scroll down, back as you scroll up (`TownBarRules`).
    @State private var topHidden = false
    @State private var topFloating = false
    @State private var topAnchor: CGFloat = 0
    /// How far the scroll has carried the top out, up to its height, before the rule takes over.
    @State private var topTravel: CGFloat = 0
    @State private var mastheadHeight: CGFloat = 0
    /// How far the tab has scrolled, held only up to `FriendsMetric.edgeFade`: the clock's frosted edge comes in over it.
    @State private var scrolled: CGFloat = 0
    /// Groups just joined, still in Groups to join showing Joined until `joinedHold` is up.
    @State private var holding: Set<String> = []
    /// The programs you starred, their tabs after Going chats (friends 18).
    @State private var starred = StarredPrograms()
    /// The Town's Community stories, for the Community tab (friends 23).
    @State private var community = CommunityStories()
    /// What's typed in Find Groups! (friends 18).
    @State private var groupWords = ""
    /// Start a group's sheet (BP app start-a-group 02).
    @State private var starting = LaunchFlags.value(.startGroup) != nil
    /// Opens the new Group's page on the shell's stack once the sheet is down.
    @Environment(\.hostOpener) private var opener

    /// The tab on screen: the one tapped; before that, Chats while your chats are read and once there's one, else
    /// Groups (no account, or no chats; friends 16).
    private var shownPill: FriendsPill { turned ? .friends : restingPill }

    /// `shownPill` before a visit's turn to Friends.
    private var restingPill: FriendsPill {
        // A program unstarred since its tab was tapped: Groups, where the rest of what you belong to is.
        if let pill { return tabs.contains(pill) ? pill : .groups }
        guard book.hasAccount() else { return .groups }
        // While they're read, the page the last read opened on, so a neighbour with no chats isn't moved off Chats.
        guard chats.chats != nil else { return hadChats ? .chats : .groups }
        return chats.messages.isEmpty ? .groups : .chats
    }

    private var tabs: [FriendsPill] { FriendsPill.tabs(starred: starred.ids) }

    /// The Friends page is on screen, with its friend requests and accepted lines: always on the pushed page.
    private var showsFriends: Bool { !tab || shownPill == .friends }

    /// A picture tab tapped or asked for: this visit stays on it.
    private func choose(_ chosen: FriendsPill) {
        pill = chosen
        turned = false
    }

    private var typing: Bool { !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /// What the search found, less anyone you just blocked.
    private var found: NeighborSearch.State { book.visible(search.state) }

    var body: some View {
        // Worked out once a draw: the rows, the empty check and the animation all read them.
        let groups = self.groups, going = self.going
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if tab {
                        // The top and the picture tabs sit over the list (`tabTop`), so the top can leave as you scroll.
                        switch shownPill {
                        case .chats: ChatsList()
                        case .going:
                            TimelineView(.everyMinute) { context in
                                GoingChatsList(going: GoingSection.events(model: you, actions: actions, now: context.date)) {
                                    shell.open(.calendar(DailyWeek.days(from: DailyClock.now(Date()))[0].start))
                                }
                            }
                        case .friends:
                            FriendsFacesRow(friends: book.friends, loaded: book.loaded)
                            home(groups: groups, going: going)
                        case .groups:
                            GroupCardsList(groups: groups.mine + groups.open, programs: starred.shown, words: groupWords)
                        case .community: CommunityStoriesList(model: community)
                        case .program(let id):
                            if let program = starred.programs[id] { StarredProgramTab(program: program) }
                        case .starred:
                            StarredProgramsList(programs: starred.shown)
                        }
                        // Clear of the tab bar, and on Chats of + New chat too, on Groups of Create group.
                        Color.clear.frame(height: DailyMetric.tabBarClearance + (shownPill == .chats ? FriendsCardMetric.fab
                                          : shownPill == .groups ? FriendsCardMetric.createPill : 0))
                    } else {
                        Text("Friends")
                            .font(.display(34))
                            .foregroundStyle(Hue.ink)
                            .frame(height: FriendsMetric.titleLine)
                            .padding(.horizontal, FriendsMetric.side)
                            .accessibilityAddTraits(.isHeader)
                        FriendsSearchField(words: $words)
                            .padding(.horizontal, FriendsMetric.side)
                            .padding(.top, FriendsMetric.titleToField)
                            .padding(.bottom, FriendsMetric.resultsTop)
                        if typing { results } else { home(groups: groups, going: going) }
                    }
                }
                .padding(.top, tab ? 0 : PageMetric.bar)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                // A Group joined leaves Groups to join for your own row.
                .animation(reduceMotion ? nil : Motion.smooth,
                           value: groups.mine.map(\.id) + ["|"] + groups.open.map(\.id))
            }
            .scrollDismissesKeyboard(.immediately)
            .scrollRun()
            .onScrollGeometryChange(for: Bool.self) { geo in
                !tab && geo.contentOffset.y + geo.contentInsets.top > FriendsMetric.titleLine
            } action: { _, under in
                titleUnder = under
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                min(max(geometry.contentOffset.y + geometry.contentInsets.top, 0), FriendsMetric.edgeFade)
            } action: { _, offset in scrolled = offset }
            // The Town tab's rule for its top (`TownBarRules`): it rides the scroll out of the top, leaves as you scroll
            // down and comes back the moment you scroll up, wherever you are (friends 16).
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { previous, offset in
                guard tab else { return }
                let anchor = TownBarRules.directionAnchor(anchor: topAnchor, previousOffset: previous, offset: offset)
                let hidden = TownBarRules.chromeHidden(wasHidden: topHidden, floating: topFloating,
                                                       anchor: anchor, offset: offset)
                let floating = TownBarRules.chromeFloating(wasFloating: topFloating, hidden: hidden, offset: offset)
                if anchor != topAnchor { topAnchor = anchor }
                var transaction = Transaction(animation: reduceMotion ? nil : Motion.snappy)
                // Carried out by the scroll, it has already gone: no slide (TownView's same case).
                transaction.disablesAnimations = hidden && !topFloating
                withTransaction(transaction) {
                    if hidden != topHidden { topHidden = hidden }
                    if floating != topFloating { topFloating = floating }
                }
                topTravel = TownBarRules.barTravel(offset: offset)
            }
            .safeAreaInset(edge: .top, spacing: 0) { if tab { tabTop } }
            // Drawn last so it sits over the rows, read first so Back comes first. The tab has its masthead instead,
            // which scrolls away with the page, as the Block Party tab's did.
            if !tab {
                FriendsTitleBar(title: "Friends", titleUnder: titleUnder, back: true)
                    .accessibilitySortPriority(1)
            }
        }
        // Create group floats over Groups, as Fable's Create club (friends 16, `refs/jesse-fable-create.png`). Its height
        // counts from the screen's bottom, as + New chat's: a bare padding before `ignoresSafeArea` counted from the
        // safe area on iOS 26.5 but from the screen's edge on iOS 27, under the tab bar (friends 19).
        .overlay(alignment: .bottomTrailing) {
            if tab, shownPill == .groups, book.hasAccount() {
                FriendsNewChatPill(words: "Create group", height: FriendsCardMetric.createPill) { starting = true }
                    .padding(.trailing, FriendsCardMetric.createSide)
                    .padding(.bottom, FriendsCardMetric.createBottom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(edges: .bottom)
                    .transition(.opacity)
            }
        }
        // + New chat floats over Chats, Clubhouse's host a room (mock frame 1).
        .overlay(alignment: .bottom) {
            if tab, shownPill == .chats, book.hasAccount() {
                FriendsNewChatPill { newChat = true }
                    .padding(.bottom, FriendsCardMetric.fabBottom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(edges: .bottom)
                    .transition(.opacity)
            }
        }
        // The Town feed's frosted band behind the clock on the tab, coming in with the first bit of scroll.
        .statusEdge(opacity: tab ? scrolled / FriendsMetric.edgeFade : 0)
        // Nobody found: Apple's empty page, in the middle of the screen.
        .overlay {
            if typing, found == .none {
                ContentUnavailableView("No results found", systemImage: "magnifyingglass")
                    .allowsHitTesting(false)
            }
        }
        // The tab keeps its size while Find Groups! types, so Create group stays over the tab bar, not riding up
        // over the cards; a scroll puts the keyboard away (friends 18).
        .ignoresSafeArea(.keyboard, edges: tab ? .bottom : [])
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $newChat) { NewMessagePage() }
        .sheet(isPresented: $starting) {
            StartGroupSheet(groups: townGroups.all ?? []) { group in opener?.push(group) }
        }
        .onChange(of: words, initial: true) { search.search(words) }
        // Opens on Chats once you have a chat, else on the Friends page (Jesse, 2026-12-11), decided once they're read.
        // You's Find Groups, a post's "In Community": that tab, whatever was open.
        .onChange(of: shell.askFriendsTab, initial: true) { _, asked in
            guard let asked else { return }
            choose(asked)
            self.asked = true
            shell.askFriendsTab = nil
        }
        .onChange(of: chats.chats == nil, initial: true) { _, reading in
            if pill == nil, !reading { pill = restingPill }
            if !reading { hadChats = !chats.messages.isEmpty }
        }
        // Another account asks again, as itself.
        .onChange(of: auth.accountKey) {
            pill = nil
            (turned, asked) = (false, false)
            search.search(words)
            Task { await starred.read(signedIn: book.hasAccount()) }
            Task { await book.refresh() }
            Task { await book.refreshSuggestions() }
        }
        // The tab comes on screen: it opens on Friends while something new waits there (the dot's read brings the page
        // with it, `refreshDot`), unless a link asked for a tab. Decided here once, so no page moves by itself after;
        // undone on the way back in, not while the page slides away (break-it 19).
        .onChange(of: tabOnScreen, initial: true) { _, shown in
            if shown { turned = tab && !asked && book.waiting } else { asked = false }
        }
        // Read on every visit; once the Friends page has drawn them, the dot clears and accepted lines count as seen.
        // Another of the tab's pages leaves both unseen, with the dot on (break-it 19).
        // The tab stays built (TabPages.swift): a visit is the tab coming on screen.
        .visitTask { await book.visit { showsFriends } }
        // Later in the visit the Friends page comes up with something new on it, or something new comes onto it
        // (the dot's read): read again, then seen. Nothing new: no read, and a line already shown stays.
        .onChange(of: onScreen && showsFriends && book.waiting) { _, unseen in
            // Asked again once the read is in: the tab may have been left meanwhile, and nothing then counts as shown.
            if unseen { Task { await book.visit { onScreen && showsFriends } } }
        }
        .visitTask { await book.refreshSuggestions() }
        .visitTask { await townGroups.read() }
        .visitTask { if tab { await chats.refresh() } }
        .visitTask {
            guard tab else { return }
            await starred.read(signedIn: book.hasAccount())
            // A program's Team page then shows Following, as Search's stars do (`SearchModel.readStars`).
            actions.read(following: starred.ids.map { FollowTarget(type: .activity, id: $0) })
        }
        .visitTask { if tab, actions.canAct, you.going == nil { await you.refresh() } }
        // The Town tab reads the feed; a launch straight onto Friends reads it here.
        .visitTask { if townFeed.entries == nil { await townFeed.refresh() } }
        .onScreen { book.screenOpened(); onScreen = true } disappear: { book.screenClosed(); onScreen = false }
    }

    /// The tab's top over the list: BlockParty. and the Town's logo, which the scroll carries off and the rule brings
    /// back, over the picture tabs, which stay. A plain inset, as the Town bar's, with its own paper behind the clock.
    private var tabTop: some View {
        let gone = topHidden ? mastheadHeight : topFloating ? 0 : min(topTravel, mastheadHeight)
        return VStack(spacing: 0) {
            // No "Friends" word (Jesse at five-tabs 17: "remove friends ... from the tab name").
            FriendsMasthead { EmptyView() }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { mastheadHeight = $0 }
                .opacity(mastheadHeight > 0 ? 1 - gone / mastheadHeight : 1)
                .allowsHitTesting(!topHidden)
                .accessibilityHidden(topHidden)
            FriendsPills(shown: Binding { shownPill } set: { choose($0) }, chatsUnread: chats.unread, tabs: tabs,
                         program: { starred.programs[$0] })
            // Find Groups! stays with the tabs when the top leaves, on Groups only (friends 18).
            if shownPill == .groups {
                FriendsSearchField(words: $groupWords, prompt: "Find Groups!")
                    .padding(.horizontal, FriendsCardMetric.findSide)
                    .padding(.vertical, FriendsCardMetric.findY)
                    .transition(.opacity)
            }
        }
        .background(Hue.paper.ignoresSafeArea(edges: .top))
        .offset(y: -gone)
    }

    /// Nothing typed: the accepted lines, Requests, Friends are going, Groups, Suggested for you
    /// and Your friends, in one list keyed by person, so a confirmed request slides down into
    /// Your friends.
    @ViewBuilder private func home(groups: (mine: [TownGroup], open: [TownGroup]), going: [DailyEvent]) -> some View {
        if !book.hasAccount() {
            // A DEBUG run with no real account: Groups read with none too, so never an empty tab.
            if !groups.open.isEmpty {
                FriendsSectionTitle(text: "Groups", more: groups.open.count > FriendsMetric.groupsShown ? .groups : nil)
                groupsBlock(groups)
            }
        } else {
            // Ways in under the search, for a real account (friends 05); on the tab, at the page's foot (friends 11).
            if !tab { FriendsWaysCard() }
            if !book.loaded {
                if book.failed { FailedLine() } else { LoadingRows() }
            } else if !tab, book.isEmpty, townGroups.all != nil, groups.mine.isEmpty, groups.open.isEmpty, book.suggested.isEmpty {
                // Nothing at all to show once the groups have been read: the page that invites, in
                // place of Apple's empty page. A new neighbour otherwise gets Groups to join and
                // Suggested for you (Jesse, five-tabs mock round 1).
                FriendsEmptyInvite()
            }
            let list = book.loaded ? rows(groups: groups, going: going) : []
            ForEach(Array(list.enumerated()), id: \.element.id) { index, row in
                Group { self.row(row, going: going, groups: groups) }
                    // The faces and photos of the two screens below come in before they scroll on (BP app tab-lag 03).
                    .onAppear {
                        FeedReadAhead.read(count: list.count, after: index, width: width, scale: displayScale) {
                            pictures(list[$0], going: going, groups: groups)
                        }
                    }
            }
        }
    }

    @ViewBuilder private func row(_ row: Row, going: [DailyEvent], groups: (mine: [TownGroup], open: [TownGroup])) -> some View {
        switch row {
        case .accepted(let person): AcceptedLine(person: person)
        case .title(let title, let more): FriendsSectionTitle(text: title, more: more)
        case .person(let person, let waiting): PersonRow(person: person, waiting: waiting)
        case .going:
            // Each minute, so a card's "In 20 min" counts down and turns Now (BP app happening-now 07).
            TimelineView(.everyMinute) { context in
                DailyCardRow(title: nil, events: going, size: DailyRowMetric.friendsSize,
                             titleSize: DailyRowMetric.friendsTitle, showsFriends: true, now: context.date,
                             side: FriendsMetric.side)
            }
        case .groups: groupsBlock(groups)
        case .suggested: PeopleYouMayKnowSection(people: book.suggested, title: nil, side: FriendsMetric.side)
        case .suggestion(let person): SuggestionRow(person: person)
        case .goingCard(let event):
            // Each minute, so "In 20 min" counts down and turns Now.
            TimelineView(.everyMinute) { context in FriendsGoingCard(event: event, now: context.date) }
                .padding(.horizontal, FriendsCardMetric.listSide)
                .padding(.bottom, FriendsCardMetric.cardGap)
        case .requests:
            RequestsLine(people: book.requests,
                         words: book.requests.count == 1 ? "1 friend request" : "\(book.requests.count) friend requests",
                         route: FriendsRoute.requests)
                .padding(.horizontal, FriendsCardMetric.listSide)
        case .friend(let person): FriendMessageRow(person: person, line: goingLine(person, going: going))
        case .ways:
            // Right under the faces row with nobody yet (the mock's 6 pt); at the page's foot, a section's gap.
            FriendsWaysCard().padding(.top, nobody(going: going) ? FriendsMetric.waysUnderFaces : FriendsMetric.sectionTop)
        }
    }

    /// No friends, no requests and nobody going: the page `pageRows` leads with the ways-in card.
    private func nobody(going: [DailyEvent]) -> Bool {
        Self.nobody(friends: book.friends, requests: book.requests, going: going)
    }

    private static func nobody(friends: [Neighbor], requests: [Neighbor], going: [DailyEvent]) -> Bool {
        friends.isEmpty && requests.isEmpty && going.isEmpty
    }

    /// "Going to Trivia Night": the first Event on the page a friend is going to.
    private func goingLine(_ person: Neighbor, going: [DailyEvent]) -> String? {
        going.first { FriendsGoingMatch.friends($0.item.friendsGoing, in: [person]).isEmpty == false }
            .map { "Going to \($0.item.title)" }
    }

    /// What a row draws from the network, and about how tall it stands: a face at its own size, the first two
    /// cards of a sideways row (the rest wait for a swipe), the Groups' logos.
    private func pictures(_ row: Row, going: [DailyEvent], groups: (mine: [TownGroup], open: [TownGroup])) -> FeedPictures {
        func faces(_ people: [Neighbor], side: CGFloat, height: CGFloat) -> FeedPictures {
            FeedPictures(faces: people.compactMap { $0.avatarUrl.flatMap(URL.init(string:)) }, height: height, faceSide: side)
        }
        switch row {
        case .accepted(let person):
            return faces([person], side: FriendsMetric.acceptedFace, height: FriendsMetric.acceptedFace + 16)
        case .title: return FeedPictures(height: FriendsMetric.titleLine)
        case .person(let person, let waiting):
            return faces([person], side: waiting ? FriendsMetric.requestFace : FriendsMetric.neighborFace,
                         height: waiting ? FriendsMetric.requestFace + 16 : FriendsMetric.row)
        case .going:
            let size = DailyRowMetric.friendsSize
            var pictures = FeedPictures(height: size.height)
            for event in going.prefix(2) {
                if let url = event.photo { pictures.photos.append(.init(url: url, box: size, fit: event.item.whole)) }
                pictures.faces += event.item.friendsGoing.compactMap(\.photo)
            }
            return pictures
        case .groups:
            let shown = groups.mine + groups.open.prefix(FriendsMetric.groupsShown)
            return FeedPictures(logos: shown.compactMap { $0.logo.flatMap { FeedCardImageSource($0).logo }?.url },
                                height: CGFloat(shown.count + 1) * FriendsMetric.row)
        case .suggested:
            return faces(Array(book.suggested.prefix(3)), side: DailyPeopleMetric.face, height: DailyPeopleMetric.card.height)
        case .suggestion(let person):
            return faces([person], side: FriendsMetric.suggestionFace, height: FriendsMetric.row)
        case .goingCard(let event):
            var pictures = FeedPictures(faces: event.item.friendsGoing.compactMap(\.photo),
                                        height: FriendsCardMetric.cardMin + FriendsCardMetric.cardGap)
            if let url = event.photo { pictures.photos.append(.init(url: url, box: CGSize(width: FriendsCardMetric.labelPicture, height: FriendsCardMetric.labelPicture), fit: false)) }
            return pictures
        case .requests:
            return faces(Array(book.requests.prefix(2)), side: FriendsCardMetric.requestFace, height: FriendsMetric.row)
        case .friend(let person):
            return faces([person], side: FriendsCardMetric.friendFace, height: FriendsMetric.row)
        case .ways: return FeedPictures(height: FriendsMetric.row)
        }
    }

    private enum Row: Identifiable {
        /// A request (`waiting`) or a friend: one case, so a confirmed request is the same view
        /// with the same id in its new place, and SwiftUI moves it rather than swapping it.
        /// A title's `more` is its See all.
        case accepted(Neighbor), title(String, more: FriendsRoute?), person(Neighbor, waiting: Bool)
        /// The sideways rows and the Groups block, one row each.
        case going, groups, suggested
        /// The tab's Friends page (friends 11): a Friends are going card, the friend requests line, a friend with
        /// Message, one Suggested for you row (friends 21), the ways-in card.
        case goingCard(DailyEvent), requests, friend(Neighbor), suggestion(Neighbor), ways

        var id: String {
            switch self {
            case .accepted(let person): "accepted:" + person.id
            case .title(let title, _): "title:" + title
            case .person(let person, _): person.id
            case .going: "going"
            case .groups: "groups"
            case .suggested: "suggested"
            case .goingCard(let event): "going:" + event.id
            case .requests: "requests"
            case .friend(let person): "friend:" + person.id
            case .suggestion(let person): "suggestion:" + person.id
            case .ways: "ways"
            }
        }
    }

    /// Your groups' row and the first Groups to join, a join holding its Joined first.
    private func groupsBlock(_ groups: (mine: [TownGroup], open: [TownGroup])) -> some View {
        FriendsGroups(mine: groups.mine, open: Array(groups.open.prefix(FriendsMetric.groupsShown)), joined: hold,
                      start: book.hasAccount() ? { starting = true } : nil)
    }

    /// Joined shows on its row, then the group moves up into yours.
    private func hold(_ group: TownGroup) {
        holding.insert(group.id)
        Task {
            try? await Task.sleep(for: FriendsMetric.joinedHold)
            _ = holding.remove(group.id)
        }
    }

    private func rows(groups: (mine: [TownGroup], open: [TownGroup]), going: [DailyEvent]) -> [Row] {
        tab ? pageRows(groups: groups, going: going) : pushedRows(groups: groups, going: going)
    }

    /// The tab's Friends page, under the faces row (friends 21): who's going where, the friend requests line, your
    /// friends, Suggested for you as Instagram's list, and the ways-in card at the foot. With nobody yet, the ways-in
    /// card comes first, under the faces, and Suggested for you under it (Jesse picked A).
    private func pageRows(groups: (mine: [TownGroup], open: [TownGroup]), going: [DailyEvent]) -> [Row] {
        Self.pageRows(accepted: book.accepted, going: going.prefix(FriendsCardMetric.goingShown).map(\.self),
                      requests: book.requests, friends: Self.shown(book.friends, first: book.justConfirmed,
                                                                   limit: FriendsMetric.friendsShown),
                      allFriends: book.friends.count, suggested: book.suggested)
    }

    private static func pageRows(accepted: [Neighbor], going: [DailyEvent], requests: [Neighbor], friends: [Neighbor],
                                 allFriends: Int, suggested: [Neighbor]) -> [Row] {
        var rows = accepted.map(Row.accepted)
        rows += going.map(Row.goingCard)
        if !requests.isEmpty { rows.append(.requests) }
        let empty = nobody(friends: friends, requests: requests, going: going)
        if empty { rows.append(.ways) }
        if !friends.isEmpty {
            rows += [.title("Your friends", more: friends.count < allFriends ? .allFriends : nil)] + friends.map(Row.friend)
        }
        // Groups have their own tab now (friends 16).
        if !suggested.isEmpty {
            rows += [.title("Suggested for you", more: nil)] + suggested.prefix(FriendsMetric.suggestionsShown).map(Row.suggestion)
        }
        if !empty { rows.append(.ways) }
        return rows
    }

    /// The row ids `pageRows` gives, for tests.
    static func pageRowIDs(going: [DailyEvent] = [], requests: [Neighbor] = [], friends: [Neighbor] = [],
                           suggested: [Neighbor] = []) -> [String] {
        pageRows(accepted: [], going: going, requests: requests, friends: friends, allFriends: friends.count,
                 suggested: suggested).map(\.id)
    }

    private func pushedRows(groups: (mine: [TownGroup], open: [TownGroup]), going: [DailyEvent]) -> [Row] {
        // `friends-sections`, in the mock's order (five-tabs 02).
        var rows = book.accepted.map(Row.accepted)
        let requests = book.requests, friends = book.friends
        if !requests.isEmpty { rows += [.title("Requests", more: nil)] + requests.map { .person($0, waiting: true) } }
        if !going.isEmpty { rows += [.title("Friends are going", more: nil), .going] }
        // Always, for its Start a group row (start-a-group 02).
        rows += [.title("Groups", more: groups.open.count > FriendsMetric.groupsShown ? .groups : nil), .groups]
        // `suggest-header`
        if !book.suggested.isEmpty { rows += [.title("Suggested for you", more: nil), .suggested] }
        if !friends.isEmpty {
            let shown = Self.shown(friends, first: book.justConfirmed, limit: FriendsMetric.friendsShown)
            rows += [.title("Your friends", more: shown.count < friends.count ? .allFriends : nil)]
                + shown.map { .person($0, waiting: false) }
        }
        return rows
    }

    /// Your friends as the tab shows them: a request just confirmed first, so its row is seen
    /// landing, then A to Z; `limit` of them, the rest behind See all.
    static func shown(_ friends: [Neighbor], first: Set<String>, limit: Int) -> [Neighbor] {
        Array((friends.filter { first.contains($0.id) } + friends.filter { !first.contains($0.id) }).prefix(limit))
    }

    /// Events in the next three weeks your friends are going to, soonest first (Daily's own
    /// filter: a friend's "Show my plans to friends" off already keeps them off a card). Under
    /// DEBUG `-daily-samples`, Daily's sample ones.
    private var going: [DailyEvent] {
        #if DEBUG
        if LaunchFlags.has(.friendsNone) { return [] }
        #endif
        return DailyEvent.sampleFriendsGoing(now: Date()) ?? Self.going(cards, now: Date())
    }

    /// What friends are going to: the Town feed's cards, then the Event calendar's games a friend is Going to that the
    /// feed leaves out (BP app game-card 42).
    private var cards: [FeedCardItem] { Self.cards(feed: townFeed.cards, hides: townFeed.hides, calendar: calendar, now: Date()) }

    static func cards(feed: [FeedCardItem], hides: FeedHides, calendar: EventCalendarModel, now: Date) -> [FeedCardItem] {
        feed + calendar.friendGames(without: feed, hides: hides, now: now)
    }

    static func going(_ cards: [FeedCardItem], now: Date) -> [DailyEvent] {
        let days = Set((0..<FriendsMetric.goingDays).compactMap {
            Town.gregorian.date(byAdding: .day, value: $0, to: now).map(Town.day)
        })
        return DailyEvent.friendsGoing(from: cards, days: days, now: now)
    }

    /// Your groups, in Search's order, and the rest, invited first, then soonest get-together; one just joined
    /// stays with the rest while it shows Joined.
    private var groups: (mine: [TownGroup], open: [TownGroup]) {
        Self.groups(townGroups.all ?? [], member: { actions.member($0).isMember && !holding.contains($0.id) }, now: Date())
    }

    static func groups(_ all: [TownGroup], member: (TownGroup) -> Bool, now: Date) -> (mine: [TownGroup], open: [TownGroup]) {
        // "2026-11-03 18:00"; "~" sorts after every digit, so a group with no get-together still
        // to come (or no time) comes after those that have one; ties keep Search's order.
        func next(_ group: TownGroup) -> String {
            GroupJoinRow.next(group, now: now).map { $0.day + " " + ($0.time ?? "~") } ?? "~"
        }
        // Each group's next get-together worked out once, not on every comparison of the sort.
        let keyed: [(at: Int, next: String, group: TownGroup)] =
            all.filter { !member($0) }.enumerated().map { (at: $0.offset, next: next($0.element), group: $0.element) }
        // A Group you were invited to comes first (start-a-group 02).
        let open = keyed.sorted { a, b in
            let (ai, bi) = (a.group.invitedBy != nil, b.group.invitedBy != nil)
            return ai != bi ? ai : a.next != b.next ? a.next < b.next : a.at < b.at
        }.map(\.group)
        return (all.filter(member), open)
    }

    @ViewBuilder private var results: some View {
        switch found {
        case .found(let people):
            ForEach(people) { ResultRow(person: $0) }
        case .failed:
            FailedLine()
        case .loading:
            LoadingRows()
        case .idle, .none:
            EmptyView()
        }
    }

    /// DEBUG `-friends-words <text>`: opens with those words typed, as Search's flag does.
    private static var debugWords: String {
        #if DEBUG
        if let words = LaunchFlags.value(.friendsWords) { return words }
        #endif
        return ""
    }
}

/// The Town feed's words for a read that failed.
struct FailedLine: View {
    var body: some View {
        Text("Check your connection and try again.")
            .font(.sans(15))
            .foregroundStyle(Hue.inkSecondary)
            .padding(.horizontal, FriendsMetric.side)
            .padding(.top, FriendsMetric.noteTop)
    }
}

/// Nothing read yet: the rows' own shape, shimmering.
struct LoadingRows: View {
    var body: some View {
        ForEach(0..<FriendsMetric.loadingRows, id: \.self) { _ in
            HStack(spacing: FriendsMetric.avatarGap) {
                SkeletonBlock(cornerRadius: FriendsMetric.neighborFace * Radius.faceShare)
                    .frame(width: FriendsMetric.neighborFace, height: FriendsMetric.neighborFace)
                SkeletonBlock(cornerRadius: FriendsMetric.loadingLine / 2)
                    .frame(width: FriendsMetric.loadingName, height: FriendsMetric.loadingLine)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.row)
            .shimmering()
            .accessibilityHidden(true)
        }
    }
}

/// Facebook's section title on its Friends page: 20pt bold, with its See all at the right when
/// the section shows only some (Facebook's "See all" on its Friends tab, 15pt grey).
private struct FriendsSectionTitle: View {
    let text: String
    var more: FriendsRoute? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .font(.display(20))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let more {
                NavigationLink(value: more) {
                    Text("See all")
                        .font(.sans(15))
                        .foregroundStyle(Hue.inkSecondary)
                        .contentShape(TapArea())
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel("See all, \(text)")
            }
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.top, FriendsMetric.sectionTop)
        .padding(.bottom, FriendsMetric.sectionBottom)
    }
}

/// `friend-accepted`, Facebook's line: a small face, then "Sam Rivera accepted your friend
/// request." It shows on the visit after they confirm, once.
private struct AcceptedLine: View {
    let person: Neighbor

    var body: some View {
        NavigationLink(value: person) {
            HStack(spacing: FriendsMetric.avatarGap) {
                Avatar(avatarUrl: person.avatarUrl, size: FriendsMetric.acceptedFace, outlined: true)
                Text("\(Text(person.displayName).font(.sansSemibold(15))) accepted your friend request.")
                    .font(.sans(15))
                    .foregroundStyle(Hue.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, FriendsMetric.side)
            .padding(.vertical, FriendsMetric.acceptedPad)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Hue.hairline).frame(height: FriendsMetric.hairline)
                .padding(.horizontal, FriendsMetric.side)
        }
    }
}

/// A request or a friend: one view for both, so Confirm moves the row down into Your friends
/// and shrinks it from Facebook's 92pt request photo to the friends list's 60pt, rather than
/// fading one row out and another in. Waiting, it carries Confirm and Delete. The face and
/// the name open their page; the buttons sit beside those links, not in them.
struct PersonRow: View {
    let person: Neighbor
    let waiting: Bool
    @Environment(FriendsBook.self) private var book
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            NavigationLink(value: person) {
                Avatar(avatarUrl: person.avatarUrl, size: waiting ? FriendsMetric.requestFace : FriendsMetric.neighborFace, outlined: true)
            }
            .buttonStyle(.press(.dim))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
                NavigationLink(value: person) { NameAndMutual(person: person, grows: !waiting) }
                    .buttonStyle(.press(.dim))
                if waiting {
                    RelationButtons(person: person)
                        .padding(.top, FriendsMetric.buttonTop)
                        .transition(.opacity)
                }
            }
            if !waiting {
                MoreButton(person: person).transition(.opacity)
            }
        }
        .padding(.leading, FriendsMetric.side)
        .padding(.trailing, waiting ? FriendsMetric.side : FriendsMetric.moreTrail)
        .padding(.vertical, waiting ? FriendsMetric.requestPad : 0)
        .frame(minHeight: waiting ? nil : FriendsMetric.row)
        // An Unfriend that turns back shakes the row it came back to.
        .turnBackShake(failures: waiting ? 0 : book.failures[person.id] ?? 0, shakes: !reduceMotion)
    }
}

/// One Suggested for you row on the tab (friends 21), Instagram's list as the mock drew it: the face, the name over
/// why, Add friend, and the X that hides them for good.
struct SuggestionRow: View {
    let person: Neighbor

    var body: some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            NavigationLink(value: person) {
                Avatar(avatarUrl: person.avatarUrl, size: FriendsMetric.suggestionFace, outlined: true)
            }
            .buttonStyle(.press(.dim))
            .accessibilityHidden(true)
            NavigationLink(value: person) { NameAndMutual(person: person, nameFont: .sansSemibold(16), suggested: true, grows: true) }
                .buttonStyle(.press(.dim))
            RelationButtons(person: person).fixedSize()
            RemoveSuggestionButton(person: person)
        }
        .padding(.leading, FriendsMetric.side)
        .padding(.trailing, FriendsMetric.moreTrail)
        .frame(minHeight: FriendsMetric.row)
    }
}

/// Facebook's ••• on a friend: opens the friend sheet (ticket 04).
struct MoreButton: View {
    let person: Neighbor
    @Environment(FriendsBook.self) private var book

    var body: some View {
        Button { book.menu = person } label: {
            Image(systemName: "ellipsis")
                .font(.glyph(17, weight: .bold))
                .foregroundStyle(Hue.ink)
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityLabel("More options, \(person.displayName)")
    }
}

/// A search result, Facebook's: the face, the name, and the button under the name. Search
/// passes its own smaller sizes.
struct ResultRow: View {
    let person: Neighbor
    var face: CGFloat = FriendsMetric.neighborFace
    var nameFont: Font = .sansSemibold(17)

    var body: some View {
        HStack(alignment: .top, spacing: FriendsMetric.avatarGap) {
            NavigationLink(value: person) { Avatar(avatarUrl: person.avatarUrl, size: face, outlined: true) }
                .buttonStyle(.press(.dim))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
                NavigationLink(value: person) { NameAndMutual(person: person, nameFont: nameFont) }
                    .buttonStyle(.press(.dim))
                RelationButtons(person: person)
                    .padding(.top, FriendsMetric.buttonTop)
            }
            .padding(.top, FriendsMetric.resultNameTop)
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.vertical, FriendsMetric.resultPad)
    }
}

/// The name, and under it the friends you share (a suggestion's reason line), or "Request sent"
/// in that place once you asked (Facebook's), so the row doesn't grow a line.
private struct NameAndMutual: View {
    let person: Neighbor
    var nameFont: Font = .sansSemibold(17)
    var suggested = false
    /// Its tap area grows to 44 pt; not where buttons sit 4 pt under it (a request, a result).
    var grows = false
    @Environment(FriendsBook.self) private var book

    var body: some View {
        VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
            HStack(spacing: FriendsMetric.newDotGap) {
                let new = suggested && book.isNew(person)
                if new { NewDot(size: FriendsMetric.newDot) }
                Text(person.displayName)
                    .font(nameFont)
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                    .accessibilityLabel(new ? "New, \(person.displayName)" : person.displayName)
            }
            // `friend-request-sent`
            if let mutual = book.relation(person) == .sent ? "Request sent"
                : suggested ? person.suggestLine : person.mutualLine {
                Text(mutual)
                    .font(.sans(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(TapArea(side: grows ? PageMetric.tapMin : 0))
    }
}

/// Apple's blue dot before a new suggestion's name (BP app friends 26): it says nothing itself, the name reads "New, ".
struct NewDot: View {
    let size: CGFloat

    var body: some View {
        Circle().fill(Hue.newDot).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// The one button that follows where you two stand (ticket 03): Add friend; Request sent
/// with Cancel; Confirm and Delete when they asked you; Friends, which opens the friend
/// sheet (ticket 04). Facebook's shape, black for blue (Jesse, 2026-10-13). On a row the
/// buttons fill the row; a person's page has them in its row of equal buttons under the bio, beside Message
/// (BP app you-tab 15).
struct RelationButtons: View {
    let person: Neighbor
    /// A person's page: its buttons sit beside Message as siblings, Friends with Instagram's ⌄, and Confirm and
    /// Delete with no row of their own, so all share the page's row evenly.
    var side = false
    @Environment(FriendsBook.self) private var book
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let relation = book.relation(person)
        Group {
            switch relation {
            case .stranger:
                face("Add friend", ink: true) { tap(.add) }
            case .sent:
                // `friend-request-sent`: a row's button says Cancel; a Person page's, with nothing
                // beside it to say what's cancelled, Cancel request (Jesse, 2026-11-06).
                face(side ? "Cancel request" : "Cancel", ink: false, spoken: "Cancel request") { tap(.cancel) }
            case .received:
                // `friend-respond`
                if side {
                    face("Confirm", ink: true) { tap(.confirm) }
                    face("Delete", ink: false) { tap(.delete) }
                } else {
                    HStack(spacing: FriendsMetric.buttonGap) {
                        face("Confirm", ink: true) { tap(.confirm) }
                        face("Delete", ink: false) { tap(.delete) }
                    }
                }
            case .friends:
                // `friends-button`: on a person's page Instagram's "Following ⌄", in our word.
                face("Friends", ink: false, icon: side ? nil : "checkmark", chevron: side, hint: "More options") {
                    book.menu = person
                }
            case .blocked:
                EmptyView()
            }
        }
        .turnBackShake(failures: book.failures[person.id] ?? 0, shakes: !reduceMotion)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: relation)
    }

    /// One button. VoiceOver hears whose it is: "Confirm, Sarah Lindgren".
    private func face(_ title: String, ink: Bool, spoken: String? = nil, icon: String? = nil, chevron: Bool = false,
                      hint: String = "", action: @escaping () -> Void) -> some View {
        Self.rowButton(title, ink: ink, icon: icon, chevron: chevron,
                       label: "\(spoken ?? title), \(person.displayName)", hint: hint, action: action)
    }

    /// A row's button, also a private Group's Requests list's Confirm and Delete (start-a-group 03), and a profile
    /// page's row (you-tab 15). `chevron`: Instagram's ⌄ after the words, for a button that opens a menu.
    static func rowButton(_ title: String, ink: Bool, icon: String? = nil, chevron: Bool = false, label: String,
                          hint: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: FriendsMetric.iconGap) {
                if let icon { Image(systemName: icon).font(.glyph(13, weight: .bold)) }
                Text(title)
                if chevron { Image(systemName: "chevron.down").font(.glyph(12, weight: .bold)) }
            }
                .font(.displaySemi(15))
                .lineLimit(1)
                .padding(.horizontal, FriendsMetric.buttonPad)
                .frame(maxWidth: .infinity, minHeight: FriendsMetric.button)
                .modifier(RowButtonLook(ink: ink))
                // 36pt drawn, 44pt to the finger.
                .contentShape(Rectangle().inset(by: (FriendsMetric.button - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func tap(_ action: FriendsBook.Action) {
        guard book.hasAccount() else { return }
        book.act(action, person)
    }
}

/// A row button's words and fill: white words on ink, or ink on the light grey. On a page on glass (BP app backlog 92)
/// the ink one turns white with black words (Notifications' Add friend) and the light one frosted glass, white at 16%
/// with a 1 pt white rim at 14% and white words (a neighbour's Friends and Message).
private struct RowButtonLook: ViewModifier {
    let ink: Bool
    @Environment(\.pageGlass) private var glass

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
        if glass != nil {
            content
                .foregroundStyle(ink ? Hue.ink : Hue.glassInk)
                .background {
                    if ink {
                        shape.fill(Hue.glassInk)
                    } else {
                        shape.fill(Hue.glassInk.opacity(GlassMetric.button))
                            .overlay { shape.strokeBorder(Hue.glassInk.opacity(GlassMetric.buttonRim), lineWidth: GlassMetric.rim) }
                    }
                }
                // Black words on the white, whatever the phone's mode.
                .environment(\.colorScheme, .light)
        } else {
            content
                .foregroundStyle(ink ? Hue.surface : Hue.ink)
                .background(ink ? Hue.ink : Hue.fill, in: shape)
        }
    }
}

/// A neighbour's page: the profile page (`ProfilePage`, BP app references/profile-simple) with
/// their bio, friends and groups, the Events you're both Going to when you're friends,
/// and their buttons under the bio: where you stand, and Message. Never their plans beyond those (friends spec, 2026-10-13).
/// The photo, name and button show at once from what the list knew; the rest fades in once
/// `get_profile` answers, and stays away if it fails.
struct NeighborPage: View {
    let neighbor: Neighbor
    /// False while where you stand is still being read (a page opened from Following): the button waits.
    var settled = true
    @Environment(ChatBook.self) private var chats
    @Environment(FriendsBook.self) private var book
    @Environment(RealLifeActions.self) private var actions
    /// Your Going, the You tab's (`RootView`), and the Town's Groups.
    @Environment(YouModel.self) private var you
    @Environment(GroupsModel.self) private var townGroups
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var extras: ProfileExtras?
    /// `get_profile` has answered, or failed: the counts' skeleton goes either way.
    @State private var extrasAnswered = false
    /// You followed them when `extras` was read, so its followers number already has you (break-it 23). Nil until
    /// the follow read beside it answers, and when it failed.
    @State private var extrasCountYou: Bool?
    /// A plan or a Group opens on the shell's stack (codebase-health-3 06).
    @Environment(Opener.self) private var opener
    /// Their posts you may see (backlog 71), read with the rest and again when where you stand changes.
    @State private var posts: PostsRead

    init(neighbor: Neighbor, settled: Bool = true) {
        self.neighbor = neighbor
        self.settled = settled
        _posts = State(initialValue: PostsRead(of: neighbor.id) { try await CommunityAPI(.app).personPosts(neighbor.id) })
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            ProfilePage(face: face(now: context.date), posts: posts) {
                // Back and •••, frosted glass circles over their photo (backlog 92).
                HStack(spacing: ProfileMetric.glassBoxGap) {
                    ProfileGlassButton(glyph: Image(systemName: "arrow.left"), label: "Back", flat: true) { dismiss() }
                    Spacer(minLength: 0)
                    ProfileGlassButton(glyph: Image(systemName: "ellipsis"),
                                       label: "More options, \(neighbor.displayName)", flat: true) { book.menu = neighbor }
                }
            } row: {
                // Where you stand fades in once it is read (`settled`); its room is kept meanwhile, so Message
                // never moves.
                if settled {
                    RelationButtons(person: neighbor, side: true)
                        .transition(.opacity)
                } else {
                    Color.clear.frame(maxWidth: .infinity, minHeight: FriendsMetric.button)
                }
                // Message: a friend's chat, or to anyone else a request (five-tabs 05).
                if book.relation(neighbor) != .blocked, book.hasAccount() {
                    RelationButtons.rowButton("Message", ink: false, label: "Message \(neighbor.firstName)") {
                        chats.push?(.person(neighbor))
                    }
                }
            // Not a Town feed open: the route the bell and a Town page's rows use, as this page's own push was.
            } openEvent: { opener.push(NoticeEventRoute(item: $0)) } openGroup: { opener.open(.group($0)) }
            // Where you stand fades in and Message makes room for it.
            .animation(Motion.smooth, value: settled)
        }
        // Their photo, blurred, under the whole page: Luma's glass (BP app backlog 92). Every hold on a black clock is let
        // go, as on a school's page (Town takes its own back), so the clock goes white over the glass (`glassClockBand`).
        .environment(\.pageGlass, .profile)
        .onAppear { AppearanceStore.shared.releaseClock() }
        // Blocked: back to where you came from, as on Facebook, once the sheet is down (ticket 04).
        .onChange(of: book.relation(neighbor) == .blocked && !book.menuOnScreen) { _, gone in
            if gone { dismiss() }
        }
        .onAppear { book.screenOpened() }
        .onDisappear { book.screenClosed() }
        .task(id: book.relation(neighbor)) { await read() }
    }

    private var follow: FollowTarget { FollowTarget(type: .profile, id: neighbor.id) }
    /// Whether you follow them, as their ••• sheet's row says it (`FriendMenu`).
    private var following: Bool { actions.follow(follow, unread: true).isFollowing }

    /// A friend's shared plans come from your own three weeks of Going, so the rows are yours.
    private func face(now: Date) -> ProfileFace {
        // In the Calendar's order, with this session's Going and leaving laid over the read, as You's.
        let shared = extras.map { extras in
            YouCalendar.going(read: you.going ?? [], tapped: Array(actions.goingTapped.values),
                              isGoing: { actions.going($0).isGoing }, first: YouCalendar.firstDay(of: now))
                .filter { extras.bothGoing.contains($0.item.id) }
        }
        let byId = Dictionary((townGroups.all ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ProfileFace(
            name: neighbor.displayName,
            avatarUrl: neighbor.avatarUrl,
            bio: extras?.bio,
            friends: extras?.friends,
            following: extras?.following,
            followers: ProfileFace.followers(read: extras?.followers, countsYou: extrasCountYou, following: following),
            countsLoading: countsLoading,
            groups: (extras?.groupIds ?? []).compactMap { byId[$0] },
            going: shared.map { ProfileFace.nextPlans($0, now: now) },
            linkedin: extras?.linkedinUrl.flatMap(URL.init(string:)),
            now: now)
    }

    /// The page's `get_profile` is out: a real account asked and nothing has come back. The quiet
    /// account never asks, and the samples answer on the phone, so neither holds a skeleton.
    private var countsLoading: Bool {
        extras == nil && !extrasAnswered && book.hasAccount() && Supabase.app.mode == .live
    }

    /// Their extras, again when where you stand changes (a new friend sees your shared plans).
    /// An anonymous account can't ask; a failure keeps what's on screen.
    private func read() async {
        guard book.hasAccount() else { await actions.refreshFollow(follow); return }
        if townGroups.all == nil { await townGroups.read() }
        if you.going == nil { await you.refresh() }
        async let posted: Void = posts.load()
        // Whether you follow them is read beside their followers, so the two agree: the count then moves with your
        // own Follow or Unfollow (break-it 23). The page never waits for it.
        async let followed = actions.refreshFollow(follow)
        let read = try? await ProfileAPI(.app).getProfile(neighbor.userId)
        if let read {
            extras = read
            extrasCountYou = nil
        }
        let countsYou = await followed
        if read != nil { extrasCountYou = countsYou }
        await posted
        // A read cut off by a change of where you stand is read again by the next one.
        if !Task.isCancelled { extrasAnswered = true }
    }
}

/// Edit profile for a neighbour asked for their name before a request goes
/// (`friend-name-needed`). It opens once their profile has been read, so saving can't wipe
/// interests it never read.
struct AddNameSheet: View {
    @Environment(ProfileModel.self) private var model

    var body: some View {
        Group {
            if model.loaded {
                EditProfileView(model: model)
            } else {
                // The edit form's own shapes while the profile loads: the photo, the name.
                VStack(spacing: FriendsMetric.loadingLine) {
                    SkeletonBlock(cornerRadius: FriendsMetric.requestFace * Radius.faceShare)
                        .frame(width: FriendsMetric.requestFace, height: FriendsMetric.requestFace)
                    SkeletonBlock(cornerRadius: FriendsMetric.loadingLine / 2)
                        .frame(width: FriendsMetric.loadingName, height: FriendsMetric.loadingLine)
                }
                .shimmering()
                .padding(.top, FriendsMetric.requestFace)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Hue.paper.ignoresSafeArea())
                .accessibilityHidden(true)
            }
        }
        // Read at launch already, so this opens at once; else the one read, landed or not.
        .task { if !model.loaded { await model.read() } }
    }
}

extension AuthStore {
    /// Changes when the account does: a new one, or the same one turned real by logging in.
    var accountKey: [String] { [userId ?? "", isAnonymous ? "anonymous" : "real"] }
}
