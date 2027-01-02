//
//  Opener.swift
//  Block Party — where a tap goes (BP app codebase-health-3 06). One opener, held by the session, owns the
//  shell's one stack and the map over the app, and decides where each thing a neighbour taps opens: an
//  Event, a Group, a person, a host, a Place, a school, a Town page, a board, a chat, News, a link, a
//  neighbour's code or a Group's link. The shell's pages are in `ShellPages`; a new page is a
//  target here and a line there.
//
//  The doors the cards and pages read (`\.hostOpener`, `\.openNews`, `\.viewOnMap`) are made
//  here, once, so they don't redraw what reads them each time the shell does. They stay in the environment
//  because the map and a sheet's own stack put their own in place of the shell's.
//

import SwiftUI

/// Settings' Following list on the shell's stack (follows 02), so a row's page pushes on top of it.
struct FollowingRoute: Hashable {}

/// The Event calendar on its own page, open on `day` (five-tabs 13).
struct CalendarRoute: Hashable {
    let day: Date
}

@MainActor @Observable
final class Opener {
    /// What a neighbour tapped.
    enum Target {
        case event(FeedCardItem)
        case group(TownGroup)
        case person(Neighbor)
        /// A host row or a followed row: a person's, a team's, a page's, a board's or a Place's page.
        case host(FollowRow)
        case team(Game.Team)
        case townPage(TownPageKind)
        case board(TownBoardRoute)
        case chat(ChatRoute)
        case friends(FriendsRoute)
        case following
        case notifications
        /// The Event calendar, open on a day: the Friends tab's week, a day or its button (five-tabs 13, 17).
        case calendar(Date)
        /// Its News page when its post's words are read (town-feed 65), else its post.
        case news(TownNews)
        /// A Place's page, pushed as every page is (place-page-open 01).
        case place(SearchItem)
        /// View on Map: our map on its bubble, or Apple Maps at its place (`EventMapRoute`).
        case map(FeedCardItem)
        /// The map, full screen (a screenshot run's `-open-map`; its taps are Search's map and an Event page's).
        case townMap
        case tab(Tab)
        /// Your Profile, pushed: your picture at the top right of Town, Friends and Search (you-tab 20), your own code, a
        /// claim's alert. Switched to your Place, its page (`OwnerYou`).
        case profile
        /// The Friends tab on one of its picture tabs: Groups from an empty Groups tab's Find Groups on You (you-tab 16),
        /// Community from a picked post's "In Community" (friends 24).
        case friendsTab(FriendsPill)
        /// A neighbour's code from the iPhone camera (friends 07). `addFriend`: opened with no account, the request
        /// goes first.
        case code(String, addFriend: Bool)
        /// A Group's link (start-a-group 07).
        case groupLink(String)
        /// An Event's link (share-sheet 03): its page while the Town feed has it, else Town.
        case eventLink(String)
        /// A post's link (backlog 80): its page for whoever may see it, else Town.
        case postLink(String)
        /// A News's link (share-sheet 04): as a tap on its card while the Town feed has it, else its page on the website.
        case newsLink(String)
    }

    /// What the last open did to the shell, for the tests: a page pushed, the map raised, a link handed out, a
    /// tab picked, or nothing.
    enum Move: Equatable {
        case push(AnyHashable)
        case map(String)
        case townMap
        case link(URL)
        case tab(Tab)
        /// The Friends tab on its Groups tab: an empty Groups tab's Find Groups on You (you-tab 16).
        case groupsTab
        case groupNotReady
        case nothing
    }

    /// The shell's one stack.
    var path = NavigationPath() { didSet { pushed = pushed.filter { $0.key <= path.count } } }
    /// The pages `push` put on the stack that are still there, by their depth; one a `NavigationLink` pushed has none.
    @ObservationIgnored private var pushed: [Int: AnyHashable] = [:]
    /// The map, full screen over the app (and over a pushed page, inside-cards 19).
    var showMap = false
    /// A Group's link the Town can't see yet.
    var groupNotReady = false
    /// The Friends tab turns to this picture tab, then sets this back (`.friendsTab`).
    var askFriendsTab: FriendsPill?

