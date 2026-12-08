//
//  Opener.swift
//  Block Party — where a tap goes (BP app codebase-health-3 06). One opener, held by the session, owns the
//  shell's one stack, the map over the app and the business page over it, and decides where each thing a
//  neighbour taps opens: an Event, a Group, a person, a host, a school, a Town page, a board, a chat, News,
//  a link, a neighbour's code or a Group's link. The shell's pages are in `ShellPages`; a new page is a
//  target here and a line there.
//
//  The doors the cards and pages read (`\.hostOpener`, `\.openNews`, `\.viewOnMap`, `\.openEvent`) are made
//  here, once, so they don't redraw what reads them each time the shell does. They stay in the environment
//  because the map and a sheet's own stack put their own in place of the shell's.
//

import SwiftUI

/// Settings' Following list on the shell's stack (follows 02), so a row's page pushes on top of it.
struct FollowingRoute: Hashable {}

/// Settings' Liked on the shell's stack (inside-cards 16), so a card's Event page pushes on top of it.
struct LikedRoute: Hashable {}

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
        /// A host row or a followed row: a person's, a team's, a page's, a board's page, or a Place's business page
        /// flying out of `picture`, its frame on screen.
        case host(FollowRow, picture: CGRect)
        case team(Game.Team)
        case townPage(TownPageKind)
        case board(TownBoardRoute)
        case chat(ChatRoute)
        case friends(FriendsRoute)
        case following
        case notifications
        /// The Event calendar, open on a day: the Block Party tab's week's button (five-tabs 13).
        case calendar(Date)
        /// Its News page when its post's words are read (town-feed 65), else its post.
        case news(TownNews)
        /// A Place's business page over the whole app (place-pages 05).
        case place(SearchItem, from: BusinessOpener.Source)
        /// View on Map: our map on its bubble, or Apple Maps at its place (`EventMapRoute`).
        case map(FeedCardItem)
        /// The map from the Town bar's yellow disc or the You tab's Map.
        case townMap
        case tab(Tab)
        /// A neighbour's code from the iPhone camera (friends 07). `addFriend`: opened with no account, the request
        /// goes first.
        case code(String, addFriend: Bool)
        /// A Group's link (start-a-group 07).
        case groupLink(String)
        /// An Event's link (share-sheet 03): its page while the Town feed has it, else Town.
        case eventLink(String)
    }

    /// What the last open did to the shell, for the tests: a page pushed, a business page or the map raised, a
    /// link handed out, a tab picked, or nothing.
    enum Move: Equatable {
        case push(AnyHashable)
        case place(String)
        case map(String)
        case townMap
        case link(URL)
        case tab(Tab)
        case groupNotReady
        case nothing
    }

    /// The shell's one stack.
    var path = NavigationPath()
    /// The map, full screen over the app (and over a pushed page, inside-cards 19).
    var showMap = false
    /// A Group's link the Town can't see yet.
    var groupNotReady = false
    /// A Place's business page, over the whole app as Search's is over its tab.
    let business = BusinessOpener()

    /// The Event page put back after a restart (`LeftOff`): the same open, so not counted again.
    @ObservationIgnored var reopened: String?
    @ObservationIgnored private(set) var last: Move = .nothing

    /// The tab on screen and the shell's switch to another, set by the shell.
    @ObservationIgnored var tab: () -> Tab = { .town }
    @ObservationIgnored var select: (Tab) -> Void = { _ in }
    /// A website: its own app when it's on the phone, else the in-app browser (Jesse, 2026-11-06, backlog 21).
    @ObservationIgnored var openLink: (URL) -> Void = { url in
        Task {
            if await !UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { InAppBrowser.open(url) }
        }
    }
    /// Apple Maps.
    @ObservationIgnored var openOutside: (URL) -> Void = { UIApplication.shared.open($0) }
    @ObservationIgnored var readNeighbor: (String) async -> Neighbor? = { try? await Neighbor.read($0) }
    @ObservationIgnored var hasWords: (TownNews) async -> Bool = { await NewsPostWords.shared.caption($0.id) != nil }
    @ObservationIgnored var userId: () -> String? = { AuthStore.shared.userId?.lowercased() }
    @ObservationIgnored var hasAccount: () -> Bool = { AuthStore.shared.hasAccount }

    @ObservationIgnored private let search: SearchModel
    @ObservationIgnored private let feed: TownFeed
    @ObservationIgnored private let actions: RealLifeActions
    @ObservationIgnored private let groups: GroupsModel
    @ObservationIgnored private let friends: FriendsBook

    /// The doors, made once.
    @ObservationIgnored private(set) var hostDoor: HostOpener!
    @ObservationIgnored private(set) var newsDoor: NewsOpener!
    @ObservationIgnored private(set) var mapDoor: EventMapOpener!
    @ObservationIgnored private(set) var eventDoor: EventPageOpener!

    init(search: SearchModel, feed: TownFeed, actions: RealLifeActions, groups: GroupsModel, friends: FriendsBook) {
        self.search = search
        self.feed = feed
        self.actions = actions
        self.groups = groups
        self.friends = friends
        hostDoor = HostOpener(
            opens: { [unowned self] in opens(.host($0, picture: .zero)) },
            open: { [unowned self] in open(.host($0, picture: $1)) },
            group: { key in groups.group(key) ?? groups.all?.first { $0.name == key } },
            push: { [unowned self] in push($0) })
        newsDoor = NewsOpener { [unowned self] in open(.news($0)) }
        mapDoor = EventMapOpener(open: { [unowned self] in open(.map($0)) }, show: { [unowned self] ask in
            mapDoor.ask = ask
            showMap = true
        })
        // A business page's Events close it and push their page (place-pages 05).
        eventDoor = EventPageOpener { [unowned self] item in
            business.close()
            open(.event(item))
        }
    }

    /// Whether `target` opens anything: a host only when it has a page, a Place only when Search can open it.
    func opens(_ target: Target) -> Bool {
        guard case .host(let row, _) = target else { return true }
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
        case .host(let row, let picture): openHost(row, picture: picture)
        case .team(let team): push(team)
        case .townPage(let page): push(page)
        case .board(let board): push(board)
        case .chat(let route): push(route)
        case .friends(let route): push(route)
        case .following: push(FollowingRoute())
        case .notifications: push(NotificationsRoute())
        case .calendar(let day): push(CalendarRoute(day: day))
        case .place(let item, let source):
            business.open(item, from: source)
            last = .place(item.id)
        case .map(let event): viewOnMap(event)
        case .townMap:
            showMap = true
            last = .townMap
        case .tab(let tab):
            if self.tab() != tab { select(tab) }
            last = .tab(tab)
        case .news(let post):
            // A post with no words read is its post; one whose words may be read waits to know.
            guard post.via != nil else { openNewsLink(post); return nil }
            return Task {
                if await hasWords(post) { push(NewsRoute(news: post)) } else { openNewsLink(post) }
            }
        case .code(let id, let addFriend): return openCode(id, addFriend: addFriend)
        case .groupLink(let id): return openGroupLink(id)
        case .eventLink(let id):
            business.close(); showMap = false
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
        // A followed team's final: its game's page while the Town feed has it, with no read; gone, its school's page,
        // as the bell's final row opens it; with none, Town (added-pill 03). Another's Event can't be read by its id.
        case .eventID(let id, let page):
            if let card = feed.cards.first(where: { $0.id == id }) {
                open(.event(card))
            } else if let page {
                open(.team(page))
            } else {
                open(.tab(.town))
            }
        case .news(let post): open(.news(post))
        // Your Claim linked: your Place's page, flying out where See your page's does.
        case .place(let entry): openPlace(entry: entry, from: MainTabsView.seePageBox)
        case .mail(let url): openOutside(url)
        }
    }

    /// Onto the shell's stack.
    func push(_ page: any Hashable) {
        path.append(page)
        last = .push(AnyHashable(page))
    }

    /// A neighbour's code or a Group's link caught above the account gate, once the launch and the Done island are
    /// over, so it opens where it can be seen (Jesse, 2026-11-06).
    @discardableResult
    func openWaiting(_ code: inout WaitingCode, ready: Bool) -> [Task<Void, Never>] {
        var reads: [Task<Void, Never>] = []
        if let taken = code.take(ready: ready), let read = open(.code(taken.id, addFriend: taken.addFriend)) {
            reads.append(read)
        }
        if let group = code.takeGroup(ready: ready), let read = open(.groupLink(group)) { reads.append(read) }
        if let event = code.takeEvent(ready: ready), let read = open(.eventLink(event)) { reads.append(read) }
        return reads
    }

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
    /// business page flying out of its picture, as Search opens it (its logo, or its letter disc while it has none);
    /// a Place Search hasn't read opens nothing.
    private func openHost(_ row: FollowRow, picture: CGRect) {
        switch row.targetType {
        case .profile: push(FollowedPersonRoute(row: row))
        // The shell's page swaps in the school as Search has it (ShellPages).
        case .team: push(Game.Team(followed: row))
        case .page: push(TownPageKind.of(row))
        case .board:
            push(TownBoardRoute(board: .init(id: row.targetId, name: row.name,
                                             following: actions.follow(row.target).isFollowing, next: nil),
                                city: row.kind ?? Town.cityPage))
        case .place:
            guard let item = placeItem(row) else { last = .nothing; return }
            if row.pictureKind == PlaceCard.photoKind {
                // A place to try opens from its photo, as a Search photo card does (backlog 20).
                open(.place(item, from: .photo(row.picture.flatMap(URL.init), of: item, box: picture, radius: Radius.card)))
            } else {
                open(.place(item, from: .init(logo: picture, box: picture, radius: picture.width / 2,
                                              shadow: item.markShadow, fades: row.pictureKind != "logo")))
            }
        default: last = .nothing
        }
    }

    /// Your own Place's page by its registry id, flying out of `box` as a host row's does (business-accounts 03: You's
    /// business row, the setup's See your page); a Place Search hasn't read opens nothing.
    func openPlace(entry: String, from box: CGRect) {
        guard let item = search.items.first(where: { $0.entryId == entry && $0.opens }) else { last = .nothing; return }
        open(.place(item, from: .init(logo: box, box: box, radius: box.width / 2, shadow: item.markShadow,
                                      fades: item.logo == nil)))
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
    /// your own opens your Profile, the You tab. With no signal then, nothing opens and they scan again (Jesse,
    /// 2026-11-06). `addFriend`: the request goes first, so the page opens on Cancel request.
    private func openCode(_ id: String, addFriend: Bool) -> Task<Void, Never>? {
        showMap = false
        if id == userId() {
            path = NavigationPath()
            open(.tab(.you))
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