    /// What a DEBUG screenshot run's flags open (`launch`, codebase-health-4 07), opened once with what waits; always
    /// empty in Release.
    @ObservationIgnored var atLaunch: [Target] = []
    /// The Event page put back after a restart (`LeftOff`): the same open, so not counted again.
    @ObservationIgnored var reopened: String?
    @ObservationIgnored private(set) var last: Move = .nothing
    /// The Town or News card just tapped, for its page's zoom (`CardZoom`).
    @ObservationIgnored var zoomFrom: (key: UUID, id: String, at: Date)?

    /// The tab on screen and the shell's switch to another, set by the shell.
    @ObservationIgnored var tab: () -> Tab = { .town }
    @ObservationIgnored var select: (Tab) -> Void = { _ in }
    /// New post again with why, from the pill's "Your post didn't go up" (backlog 64): the shell's.
    @ObservationIgnored var newPost: () -> Void = {}
    /// New post with the words and photos of your post Review turned down (BP app break-it 55). The shell's.
    @ObservationIgnored var postAgain: (HelloItem.Post) -> Void = { _ in }
    /// New post with Event on and what it said: your Event turned down in Review (BP app break-it 03). The shell's.
    @ObservationIgnored var newEvent: (HelloItem.Posted) -> Void = { _ in }
    /// Add your business at Find, from a turned-down request's pill or bell row (business-accounts 21): the shell's.
    @ObservationIgnored var addBusiness: () -> Void = {}
    /// A website: its own app when it's on the phone, else the in-app browser (Jesse, 2026-11-06, backlog 21).
    @ObservationIgnored var openLink: (URL) -> Void = { url in
        Task {
            if await !UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { InAppBrowser.open(url) }
        }
    }
    /// A page of our own website, over the app: never as a link, which would come straight back here.
    @ObservationIgnored var openOurPage: (URL) -> Void = { InAppBrowser.open($0) }
    /// Apple Maps.
    @ObservationIgnored var openOutside: (URL) -> Void = { UIApplication.shared.open($0) }
    @ObservationIgnored var readNeighbor: (String) async -> Neighbor? = { try? await Neighbor.read($0) }
    @ObservationIgnored var hasWords: (TownNews) async -> Bool = { await NewsPostWords.shared.caption($0.id) != nil }
    @ObservationIgnored var userId: () -> String? = { AuthStore.shared.userId?.lowercased() }
    @ObservationIgnored var hasAccount: () -> Bool = { AuthStore.shared.hasAccount }
    /// What you follow, as the Following list read it (`HelloInbox.follows`): the bell's "added" row opens your own
    /// follow's page first.
    @ObservationIgnored var follows: () -> [FollowRow]? = { HelloInbox.shared.follows }
    /// Your chats, read fresh (the session's `ChatBook`), for an alert's chat.
    @ObservationIgnored var readChats: () async -> [Chat]? = { nil }
    /// One post by its id (`get_post`), for one past the Town feed's loaded cards (BP app backlog 20).
    @ObservationIgnored var readPost: (String) async -> TownPost? = { _ in nil }
    /// An Event's insights on the page it's on, for its crowd's pill and row (business-accounts 28); nil when unread.
    @ObservationIgnored var readInsight: (HelloItem.Crowd) async -> Insights.Item? = { _ in nil }
    /// How long a crowd's tap waits on that read (picked: Place's own `placeWait` is 0.4 s; this read is the whole page's).
    @ObservationIgnored var insightWait: Duration = .seconds(1)
    @ObservationIgnored private var insightOpening: String?
    /// Whether a Place's page would draw whole in its first frame: its cover photo decoded, its Events read.
    @ObservationIgnored var placeDrawn: (SearchItem) -> Bool = { _ in true }
    /// Reads what `placeDrawn` waits on.
    @ObservationIgnored var readPlace: (SearchItem) async -> Void = { _ in }
    /// How long a tap waits on that read before the page slides in anyway (picked, place-page-open 01).
    @ObservationIgnored var placeWait: Duration = .milliseconds(400)
    /// The Place whose read a tap waits on: a second tap meanwhile opens nothing more.
    @ObservationIgnored private var placeOpening: String?

    @ObservationIgnored private let search: SearchModel
    @ObservationIgnored private let calendar: EventCalendarModel
    @ObservationIgnored private let feed: TownFeed
    @ObservationIgnored private let actions: RealLifeActions
    @ObservationIgnored private let groups: GroupsModel
    @ObservationIgnored private let friends: FriendsBook

    /// The doors, made once.
    @ObservationIgnored private(set) var hostDoor: HostOpener!
    @ObservationIgnored private(set) var newsDoor: NewsOpener!
    @ObservationIgnored private(set) var mapDoor: EventMapOpener!

    init(search: SearchModel, feed: TownFeed, actions: RealLifeActions, groups: GroupsModel, friends: FriendsBook) {
        self.search = search
        calendar = search.calendar
        self.feed = feed
        self.actions = actions
        self.groups = groups
        self.friends = friends
        hostDoor = HostOpener(
            opens: { [unowned self] in opens(.host($0)) },
            open: { [unowned self] in open(.host($0)) },
            group: { key in groups.group(key) ?? groups.all?.first { $0.name == key } },
            push: { [unowned self] in push($0) })
        newsDoor = NewsOpener { [unowned self] in open(.news($0)) }
        placeDrawn = { [unowned self] in placeIsDrawn($0) }
        readPlace = { [unowned self] in await readPlaceAhead($0) }
        mapDoor = EventMapOpener(open: { [unowned self] in open(.map($0)) }, show: { [unowned self] ask in
            mapDoor.ask = ask
            showMap = true
        })
    }

    /// The first day from `today` the Event calendar has Events on, else `today` (you-tab 16): Find Events never opens
    /// on an empty day while there's one ahead.
    func firstEventDay(from today: Date) -> Date {
        YouCalendar.firstDay(with: calendar.days, from: today)
    }

    /// Whether `target` opens anything: a host only when it has a page, a Place only when Search can open it.
    func opens(_ target: Target) -> Bool {
        guard case .host(let row) = target else { return true }
        switch row.targetType {
        case .profile, .team, .page, .board: return true
        case .place: return placeItem(row) != nil
        default: return false
        }
    }

    /// Opens `target`. The answer is the read some targets wait on first (a code, a Group's link, News), for tests.
    @discardableResult
    func open(_ target: Target) -> Task<Void, Never>? {
        switch target {
        case .event(let item): push(item)
        case .group(let group): push(group)
        case .person(let person): push(person)
        case .host(let row): openHost(row)
        case .team(let team): push(team)
        case .townPage(let page): push(page)
        case .board(let board): push(board)
        case .chat(let route): push(route)
        case .friends(let route): push(route)
        case .following: push(FollowingRoute())
        case .notifications:
            // Already on top (an alert's tap while it is open): no second copy. The alert itself had it read again
            // (`AppSession.pushArrived`).
            if onTop(NotificationsRoute()) { return nil }
            push(NotificationsRoute())
        case .calendar(let day): push(CalendarRoute(day: day))
        case .profile:
            // Already on top (a second tap while it slides in, a claim's alert while it is open): no second copy.
            if onTop(ProfileRoute()) { return nil }
            push(ProfileRoute())
        case .place(let item):
            return openWhole(item)
        case .map(let event): viewOnMap(event)
        case .townMap:
            showMap = true
            last = .townMap
        case .tab(let tab):
            if self.tab() != tab { select(tab) }
            last = .tab(tab)
        case .friendsTab(let pill):
            // From your Profile or a pushed page: off the stack, so the tab shows.
            path = NavigationPath()
            askFriendsTab = pill
            open(.tab(.friends))
        case .news(let post):
            // A Newsroom's website story has its page whether its summary is read or not (news 07).
            if post.opensStoryPage { push(NewsRoute(news: post)); return nil }
            // A post with no words read is its post; one whose words may be read waits to know.
            guard post.via != nil else { openNewsLink(post); return nil }
            return Task {
                if await hasWords(post) { push(NewsRoute(news: post)) } else { openNewsLink(post) }
            }
        case .code(let id, let addFriend): return openCode(id, addFriend: addFriend)
        case .groupLink(let id): return openGroupLink(id)
        case .eventLink(let id):
            showMap = false
            let inFeed = { [unowned self] in feed.cards.first(where: { $0.id.lowercased() == id }) }
            if let card = inFeed() { push(card); return nil }
            // The list on screen may be the one kept on the phone (a cold start): one full read first, as Retry
            // reads, since a quiet one adds no new Events. Still not there: the Town feed itself, not the page on top.
            return Task {
                await feed.reload()
                if let card = inFeed() { push(card); return }
                path = NavigationPath()
                open(.tab(.town))
            }
        case .postLink(let id):
            showMap = false
            return openPost(id)
        case .newsLink(let id):
            showMap = false
            if let news = feed.news(id) { return open(.news(news)) }
            // As an Event's link: the list on screen may be the kept one, so one full read first.
            return Task {
                await feed.reload()
                if let news = feed.news(id) { await open(.news(news))?.value; return }
                guard let page = NewsLink.inApp(for: id) else { return }
                openOurPage(page)
                last = .link(page)
            }
        }
        return nil
    }

    /// Where a tap on the hello pill goes.
    func open(hello: HelloDrop.Target) {
        switch hello {
        // Your own Event's pill opens the card read for it (inside-cards 29); the feed's comes first.
        case .event(let card): open(.event(HelloInbox.shared.card(card.id, feed: feed.cards, or: card)))
        case .group(let group): open(.group(group))
        case .person(let person): open(.person(person))
        case .town: open(.tab(.town))
        // A count's list opens on the pill itself, and each row comes back here as its Event (hello-drop 10).
        case .events: break
        // A followed team's final, from the pill or its bell row: its game's page while the Town feed has it, with no
        // read; gone, its school's page; with none, Town (added-pill 03, codebase-health-5 15). Another's Event can't be read by its id.
        case .eventID(let id, let page):
            if let card = feed.cards.first(where: { $0.id == id }) {
                open(.event(card))
            } else if let page {
                open(.team(page))
            } else {
                // Town itself, not the page on top (the bell's), as an Event's link lands.
                path = NavigationPath()
                open(.tab(.town))
            }
        case .news(let post): open(.news(post))
        // Your Claim linked: your Place's page.
        case .place(let entry): openPlace(entry: entry)
        case .mail(let url): openOutside(url)
        case .post(let id): openPost(id)
        case .newPost: newPost()
        case .postAgain(let post): postAgain(post)
        case .newEvent(let posted): newEvent(posted)
        case .addBusiness: addBusiness()
        case .insights(let crowd): openInsights(crowd)
        }
    }

    /// What a tap on `item`'s row on the bell's page does (BP app codebase-health-5 02): the item says what the row
    /// opens (`HelloItem.bell`), and the page asks here and draws. nil: nothing, and the row stays still.
    func bellRow(_ item: HelloItem) -> (() -> Void)? {
        switch item.bell {
        // As the pill opens it, but a final's game on Town opens as the bell's other Events do, not counted as a Town
        // feed open (`NoticeEventRoute`).
        case .hello(let target)?:
            return { [self] in
                if case .eventID(let id, _) = target, let card = feed.cards.first(where: { $0.id == id }) {
                    push(NoticeEventRoute(item: card))
                } else {
                    open(hello: target)
                }
            }
        // Your own Event: the feed's card, else the one read for it (inside-cards 29), as its pill opens it.
        case .event(let card)?:
            return { [self] in push(NoticeEventRoute(item: HelloInbox.shared.card(card.id, feed: feed.cards, or: card))) }
        case .added(let added)?: return bellRow(added)
        case nil: return nil
        }
    }

    /// Where the bell's "added" row goes (BP app added-pill 04; Jesse, 2026-12-01), never nowhere while anything is
    /// known (added-pill review): "ROCORI added 6 events." opens the page of what you follow (`HostOpener.followed`:
    /// your own follow of it, else the page kept on the item), whose Events card lists them, else its newest Event
    /// while the Town feed has it; "added an event: …" opens that Event, else the page. nil: neither is known, and the
    /// row stays still.
    /// It counts as the row's words do, the item's Events still on the Town feed (added-pill 07): one left opens that
    /// one.
    private func bellRow(_ added: HelloItem.Added) -> (() -> Void)? {
        let shown = added.shown(in: feed.events)
        let page = hostDoor.followed(added.name, in: shown.map(\.item), page: added.page, follows: follows())
        let newest: (() -> Void)? = (shown.first { $0.item.id == added.eventId } ?? shown.first).map { event in
            { [self] in push(NoticeEventRoute(item: event.item)) }
        }
        return shown.count > 1 ? page ?? newest : newest ?? page
    }

    /// Your Event's crowd (business-accounts 28): its Event insights once read, else the page's Insights; a read still
    /// out after `insightWait` opens the page's Insights then, so the tap never looks dead.
    @discardableResult
    func openInsights(_ crowd: HelloItem.Crowd) -> Task<Void, Never> {
        insightOpening = crowd.eventId
        let late = Task { [weak self, insightWait] in
            try? await Task.sleep(for: insightWait)
            if !Task.isCancelled { self?.openedInsight(crowd, InsightsRoute()) }
        }
        return Task {
            let item = await readInsight(crowd)
            late.cancel()
            openedInsight(crowd, item.map { InsightsItemRoute(item: $0) } ?? InsightsRoute())
        }
    }

    /// The crowd's page, once: by its read or by `insightWait`, whichever comes first.
    private func openedInsight(_ crowd: HelloItem.Crowd, _ page: any Hashable) {
        guard insightOpening == crowd.eventId else { return }
        insightOpening = nil
        push(page)
    }

    /// A Place's page slides in with everything on it at once (Jesse, 2026-12-09): its cover photo, News and Events
    /// are read first, for at most `placeWait`, while the tapped thing shows its press. Already read, it pushes now.
    private func openWhole(_ item: SearchItem) -> Task<Void, Never>? {
        let route = PlaceRoute(item: item)
        guard !placeDrawn(item) else { push(route); return nil }
        guard placeOpening != item.id else { return nil }
        placeOpening = item.id
        let wait = placeWait
        let late = Task { [weak self] in
            try? await Task.sleep(for: wait)
            if !Task.isCancelled { self?.pushWaited(route) }
        }
        return Task {
            await readPlace(item)
            late.cancel()
            pushWaited(route)
        }
    }

    /// The waited-on page, once: by its read or by `placeWait`, whichever comes first.
    private func pushWaited(_ route: PlaceRoute) {
        guard placeOpening == route.item.id else { return }
        placeOpening = nil
        push(route)
    }

    /// The cover read ahead at the widest phone's size: a smaller page draws it at once too.
    private static let coverBox = CGSize(width: 440, height: BusinessPage.edge(width: 440, top: 0, cover: true))

    private func placeIsDrawn(_ item: SearchItem) -> Bool {
        let photo = item.photos.first.map { FeedCardImageLoader.shared.largest(for: $0.url) != nil } ?? true
        let lists = item.entryId.map { calendar.placeEventIDs[$0] != nil && calendar.latestNews[.place($0)] != nil } ?? true
        return photo && lists
    }

    private func readPlaceAhead(_ item: SearchItem) async {
        // Both at once.
        let photo = Task { if let url = item.photos.first?.url { await FeedCardImageLoader.shared.ready(url, box: Self.coverBox, scale: 3) } }
        if let entry = item.entryId { await calendar.loadPlace(entry) }
        await photo.value
    }

    /// Onto the shell's stack.
    /// Your post (backlog 64): its own page, from the Town feed's read, else read by its id once it's past the feed's
    /// loaded cards (backlog 20); one that can't be read, Town. The answer is the read, for tests.
    @discardableResult
    func openPost(_ id: String) -> Task<Void, Never>? {
        if let post = feed.post(id) {
            push(PostRoute(post: post))
            return nil
        }
        return Task {
            guard let post = await readPost(id) else {
                open(.tab(.town))
                return
            }
            // Its page's bubble says the read's count, whatever the sheet left (BP app break-it 29, 52).
            CommentThread.read(posts: [post])
            push(PostRoute(post: post))
        }
    }

    func push(_ page: any Hashable) {
        path.append(page)
        pushed[path.count] = AnyHashable(page)
        last = .push(AnyHashable(page))
    }

    /// `page` is the one on screen: on top of the stack, back from what was over it too.
    private func onTop(_ page: any Hashable) -> Bool { pushed[path.count] == AnyHashable(page) }

    /// What waited above the account gate (`Waiting`), opened once the launch and the Done island are over, so it
    /// opens where it can be seen (Jesse, 2026-11-06). The answer is the reads some kinds wait on first, for tests.
    @discardableResult
    func openWaiting(_ waiting: inout Waiting, ready: Bool) -> [Task<Void, Never>] {
        let launched = ready ? atLaunch.compactMap { open($0) } : []
        if ready { atLaunch = [] }
        return launched + waiting.take(ready: ready).compactMap { kind in
            switch kind {
            case .code(let id, let addFriend): return open(.code(id, addFriend: addFriend))
            case .groupLink(let id): return open(.groupLink(id))
            case .eventLink(let id): return open(.eventLink(id))
            case .postLink(let id): return open(.postLink(id))
            case .newsLink(let id): return open(.newsLink(id))
            // A tap's link waits as that link (`Waiting.tapped`).
            case .tap(.link): break
            case .tap(.bell): open(.notifications)
            case .tap(.town): open(.tab(.town))
            case .tap(.you): open(.profile)
            // The chats are read first, since a new one may not be on the list yet; one that still isn't (left, or
            // blocked since) opens Messages (notifications 02).
            case .tap(.chat(let id)):
                return Task {
                    let chat = await readChats()?.first { $0.chatId.lowercased() == id }
                    open(.chat(chat.map(ChatRoute.chat) ?? .messages))
                }
            }
            return nil
        }
    }

    #if DEBUG
    /// Hands a screenshot run's opens (`launchOpens`) to the opener, to open with what waits; a sample Group is read
    /// first, so its page knows whether you're in it.
    func launch(_ flags: [String] = LaunchFlags.passed) {
        atLaunch = Self.launchOpens(flags)
        for case .group(let group) in atLaunch { actions.read([group]) }
    }
    #endif

    /// Back after iOS shut the app down: the Event page on top while the feed still has it (`LeftOff`).
    func reopen(_ id: String?) {
        guard let id, let card = feed.cards.first(where: { $0.id == id }) else { return }
        path = NavigationPath([card])
        reopened = id
        LeftOff.pageToReopen = id
    }

    /// An Event page came on screen: an open, for popularity (ticket 20), only from the Town feed, not the Block
    /// Party tab, which pushes the same page; and not the page put back after a restart.
    func eventPageAppeared(_ id: String) {
        if reopened == id {
            reopened = nil
        } else if tab() == .town {
            feed.views.opened(id)
        }
    }

    // MARK: - Each target

    /// What a host row opens (follows 08): a person's page, a team's, a page, a board's meetings, or a Place's
    /// page as Search has it; a Place Search hasn't read opens nothing.
    private func openHost(_ row: FollowRow) {
        switch row.targetType {
        // Your own name, on your comment, your post or your Event: your Profile, not your page as a stranger sees it.
        case .profile:
            if row.targetId.lowercased() == userId() { open(.profile) } else { push(FollowedPersonRoute(row: row)) }
        // The shell's page swaps in the school as Search has it (ShellPages).
        case .team: push(Game.Team(followed: row))
        case .page: push(TownPageKind.of(row))
        case .board:
            push(TownBoardRoute(board: .init(id: row.targetId, name: row.name,
                                             following: actions.follow(row.target).isFollowing, next: nil),
                                city: row.kind ?? Town.cityPage))
        case .place:
            guard let item = placeItem(row) else { last = .nothing; return }
            open(.place(item))
        default: last = .nothing
        }
    }

    /// Your own Place's page by its registry id (business-accounts 03: You's business row, the setup's See your
    /// page); a Place Search hasn't read opens nothing.
    func openPlace(entry: String) {
        guard let item = search.items.first(where: { $0.entryId == entry && $0.opens }) else { last = .nothing; return }
        open(.place(item))
    }

    /// A Place's page as Search has it; nil for one Search can't open.
    private func placeItem(_ row: FollowRow) -> SearchItem? {
        search.items.first { $0.placeID == row.targetId && $0.opens }
    }

    /// View on Map from a held Town card (inside-cards 24): any Event with a spot opens our map on its bubble and card,
    /// whatever its day (inside-cards 19); one with no spot known, Apple Maps at its place. With neither the menu has no
    /// row.
    private func viewOnMap(_ event: FeedCardItem) {
        feed.views.tapped(event.id, .map)
        switch EventMapRoute.route(event) {
        case .ourMap(let spot):
            mapDoor.show(.init(event: event, spot: spot, fromPage: false))
            last = .map(event.id)
        case .appleMaps(let url):
            openOutside(url)
            last = .link(url)
        case nil: last = .nothing
        }
    }

    /// A News item's own post or story, a found-link tap for the Feed to learn from (feed-learns 02).
    private func openNewsLink(_ news: TownNews) {
        feed.views.tapped(news.id, .link, news: true)
        openLink(news.post)
        last = .link(news.post)
    }

    /// A neighbour's code (friends 07): their page on the shell's stack, over the map, once `get_neighbor` answers;
    /// your own opens your Profile. With no signal then, nothing opens and they scan again (Jesse,
    /// 2026-11-06). `addFriend`: the request goes first, so the page opens on Cancel request.
    private func openCode(_ id: String, addFriend: Bool) -> Task<Void, Never>? {
        showMap = false
        if id == userId() {
            path = NavigationPath()
            open(.profile)
            return nil
        }
        guard hasAccount() else { last = .nothing; return nil }
        return Task {
            guard let neighbor = await readNeighbor(id) else { last = .nothing; return }
            if addFriend { friends.requestFromCode(neighbor) }
            push(neighbor)
        }
    }

    /// A Group's link (start-a-group 07): its page on the shell's stack, from a fresh read of the Groups you can see.
    /// One you can't see yet (pending, and you weren't invited) says so; with no signal, nothing opens.
    private func openGroupLink(_ id: String) -> Task<Void, Never> {
        showMap = false
        return Task {
            guard let all = await groups.read(fresh: true) else { last = .nothing; return }
            if let group = all.first(where: { $0.id.lowercased() == id }) {
                push(group)
            } else {
                groupNotReady = true
                last = .groupNotReady
            }
        }
    }
}

extension Opener {
    /// What waits for the tabs (codebase-health-4 06): links and alert taps, caught above the account gate so it's
    /// known whether a code came with no account and it's all let go when an account ends. Left to SwiftUI, a link
    /// opened behind the Welcome waits for the next `onOpenURL` to appear, whoever's account that is. In memory only:
    /// if iOS closes the app first it's forgotten (Jesse, 2026-11-06). One of each kind waits, a newer one in its
    /// place; a new alert kind is its `Push.Tap` case and its line in `openWaiting`.
    nonisolated struct Waiting {
        enum Kind: Equatable {
            /// A neighbour's code from the iPhone camera (friends 07). `addFriend`: opened with no account, the
            /// request goes by itself once they have one; someone who already had one taps Add friend.
            case code(String, addFriend: Bool)
            /// A Group's link (start-a-group 07).
            case groupLink(String)
            /// An Event's link (share-sheet 03).
            case eventLink(String)
            /// A post's link (backlog 80).
            case postLink(String)
            /// A News's link (share-sheet 04).
            case newsLink(String)
            /// An alert's tap that isn't a link (notifications 02, 03): a chat, the bell, Town or You.
            case tap(Push.Tap)

            /// The order they open in when several wait; a chat after the others, as it reads first. Two of one
            /// place never wait together.
            fileprivate var place: Int {
                switch self {
                case .code: 0
                case .groupLink: 1
                case .eventLink: 2
                case .postLink: 3
                case .newsLink: 4
                case .tap(.chat): 6
                case .tap: 5
                }
            }
        }

        private(set) var kinds: [Kind] = []

        private mutating func wait(_ kind: Kind) {
            kinds.removeAll { $0.place == kind.place }
            kinds.append(kind)
            kinds.sort { $0.place < $1.place }
        }

        /// `signedOut`: the launch has looked and found no account. While it's still looking that's false, and
        /// `foundNoAccount` puts it right. Whether the URL was a neighbour's code or a link of ours (a Group's, an Event's, a post's, a News's);
        /// anything else is let go and leaves what waits alone.
        @discardableResult
        mutating func opened(_ url: URL, signedOut: Bool) -> Bool {
            if let id = GroupLink.groupID(from: url) {
                wait(.groupLink(id))
            } else if let id = EventLink.eventID(from: url) {
                wait(.eventLink(id))
            } else if let id = PostLink.postID(from: url) {
                wait(.postLink(id))
            } else if let id = NewsLink.newsID(from: url) {
                wait(.newsLink(id))
            } else if let id = YourCode.userID(from: url) {
                // Nothing shows that it was caught, so they may scan again once they have an account.
                wait(.code(id, addFriend: addsFriend || signedOut))
            } else {
                return false
            }
            return true
        }

        private var addsFriend: Bool { kinds.contains { if case .code(_, true) = $0 { true } else { false } } }

        /// A tap on an alert, once the launch has found the account.
        mutating func tapped(_ tap: Push.Tap) {
            if case .link(let url) = tap { opened(url, signedOut: false) } else { wait(.tap(tap)) }
        }

        /// The launch finished looking and found no account.
        mutating func foundNoAccount() {
            kinds = kinds.map { if case .code(let id, _) = $0 { .code(id, addFriend: true) } else { $0 } }
        }

        /// What to open now, once. Nothing until `ready`, and it stays till then.
        mutating func take(ready: Bool) -> [Kind] {
            guard ready else { return [] }
            defer { kinds = [] }
            return kinds
        }

        /// An account ended: what it was waiting for isn't the next person's.
        mutating func forget() { kinds = [] }
    }
}
