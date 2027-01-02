//
//  OpenerTests.swift
//  BlockPartyTests — where a tap goes (`Opener`, BP app codebase-health-3 06), without a view: each target from each
//  door puts its page on the shell's stack, raises the map, hands a link out or picks a tab; a
//  target that can't open says so; a link or an alert tap of each kind waits for the app, then opens once; the Event page put
//  back after a restart isn't counted as an open, and a Town open is counted once.
//

import XCTest
@testable import BlockParty

@MainActor
final class OpenerTests: XCTestCase {
    private let now = Date()

    private func card(_ id: String) -> FeedCardItem {
        FeedCardItem(UpcomingEvent(id: id, title: "Event \(id)", eventDate: "2026-12-12", startTime: "6 PM",
                                   location: nil, goingCount: 0, createdAt: "2026-10-06T16:08:20+00:00",
                                   clubName: nil, sourceName: "City of St. Joseph"))
    }

    private let sam = Neighbor(userId: "6f1c2a9e-3b4d-4e8f-9a1b-2c3d4e5f6a7b", displayName: "Sam", avatarUrl: nil, since: nil,
                               relation: .stranger, mutualFriends: 0)
    private let sewing = TownGroup(id: "sewing", name: "Joetown Sewing Circle", photos: [])

    private func row(_ type: FollowTargetType, _ id: String, _ name: String, kind: String? = nil,
                     picture: String? = nil, pictureKind: String? = nil) -> FollowRow {
        FollowRow(targetType: type, targetId: id, name: name, kind: kind, picture: picture, pictureKind: pictureKind)
    }

    private func poi(_ placeId: String, _ name: String, logo: Bool) -> POI {
        POI(id: placeId, placeId: "google-\(placeId)", name: name, lat: 45.56, lon: -94.32, family: .business,
            primaryType: "store", types: ["store"], address: nil, logoUrl: nil,
            searchLogo: logo ? SearchLogo.Row(url: URL(string: "https://example.com/logo-0.webp")!, hue: 354,
                                              chroma: true, wall: false) : nil,
            entryId: "entry-\(placeId)")
    }

    /// An opener over the session's models, the Town feed holding e1 and e2, Search a Place with a logo, one with none
    /// and Cathedral's school, and `groups` what a Groups read answers, read once when it holds any (nil: no signal).
    /// `later`: Events the feed's reads after the first add. `cards`: more the Town feed holds from the start.
    private func made(groups: [TownGroup]? = [], tab: Tab = .town, later: [String] = [],
                      cards: [FeedCardItem] = []) async -> (Opener, TownFeed, SearchModel, RealLifeActions, Box) {
        let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in })
        let entry = { [self] (id: String) in TownFeedEntry(card: card(id), leavesAt: now.addingTimeInterval(86_400)) }
        var entries = ["e1", "e2"].map(entry) + cards.map { TownFeedEntry(card: $0, leavesAt: now.addingTimeInterval(86_400)) }
        let feed = TownFeed(read: { entries }, actions: actions)
        await feed.refresh()
        entries += later.map(entry)
        let defaults = UserDefaults(suiteName: "OpenerTests")!
        defaults.removePersistentDomain(forName: "OpenerTests")
        let search = SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send),
                                 defaults: defaults, actions: actions)
        search.show([poi("place-logo", "Bruno Press", logo: true), poi("place-plain", "Plain Shop", logo: false)])
        search.show(schools: [LocalSchool(id: "cathedral", uuid: "u-cathedral", name: "Cathedral",
                                          schoolName: "Cathedral High School", logoUrl: "https://x/cathedral.webp",
                                          shortName: "Cathedral", colors: ["#002F6C", "#FFFFFF"])],
                    activities: [])
        let groupsServer = FakeServer()
        if let groups { groupsServer.answers["rpc/get_groups"] = .groups(groups) } else {
            groupsServer.failure = URLError(.notConnectedToInternet)
        }
        let townGroups = GroupsModel(supabase: Supabase(auth: FakeTokenProvider(), send: groupsServer.send))
        if groups?.isEmpty == false { await townGroups.read() }
        let friends = FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { _, _ in .stranger },
                                  hasAccount: { true })
        let opener = Opener(search: search, feed: feed, actions: actions, groups: townGroups, friends: friends)
        let box = Box(tab: tab)
        opener.tab = { box.tab }
        opener.select = { box.selected.append($0); box.tab = $0 }
        opener.openLink = { box.links.append($0) }
        opener.openOutside = { box.links.append($0) }
        opener.readNeighbor = { [sam] id in id == sam.userId ? sam : nil }
        opener.userId = { "me-1" }
        opener.hasAccount = { true }
        // A Place's page drawn already: it pushes at once (its wait is `testAPlacePageWaitsToSlideInWhole`).
        opener.placeDrawn = { _ in true }
        return (opener, feed, search, actions, box)
    }

    /// What the opener handed the shell: the tab and its switches, and the links it sent out.
    private final class Box {
        var tab: Tab
        var selected: [Tab] = []
        var links: [URL] = []
        init(tab: Tab) { self.tab = tab }
    }

    // MARK: Each page on the shell's stack

    /// Every page target goes on the one stack, as itself, from any door.
    func testEachPageGoesOnTheShellsStack() async {
        let (opener, _, _, _, _) = await made()
        let board = TownBoardRoute(board: .init(id: "b1", name: "City Council", following: false, next: nil), city: "City of St. Joseph")
        let cases: [(Opener.Target, AnyHashable)] = [
            (.event(card("e1")), card("e1")),
            (.group(sewing), sewing),
            (.person(sam), sam),
            (.team(Game.Team(followed: row(.team, "u-x", "X"))), Game.Team(followed: row(.team, "u-x", "X"))),
            (.townPage(.city), TownPageKind.city),
            (.board(board), board),
            (.chat(.messages), ChatRoute.messages),
            (.friends(.followers), FriendsRoute.followers),
            (.following, FollowingRoute()),
            (.notifications, NotificationsRoute()),
            // The Block Party tab's calendar button, on the week's day (five-tabs 13).
            (.calendar(Date(timeIntervalSince1970: 1_792_558_800)), CalendarRoute(day: Date(timeIntervalSince1970: 1_792_558_800))),
        ]
        for (count, (target, page)) in cases.enumerated() {
            XCTAssertTrue(opener.opens(target))
            opener.open(target)
            XCTAssertEqual(opener.last, .push(page))
            XCTAssertEqual(opener.path.count, count + 1)
        }
    }

    /// Backlog 20: your post's pill or bell row opens it past the Town feed's loaded cards, read by its id; one that
    /// can't be read opens Town.
    func testYourPostOpensWhenTheFeedHasntLoadedIt() async {
        let (opener, _, _, _, _) = await made()
        let old = TownPost(id: "p-old", poster: .init(id: "me-1", name: "Jesse"), words: "Last week", posted: now,
                           leavesAt: now.addingTimeInterval(86_400))
        opener.readPost = { $0 == old.id ? old : nil }
        await opener.openPost("p-old")?.value
        XCTAssertEqual(opener.last, .push(PostRoute(post: old)))
        await opener.openPost("gone")?.value
        XCTAssertEqual(opener.last, .tab(.town), "one that can't be read: Town")
    }

    // MARK: A host or a followed row (follows 08, deep-modules 10)

    /// A person, a page and a board open their pages; a board says whether you really follow it, and its City.
    func testAHostRowOpensItsPage() async {
        let (opener, _, _, actions, _) = await made()
        let person = row(.profile, sam.userId, "Sam")
        opener.open(.host(person))
        XCTAssertEqual(opener.last, .push(FollowedPersonRoute(row: person)))
        opener.open(.host(row(.page, "p-city", Town.cityPage)))
        XCTAssertEqual(opener.last, .push(TownPageKind.city))
        let council = row(.board, "b1", "City Council", kind: "City of Sartell")
        actions.read(following: [council.target])
        opener.open(.host(council))
        XCTAssertEqual(opener.last, .push(TownBoardRoute(board: .init(id: "b1", name: "City Council", following: true, next: nil),
                                                         city: "City of Sartell")))
    }

    /// A school's page opens as Search has it, its logo and colours from the first frame (inside-cards 33), from a host
    /// row too; one Search hasn't read opens from the row alone.
    func testASchoolOpensAsSearchHasIt() async throws {
        let (opener, _, search, _, _) = await made()
        let school = try XCTUnwrap(search.schools.compactMap(\.team).first)
        let host = row(.team, try XCTUnwrap(school.id), "Cathedral", picture: "https://x/c.png", pictureKind: "logo")
        opener.open(.host(host))
        XCTAssertEqual(opener.last, .push(Game.Team(followed: host)))
        XCTAssertEqual(search.asSearchHasIt(Game.Team(followed: host)), school, "the page swaps in Search's (ShellPages)")
        let other = Game.Team(followed: row(.team, "u-other", "Other"))
        XCTAssertEqual(search.asSearchHasIt(other), other)
    }

    /// A Place Search can open pushes its page onto the shell's stack as every page is (place-page-open 01), with a
    /// logo or without one (its initials circle), from a host row, Search or your own business row; one Search can't open,
    /// or an activity, doesn't open, and says so first.
    func testAPlacePushesItsPageWithOrWithoutALogo() async throws {
        let (opener, _, search, _, _) = await made()
        for id in ["place-logo", "place-plain"] {
            let place = row(.place, id, id)
            XCTAssertTrue(opener.opens(.host(place)), id)
            opener.open(.host(place))
            let item = try XCTUnwrap(search.items.first { $0.placeID == id })
            XCTAssertEqual(opener.last, .push(PlaceRoute(item: item)), id)
        }
        XCTAssertEqual(opener.path.count, 2, "one page each")
        let shop = try XCTUnwrap(search.items.first { $0.placeID == "place-logo" })
        opener.open(.place(shop))
        XCTAssertEqual(opener.last, .push(PlaceRoute(item: shop)))
        opener.openPlace(entry: try XCTUnwrap(shop.entryId))
        XCTAssertEqual(opener.last, .push(PlaceRoute(item: shop)))
        XCTAssertEqual(opener.path.count, 4)
        for dead in [row(.place, "place-unknown", "Gone"), row(.activity, "a1", "Volleyball")] {
            XCTAssertFalse(opener.opens(.host(dead)), dead.name)
            opener.open(.host(dead))
            XCTAssertEqual(opener.last, .nothing, dead.name)
        }
        opener.openPlace(entry: "not-a-place")
        XCTAssertEqual(opener.last, .nothing)
        XCTAssertEqual(opener.path.count, 4)
    }

    /// A Place whose cover photo or Events aren't read yet waits on them before its page slides in, so it arrives whole
    /// (place-page-open 01); a second tap meanwhile opens nothing more, and a read that hangs waits `placeWait` at most.
    func testAPlacePageWaitsToSlideInWhole() async throws {
        let (opener, _, search, _, _) = await made()
        let shop = try XCTUnwrap(search.items.first { $0.placeID == "place-logo" })
        var reads = 0
        opener.placeDrawn = { _ in false }
        opener.readPlace = { _ in reads += 1 }
        let open = try XCTUnwrap(opener.open(.place(shop)), "it waits on the read")
        XCTAssertEqual(opener.path.count, 0, "nothing slides in before the read")
        XCTAssertNil(opener.open(.place(shop)), "a second tap opens nothing more")
        await open.value
        XCTAssertEqual(reads, 1)
        XCTAssertEqual(opener.path.count, 1)
        XCTAssertEqual(opener.last, .push(PlaceRoute(item: shop)))

        opener.readPlace = { _ in try? await Task.sleep(for: .seconds(5)) }
        opener.placeWait = .milliseconds(10)
        let hung = try XCTUnwrap(opener.open(.place(shop)))
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(opener.path.count, 2, "a read that hangs still opens the page")
        hung.cancel()
        await hung.value
        XCTAssertEqual(opener.path.count, 2, "and once only")
    }

    /// A crowd's pill or row opens its Event's insights once read, else the page's Insights; a read that hangs opens the
    /// page's Insights after `insightWait`, once (business-accounts 28).
    func testACrowdOpensItsEventInsightsOrThePagesAfterAWait() async throws {
        let (opener, _, _, _, _) = await made()
        let crowd = HelloItem.Crowd(eventId: "e1", title: "Trivia Night", going: 64, record: nil, kind: "place",
                                    target: "bad-habit-brewing", name: "Bad Habit", picture: nil, photo: false,
                                    ended: Date(), line: "64 neighbours were Going to Trivia Night", confetti: nil)
        let item = Insights.Item(id: "e1", kind: "event", title: "Trivia Night", day: "2026-11-25", time: "7:00 PM",
                                 image: nil, views: 5, viewsAll: 5, peopleAll: 1, hearts: 0, comments: 0, shares: 0,
                                 going: 64, opens: 1)
        opener.readInsight = { _ in item }
        await opener.openInsights(crowd).value
        XCTAssertEqual(opener.last, .push(AnyHashable(InsightsItemRoute(item: item))))

        opener.readInsight = { _ in try? await Task.sleep(for: .seconds(5)); return item }
        opener.insightWait = .milliseconds(10)
        let before = opener.path.count
        let hung = opener.openInsights(crowd)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(opener.path.count, before + 1, "a read that hangs still opens Insights")
        XCTAssertEqual(opener.last, .push(AnyHashable(InsightsRoute())))
        hung.cancel()
        await hung.value
        XCTAssertEqual(opener.path.count, before + 1, "and once only")
    }

    /// A card's host mark opens the host its card carries at once (codebase-health-3 10): no await, so no read. One with
    /// no page of its own, or none (a card from before it said included, codebase-health-3 22), opens the Event.
    func testACardOpensTheHostItCarriesWithNoRead() async {
        let (opener, _, _, _, _) = await made()
        let door: HostOpener = opener.hostDoor
        var item = card("e1")
        item.host = row(.page, "p-city", Town.cityPage)
        XCTAssertEqual(door.openCarried(item), true)
        XCTAssertEqual(opener.last, .push(TownPageKind.city))
        item.host = row(.place, "place-unknown", "Gone")
        XCTAssertEqual(door.openCarried(item), false, "no page of its own")
        XCTAssertEqual(opener.last, .push(item))
        item.host = nil
        XCTAssertEqual(door.openCarried(item), false, "no host")
        XCTAssertEqual(opener.last, .push(item))
    }

    /// The shell's host door is the opener's, so a card, an Event page and Following all ask the same rule.
    func testTheHostDoorIsTheOpeners() async throws {
        let (opener, _, search, _, _) = await made()
        let place = row(.place, "place-plain", "Plain Shop")
        XCTAssertTrue(opener.hostDoor.opens(place))
        opener.hostDoor.open(place)
        let item = try XCTUnwrap(search.items.first { $0.placeID == "place-plain" })
        XCTAssertEqual(opener.last, .push(PlaceRoute(item: item)))
        opener.hostDoor.push(sewing)
        XCTAssertEqual(opener.last, .push(sewing))
    }

    /// A link in a post's words or a comment's (break-it 27): a #tag opens its own page, a name its page, and a Place
    /// Search can't open says nothing opened, so a comment's sheet stays up.
    func testAWordsLinkOpensItsPage() async throws {
        let (opener, _, search, _, _) = await made()
        let door: HostOpener = opener.hostDoor
        XCTAssertTrue(door.openWords(.tag("JoeTownNights")))
        XCTAssertEqual(opener.last, .push(TagRoute(tag: "JoeTownNights")))
        XCTAssertTrue(door.openWords(.name(AtName(kind: .place, id: "place-plain", name: "Plain Shop"))))
        let item = try XCTUnwrap(search.items.first { $0.placeID == "place-plain" })
        XCTAssertEqual(opener.last, .push(PlaceRoute(item: item)))
        let before = opener.path.count
        XCTAssertFalse(door.openWords(.name(AtName(kind: .place, id: "place-unknown", name: "Gone"))))
        XCTAssertEqual(opener.path.count, before, "nothing pushed")
    }

    // MARK: Tabs, the map, News and links

    /// A tab target switches only when another tab is up.
    func testATabSwitchesOnlyWhenAnotherIsUp() async {
        let (opener, _, _, _, box) = await made(tab: .town)
        opener.open(.tab(.town))
        XCTAssertEqual(box.selected, [])
        opener.open(.tab(.search))
        XCTAssertEqual(box.selected, [.search])
    }

    /// Your own name, on your comment, your post or your Event, opens your Profile, and never a second one over it (BP
    /// app backlog 179).
    func testYourOwnNameOpensYourProfile() async {
        let (opener, _, _, _, _) = await made()
        opener.open(.host(row(.profile, "ME-1", "You")))
        XCTAssertEqual(opener.last, .push(ProfileRoute()))
        opener.open(.host(row(.profile, "me-1", "You")))
        XCTAssertEqual(opener.path.count, 1)
    }

    /// Your Profile is a page on the shell's stack, over whatever tab is up (you-tab 17): no tab changes.
    func testYourProfilePushesOverTheTab() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        opener.open(.profile)
        XCTAssertEqual(opener.last, .push(ProfileRoute()))
        XCTAssertEqual(opener.path.count, 1)
        XCTAssertEqual(box.selected, [])
    }

    /// A second tap while it slides in, or a claim's alert while it is open, never stacks a second Profile; once
    /// you're back off it, it opens again.
    func testYourProfileNeverStacks() async {
        let (opener, _, _, _, _) = await made(tab: .town)
        opener.open(.profile)
        opener.open(.profile)
        XCTAssertEqual(opener.path.count, 1)
        opener.path.removeLast()
        opener.open(.profile)
        XCTAssertEqual(opener.path.count, 1)
    }

    /// A tap on an alert while the bell is the page on top never stacks a second bell (BP app break-it 51), back from
    /// one of its rows too; with another page over it or in its place, the tap opens it.
    func testTheBellNeverStacks() async {
        let (opener, _, _, _, _) = await made(tab: .town)
        opener.open(.notifications)
        opener.open(.notifications)
        XCTAssertEqual(opener.path.count, 1)
        opener.open(.person(sam))
        opener.path.removeLast()
        opener.open(.notifications)
        XCTAssertEqual(opener.path.count, 1, "back from a row's page")

        opener.path.append(sam)   // a row's own `NavigationLink`, which the opener never hears of
        opener.open(.notifications)
        XCTAssertEqual(opener.path.count, 3, "under another page it isn't on top")

        opener.path.removeLast(3)
        opener.path.append(sam)
        opener.open(.notifications)
        XCTAssertEqual(opener.path.count, 2, "the bell left, and another page is where it was")
    }

    /// You's Find Groups: the Friends tab, asked to turn to its Groups tab (you-tab 16).
    func testFindGroupsOpensTheFriendsGroupsTab() async {
        let (opener, _, _, _, box) = await made(tab: .town)
        opener.open(.profile)
        opener.open(.friendsTab(.groups))
        XCTAssertEqual(box.selected, [.friends])
        XCTAssertEqual(opener.askFriendsTab, .groups)
        XCTAssertEqual(opener.path.count, 0, "off your Profile, so the Friends tab shows (you-tab 17)")
    }

    /// A picked post's "In Community": the Friends tab, asked to turn to Community (friends 24).
    func testInCommunityOpensTheCommunityTab() async {
        let (opener, _, _, _, box) = await made(tab: .town)
        opener.open(.friendsTab(.community))
        XCTAssertEqual(box.selected, [.friends])
        XCTAssertEqual(opener.askFriendsTab, .community)
    }

    /// View on Map: our map on the Event's spot; with no spot known, Apple Maps at its place; the tap is counted.
    func testViewOnMap() async {
        let (opener, feed, _, _, box) = await made()
        var spotted = card("e1")
        spotted.spot = .at(.init(latitude: 45.56, longitude: -94.32))
        opener.open(.map(spotted))
        XCTAssertTrue(opener.showMap)
        XCTAssertEqual(opener.mapDoor.ask?.event.id, "e1")
        XCTAssertEqual(opener.mapDoor.ask?.fromPage, false)
        XCTAssertEqual(feed.views.unsent.last, FeedAction(itemID: "e1", kind: .map))
        opener.showMap = false
        var placed = card("e2")
        placed.location = "College Ave"
        opener.open(.map(placed))
        XCTAssertFalse(opener.showMap)
        XCTAssertEqual(box.links.count, 1)
    }

    /// News opens its page when its post's words are read, else its post, counted as a found link.
    func testNewsOpensItsPageOrItsPost() async {
        let (opener, feed, _, _, box) = await made()
        let post = URL(string: "https://www.facebook.com/x/posts/1")!
        let read = TownNews(id: "n1", place: "The House", words: "Soup's on.", post: post, leavesAt: .distantFuture)
        opener.hasWords = { _ in true }
        await opener.open(.news(read))?.value
        XCTAssertEqual(opener.last, .push(NewsRoute(news: read)))
        opener.hasWords = { _ in false }
        await opener.open(.news(read))?.value
        XCTAssertEqual(opener.last, .link(post))
        XCTAssertEqual(box.links, [post])
        XCTAssertEqual(feed.views.unsent.last, FeedAction(itemID: "n1", kind: .link, onNews: true))
    }

    /// A Newsroom's website story opens its page at once, its summary read or not (news 07); a business's website still
    /// opens the site.
    func testANewsroomsWebsiteStoryOpensItsPage() async {
        let (opener, _, _, _, box) = await made()
        opener.hasWords = { _ in false }
        let site = URL(string: "https://knsiradio.com/2026/12/31/tree-pickup/")!
        var story = TownNews(id: "s1", place: "KNSI", words: "Put it out by 7 AM.", post: site, leavesAt: .distantFuture)
        XCTAssertNil(opener.open(.news(story)))
        XCTAssertEqual(opener.last, .link(site), "a business's website")
        XCTAssertEqual(box.links, [site])
        story.newsroom = true
        XCTAssertNil(opener.open(.news(story)), "the page waits on no read")
        XCTAssertEqual(opener.last, .push(NewsRoute(news: story)))
        XCTAssertEqual(box.links, [site], "the outlet's site stays shut")
    }

    /// The hello pill: an Event while the Town feed has it, at once with no read, though a page is known; gone, with no
    /// page known, Town (added-pill 03).
    func testTheHelloPillOpensWhatItNames() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        let school = Game.Team(followed: row(.team, "u-cathedral", "Cathedral"))
        opener.open(hello: .eventID("e2", page: school))
        XCTAssertEqual(opener.last, .push(card("e2")), "on the Town feed: its Event")
        opener.open(hello: .eventID("gone", page: nil))
        XCTAssertEqual(box.selected, [.town])
    }

    /// A final whose game has left the Town feed opens its school's page, the one the bell's final row opens, not Town
    /// (added-pill 03).
    func testAFinalGoneFromTheTownFeedOpensItsSchoolsPage() async throws {
        let (opener, _, _, _, box) = await made(tab: .search)
        let final = try XCTUnwrap(HelloItem.Final(TeamFinal.sample(won: true)))
        let tap = try XCTUnwrap(HelloItem(what: .final(final), at: now).message(town: [])?.target)
        opener.open(hello: tap)
        let page = try XCTUnwrap(final.teamPage)
        XCTAssertEqual(page.id, "65ff8993-eb57-4c99-bdf9-94e8523ce960")
        XCTAssertEqual(opener.last, .push(page), "Saint John's page")
        XCTAssertEqual(box.selected, [], "not Town")
    }

    // MARK: What you follow, by its name (added-pill 04)

    /// A card of what you follow, with its host as the Town feed names it.
    private func hosted(_ id: String, host: String, game: Game? = nil) -> FeedCardItem {
        var made = card(id)
        made.hostName = host
        made.game = game
        return made
    }

    private func game(_ json: String) -> Game {
        try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    /// Albany at home to ROCORI, read from Albany's calendar, so Albany hosts it. Only ROCORI has a page.
    private var awayGame: Game {
        game("""
        {"sport": "Boys Basketball", "occasion": null,
         "teams": [{"name": "Albany", "short": "Albany", "logo": "https://x/albany.png", "id": "u-albany"},
                   {"name": "ROCORI", "short": "ROCORI", "logo": "https://x/rocori.png", "id": "u-rocori", "local": true}]}
        """)
    }

    private var rocori: FollowRow {
        row(.team, "u-rocori", "ROCORI", kind: "team", picture: "https://x/rocori-crest.png", pictureKind: "logo")
    }

    /// ROCORI's page, also when its Event is an away game read from Albany's calendar with Albany as its host: your own
    /// follow of ROCORI opens as its Following row does; with the follows read failed, your side of the game. Never
    /// Albany's.
    func testWhatYouFollowOpensYourSchoolsPageForAnAwayGame() async throws {
        let (opener, _, _, _, _) = await made()
        let away = hosted("away", host: "Albany High School", game: awayGame)
        try XCTUnwrap(opener.hostDoor.followed("ROCORI", in: [away], follows: [rocori]))()
        XCTAssertEqual(opener.last, .push(Game.Team(followed: rocori)))
        try XCTUnwrap(opener.hostDoor.followed("ROCORI", in: [away], follows: nil))()
        let side = try XCTUnwrap(awayGame.teams.last)
        XCTAssertEqual(side.id, "u-rocori")
        XCTAssertEqual(opener.last, .push(side), "no follows: your side of the game, not Albany")
    }

    /// A starred activity isn't in the Following list: its game's own side opens its school's page.
    func testAStarredActivityOpensItsSchoolsPage() async throws {
        let (opener, _, _, _, _) = await made()
        let volleyball = game("""
        {"sport": "Volleyball", "occasion": null,
         "teams": [{"name": "Sartell", "short": "Sartell", "logo": "https://x/sartell.png", "id": "u-sartell"},
                   {"name": "Cathedral", "short": "Cathedral", "logo": "https://x/cathedral.png", "id": "u-cathedral",
                    "local": true}]}
        """)
        let match = hosted("v1", host: "Sartell High School", game: volleyball)
        try XCTUnwrap(opener.hostDoor.followed("Cathedral Volleyball (girls)", in: [match], follows: []))()
        XCTAssertEqual(opener.last, .push(volleyball.teams[1]))
    }

    /// A followed Place, person and Town page open their pages as their Following rows do; a Group you're in, which the Following list doesn't hold, opens from its Event. A Place Search can't
    /// open, or a Group's name on an Event the Group doesn't host, is no page.
    func testWhatYouFollowOpensItsOwnPage() async throws {
        let (opener, _, search, _, _) = await made(groups: [sewing])
        let place = row(.place, "place-logo", "Bruno Press")
        let person = row(.profile, sam.userId, "Sam")
        let city = row(.page, "p-city", Town.cityPage)
        let follows = [place, person, city, row(.place, "place-unknown", "Gone")]
        try XCTUnwrap(opener.hostDoor.followed("Bruno Press", in: [], follows: follows))()
        let shop = try XCTUnwrap(search.items.first { $0.placeID == "place-logo" })
        XCTAssertEqual(opener.last, .push(PlaceRoute(item: shop)))
        try XCTUnwrap(opener.hostDoor.followed("Sam", in: [], follows: follows))()
        XCTAssertEqual(opener.last, .push(FollowedPersonRoute(row: person)))
        try XCTUnwrap(opener.hostDoor.followed(Town.cityPage, in: [], follows: follows))()
        XCTAssertEqual(opener.last, .push(TownPageKind.city))
        var knit = hosted("knit", host: sewing.name)
        knit.groupID = sewing.id
        try XCTUnwrap(opener.hostDoor.followed(sewing.name, in: [knit], follows: follows))()
        XCTAssertEqual(opener.last, .push(sewing))
        XCTAssertNil(opener.hostDoor.followed("Gone", in: [hosted("g1", host: "Gone")], follows: follows))
        XCTAssertNil(opener.hostDoor.followed(sewing.name, in: [card("e1")], follows: follows))
    }

    /// The bell's "ROCORI added 2 events." opens ROCORI's page; with no page known, its newest Event while the Town
    /// feed has it; one left on the feed opens it (added-pill 07). "added an event: …" opens its Event, though ROCORI's
    /// page is known.
    func testTheBellsAddedRowOpensWhatItNames() async throws {
        let away = hosted("away", host: "Albany High School", game: awayGame)
        let concert = hosted("concert", host: "Paramount Center")
        let (opener, _, _, _, _) = await made(cards: [concert, away])
        func added(_ name: String, _ ids: [String]) -> HelloItem {
            HelloItem(what: .added(HelloItem.Added(name: name, day: "2026-12-01", eventId: ids[0], title: "", eventDate: nil,
                                                   startTime: nil, count: ids.count, picture: nil, pictureIsPhoto: false,
                                                   photo: nil, eventIds: ids)), at: now)
        }
        let mine = [rocori]
        opener.follows = { mine }
        try XCTUnwrap(opener.bellRow(added("ROCORI", ["away", "concert"])))()
        XCTAssertEqual(opener.last, .push(Game.Team(followed: rocori)))
        let unknown = [row(.place, "place-unknown", "Paramount Center")]
        opener.follows = { unknown }
        try XCTUnwrap(opener.bellRow(added("Paramount Center", ["concert", "away"])))()
        XCTAssertEqual(opener.last, .push(NoticeEventRoute(item: concert)), "no page known: the newest Event")
        try XCTUnwrap(opener.bellRow(added("Paramount Center", ["gone", "concert"])))()
        XCTAssertEqual(opener.last, .push(NoticeEventRoute(item: concert)),
                       "the newest has left the Town feed: the one left, as the row's \"added an event\" says")
        XCTAssertNil(opener.bellRow(added("Paramount Center", ["gone"])), "none left and no page known: nothing")
        opener.follows = { mine }
        try XCTUnwrap(opener.bellRow(added("ROCORI", ["away"])))()
        XCTAssertEqual(opener.last, .push(NoticeEventRoute(item: away)), "one Event: that Event")
    }

    /// The bell's "added" row is never dead (added-pill review): once its Events have left the Town feed it opens the
    /// page kept on the item when they were found, your own follow of it still first; a one-Event row too.
    func testTheBellsAddedRowOpensItsKeptPageOnceItsEventsHaveGone() async throws {
        let (opener, _, _, _, _) = await made(groups: [sewing])
        var away = hosted("away", host: "Albany High School", game: awayGame)
        away.followed = "ROCORI"
        var concert = hosted("concert", host: "Paramount Center")
        concert.followed = "ROCORI"
        let rocoriAdded = try XCTUnwrap(HelloItem.Added.found([away, concert], now: now).first)
        XCTAssertEqual(rocoriAdded.count, 2)
        let rocoriItem = HelloItem(what: .added(rocoriAdded), at: now)
        opener.follows = { nil }
        try XCTUnwrap(opener.bellRow(rocoriItem))()
        let side = try XCTUnwrap(awayGame.teams.last)
        XCTAssertEqual(opener.last, .push(side), "gone from the feed: ROCORI's page, kept")
        let mine = [rocori]
        opener.follows = { mine }
        try XCTUnwrap(opener.bellRow(rocoriItem))()
        XCTAssertEqual(opener.last, .push(Game.Team(followed: rocori)), "your own follow first")

        var knit = hosted("knit", host: sewing.name)
        knit.followed = sewing.name
        knit.groupID = sewing.id
        let sewingItem = HelloItem(what: .added(try XCTUnwrap(HelloItem.Added.found([knit], now: now).first)), at: now)
        opener.follows = { [] }
        try XCTUnwrap(opener.bellRow(sewingItem))()
        XCTAssertEqual(opener.last, .push(sewing), "one Event gone from the feed: its Group's page")
    }

    // MARK: A notification's tap, from its hello pill and from its bell row (BP app codebase-health-5 02)

    /// Every kind, for the table below: a new one doesn't build until `kind` names it here, and the table fails
    /// until it has a row.
    private enum Kind: CaseIterable {
        case joined, accepted, final, added, posted, post, claim, request, crowd, attended
    }

    private func kind(_ what: HelloItem.What) -> Kind {
        switch what {
        case .joined: .joined
        case .accepted: .accepted
        case .final: .final
        case .added: .added
        case .posted: .posted
        case .post: .post
        case .claim: .claim
        case .request: .request
        case .crowd: .crowd
        case .attended: .attended
        }
    }

    /// Every kind of notification, a row for each state it has: what a tap on its hello pill opens, and what a tap on
    /// its bell row opens (nil: nothing). `.hello` is the pill's own target, opened as the pill opens it. Four rows
    /// differ: an "added" one, your Event waiting, a linked Claim with no Place, and the Event you went to, which the
    /// bell never lists. A final and a post that didn't go up open what their pill opens (codebase-health-5 15).
    func testEachKindsPillAndBellRowOpen() async throws {
        let (opener, feed, _, _, _) = await made()
        opener.follows = { nil }
        let town = feed.events
        let e1 = try XCTUnwrap(feed.cards.first { $0.id == "e1" })
        let final = try XCTUnwrap(HelloItem.Final(TeamFinal.sample(won: true)))
        let school = try XCTUnwrap(final.teamPage)
        let noPage = try JSONDecoder().decode(HelloItem.Final.self,
                                              from: Data(#"{"eventId": "g9", "team": "Gusties", "text": "Gusties beat Tommies 3–1"}"#.utf8))
        let added = HelloItem.Added(name: "City of St. Joseph", day: "2026-12-01", eventId: "e1", title: "Event e1",
                                    eventDate: nil, startTime: nil, count: 1, picture: nil, pictureIsPhoto: false, photo: nil,
                                    eventIds: ["e1"])
        func posted(live: Bool, turnedDown: Bool? = nil) -> HelloItem.Posted {
            HelloItem.Posted(eventId: "mine", title: "Seed Swap", photo: nil, live: live, eventDate: "2026-12-12",
                             startTime: "18:00", location: "Bad Habit Brewing", turnedDown: turnedDown)
        }
        func post(up: Bool) -> HelloItem.Post { HelloItem.Post(id: "p1", picture: nil, photo: false, up: up) }
        let review = HelloItem.Post(id: "p2", picture: nil, photo: false, up: false, words: "Lost cat", photos: [])
        func claim(entry: String?, linked: Bool) -> HelloItem.Claim {
            HelloItem.Claim(id: "c1", entry: entry, place: "Bruno Press", logo: nil, linked: linked, at: now)
        }
        let turnedDown = claim(entry: "entry-place-logo", linked: false)
        let request = HelloItem.Request(id: "r1", name: "Joe's Pizza", why: nil, at: now)
        let crowd = HelloItem.Crowd(eventId: "e1", title: "Trivia Night", going: 64, record: nil, kind: "place",
                                    target: "bad-habit-brewing", name: "Bad Habit Brewing", picture: nil, photo: false,
                                    ended: now, line: "64 neighbours were Going to Trivia Night", confetti: nil)
        let attended = HelloItem.Attended(try XCTUnwrap(town.first { $0.item.id == "e1" }), week: "2026-12-07",
                                          line: "You made it to Event e1")

        let table: [(String, HelloItem.What, pill: HelloDrop.Target?, bell: HelloItem.Bell?)] = [
            ("a contact joined", .joined(sam), .person(sam), .hello(.person(sam))),
            ("a friend request accepted", .accepted(sam), .person(sam), .hello(.person(sam))),
            ("a final, its school has a page", .final(final), .eventID(final.eventId, page: school),
             .hello(.eventID(final.eventId, page: school))),
            ("a final, no page", .final(noPage), .eventID("g9", page: nil), .hello(.eventID("g9", page: nil))),
            // Which page or Event the bell's "added" row opens is the Opener's rule, held by the two tests above
            // (`testTheBellsAddedRowOpensWhatItNames`, `…OpensItsKeptPageOnceItsEventsHaveGone`).
            ("what you follow added an Event", .added(added), .event(e1), .added(added)),
            ("your Event, live", .posted(posted(live: true)), .event(posted(live: true).card), .event(posted(live: true).card)),
            ("your Event, waiting for Review", .posted(posted(live: false)), .town, nil),
            ("your Event, turned down", .posted(posted(live: false, turnedDown: true)),
             .newEvent(posted(live: false, turnedDown: true)), .hello(.newEvent(posted(live: false, turnedDown: true)))),
            ("your post, up", .post(post(up: true)), .post("p1"), .hello(.post("p1"))),
            ("your post didn't go up", .post(post(up: false)), .newPost, .hello(.newPost)),
            ("your post turned down in Review", .post(review), .postAgain(review), .hello(.postAgain(review))),
            ("your Claim linked, a Place", .claim(claim(entry: "entry-place-logo", linked: true)),
             .place("entry-place-logo"), .hello(.place("entry-place-logo"))),
            ("your Claim linked, no Place", .claim(claim(entry: nil, linked: true)), .town, nil),
            ("your Claim turned down", .claim(turnedDown), .mail(turnedDown.mail), .hello(.mail(turnedDown.mail))),
            ("your request turned down", .request(request), .addBusiness, .hello(.addBusiness)),
            ("your Event's crowd", .crowd(crowd), .insights(crowd), .hello(.insights(crowd))),
            ("the Event you went to", .attended(attended), .event(attended.card), nil),
        ]
        for (name, what, pill, bell) in table {
            let item = HelloItem(what: what, at: now)
            XCTAssertEqual(item.message(town: town, now: now)?.target, pill, "the pill: \(name)")
            XCTAssertEqual(item.bell, bell, "the bell row: \(name)")
            XCTAssertEqual(opener.bellRow(item) == nil, bell == nil, "a row that opens nothing stays still: \(name)")
        }
        XCTAssertEqual(Set(table.map { kind($0.1) }), Set(Kind.allCases), "every kind has a row")
    }

    /// Each thing a bell row opens lands where it did when the bell's page decided it: the pill's target the pill's
    /// way, a final's school's page, and your own Event's page as one not counted as a Town feed open.
    func testABellRowsTapLandsWhereItDid() async throws {
        let (opener, feed, _, _, box) = await made()
        let final = try XCTUnwrap(HelloItem.Final(TeamFinal.sample(won: true)))
        try XCTUnwrap(opener.bellRow(HelloItem(what: .final(final), at: now)))()
        XCTAssertEqual(opener.last, .push(try XCTUnwrap(final.teamPage)), "a final whose game left Town: its school's page")
        XCTAssertEqual(box.selected, [])
        // A final whose game Town has: the game's page, as its pill; one with no page and no game: Town, never dead.
        let onTown = try JSONDecoder().decode(HelloItem.Final.self,
                                              from: Data(#"{"eventId": "e2", "team": "Gusties", "text": "Gusties beat Tommies 3–1"}"#.utf8))
        try XCTUnwrap(opener.bellRow(HelloItem(what: .final(onTown), at: now)))()
        XCTAssertEqual(opener.last, .push(NoticeEventRoute(item: card("e2"))), "a final on Town: its game's page, not counted")
        let nowhere = try JSONDecoder().decode(HelloItem.Final.self,
                                               from: Data(#"{"eventId": "gone", "team": "Gusties", "text": "Gusties beat Tommies 3–1"}"#.utf8))
        try XCTUnwrap(opener.bellRow(HelloItem(what: .final(nowhere), at: now)))()
        XCTAssertEqual(opener.last, .tab(.town), "a final with no game and no page: Town")
        XCTAssertTrue(opener.path.isEmpty, "off the bell's page, so Town shows")

        // A post that didn't go up: New post again, as its pill.
        var newPosts = 0
        opener.newPost = { newPosts += 1 }
        try XCTUnwrap(opener.bellRow(HelloItem(what: .post(HelloItem.Post(id: "p1", picture: nil, photo: false, up: false)),
                                               at: now)))()
        XCTAssertEqual(newPosts, 1, "a post that didn't go up: New post")
        // Turned down in Review: New post with its words and photos (BP app break-it 55).
        var again: [HelloItem.Post] = []
        opener.postAgain = { again.append($0) }
        let review = HelloItem.Post(id: "p2", picture: nil, photo: false, up: false, words: "Lost cat", photos: [])
        try XCTUnwrap(opener.bellRow(HelloItem(what: .post(review), at: now)))()
        XCTAssertEqual(again, [review], "a post turned down in Review: New post with what it said")
        XCTAssertEqual(newPosts, 1)

        try XCTUnwrap(opener.bellRow(HelloItem(what: .accepted(sam), at: now)))()
        XCTAssertEqual(opener.last, .push(sam), "a neighbour: their page, as the pill's")

        let claim = HelloItem.Claim(id: "c1", entry: nil, place: "Bruno Press", logo: nil, linked: false, at: now)
        try XCTUnwrap(opener.bellRow(HelloItem(what: .claim(claim), at: now)))()
        XCTAssertEqual(box.links, [claim.mail], "a Claim turned down: the email, as the pill's")

        // Your own Event the Town feed has: the feed's card. One it hasn't: the card made from what was sent.
        func mine(_ id: String) -> HelloItem.Posted {
            HelloItem.Posted(eventId: id, title: "Seed Swap", photo: nil, live: true, eventDate: "2026-12-12",
                             startTime: "18:00", location: "Bad Habit Brewing")
        }
        try XCTUnwrap(opener.bellRow(HelloItem(what: .posted(mine("e2")), at: now)))()
        XCTAssertEqual(opener.last, .push(NoticeEventRoute(item: try XCTUnwrap(feed.cards.first { $0.id == "e2" }))))
        try XCTUnwrap(opener.bellRow(HelloItem(what: .posted(mine("far-off")), at: now)))()
        XCTAssertEqual(opener.last, .push(NoticeEventRoute(item: mine("far-off").card)))
    }

    // MARK: A code or a Group's link from the camera

    /// A neighbour's code waits for the app to be ready, then opens their page once, over the map.
    func testACodeWaitsThenOpensOnce() async {
        let (opener, _, _, _, _) = await made()
        var waiting = Opener.Waiting()
        waiting.opened(YourCode.link(for: sam.userId), signedOut: false)
        XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
        XCTAssertEqual(opener.path.count, 0)
        opener.showMap = true
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(sam))
        XCTAssertFalse(opener.showMap)
        XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty)
        XCTAssertEqual(opener.path.count, 1)
    }

    private let codeLink = YourCode.link(for: "6f1c2a9e-3b4d-4e8f-9a1b-2c3d4e5f6a7b")

    /// Opened with no account, the request goes by itself; nothing shows it was caught, so scanning again with an
    /// account still sends it; opened with one, Add friend is theirs to tap.
    func testACodeOpenedWithNoAccountSendsTheRequest() {
        var waiting = Opener.Waiting()
        XCTAssertTrue(waiting.opened(codeLink, signedOut: true))
        XCTAssertTrue(waiting.opened(codeLink, signedOut: false))
        XCTAssertFalse(waiting.opened(URL(string: "https://example.com/nothing")!, signedOut: false), "not a code")
        XCTAssertEqual(waiting.take(ready: true), [.code(sam.userId, addFriend: true)])

        waiting.opened(codeLink, signedOut: false)
        XCTAssertEqual(waiting.take(ready: true), [.code(sam.userId, addFriend: false)])
    }

    /// With the app closed, the code can land before the launch has looked for a kept account.
    func testACodeOpenedWhileTheLaunchLooksSendsTheRequestOnlyIfItFindsNoAccount() {
        var none = Opener.Waiting()
        none.opened(codeLink, signedOut: false)
        none.foundNoAccount()
        XCTAssertEqual(none.take(ready: true), [.code(sam.userId, addFriend: true)])

        var nothing = Opener.Waiting()
        nothing.foundNoAccount()
        XCTAssertEqual(nothing.take(ready: true), [], "no code, nothing to open")
        nothing.tapped(.bell)
        nothing.foundNoAccount()
        XCTAssertEqual(nothing.take(ready: true), [.tap(.bell)], "only a code changes")
    }

    /// A link that isn't ours, or a code with no real id, leaves what waits alone.
    func testAnythingElseOpenedLeavesWhatWaits() {
        var waiting = Opener.Waiting()
        waiting.opened(URL(string: "https://example.com/n/\(sam.userId)")!, signedOut: true)
        XCTAssertEqual(waiting.kinds, [])
        waiting.opened(codeLink, signedOut: true)
        waiting.opened(URL(string: "blockparty://neighbor/not-an-id")!, signedOut: true)
        XCTAssertEqual(waiting.kinds, [.code(sam.userId, addFriend: true)])
    }

    /// Signing out, or any account ending, drops what waits: it isn't the next person's.
    func testAnAccountThatEndsDropsAWaitingTap() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        var waiting = Opener.Waiting()
        waiting.tapped(.town)
        waiting.forget()
        XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty)
        waiting.opened(codeLink, signedOut: true)
        waiting.forget()
        XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty)
        XCTAssertEqual(opener.last, .nothing)
        XCTAssertEqual(box.selected, [])
    }

    /// One of each kind waits at once, a newer one of a kind in its place, and they open together; a code opened
    /// with no account keeps sending the request when another link comes.
    func testOneOfEachKindWaits() {
        let group = "4c2d8e1f-6a3b-4f5c-9d7e-8b1a2c3d4e5f", event = "8a1c2b3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"
        var waiting = Opener.Waiting()
        waiting.tapped(.chat("c1"))
        waiting.opened(codeLink, signedOut: true)
        waiting.opened(EventLink.link(for: event)!, signedOut: false)
        waiting.opened(GroupLink.link(for: group)!, signedOut: false)
        waiting.tapped(.bell)
        waiting.tapped(.town)
        waiting.opened(codeLink, signedOut: false)
        XCTAssertEqual(waiting.take(ready: true), [.code(sam.userId, addFriend: true), .groupLink(group),
                                                   .eventLink(event), .tap(.town), .tap(.chat("c1"))])
    }

    /// An alert's bell, Town or You waits for the app to be ready, then opens once.
    func testAnAlertsPageWaitsThenOpensOnce() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        var waiting = Opener.Waiting()
        waiting.tapped(.bell)
        XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
        XCTAssertEqual(opener.path.count, 0, "the launch or the Done island is still up")
        opener.openWaiting(&waiting, ready: true)
        XCTAssertEqual(opener.last, .push(AnyHashable(NotificationsRoute())))
        opener.openWaiting(&waiting, ready: true)
        XCTAssertEqual(opener.path.count, 1, "once")

        waiting.tapped(.town)
        opener.openWaiting(&waiting, ready: true)
        XCTAssertEqual(opener.last, .tab(.town))
        waiting.tapped(.you)
        opener.openWaiting(&waiting, ready: true)
        XCTAssertEqual(box.selected, [.town], "a claim's alert opens your Profile, not a tab")
        XCTAssertEqual(opener.last, .push(ProfileRoute()))
    }

    /// An alert's link opens as the same link from anywhere: its Event's page.
    func testAnAlertsLinkWaitsLikeAnyLink() async {
        let (opener, _, _, _, _) = await made()
        var waiting = Opener.Waiting()
        waiting.tapped(.link(YourCode.link(for: sam.userId)))
        XCTAssertEqual(waiting.kinds, [.code(sam.userId, addFriend: false)], "an alert never sends a friend request")
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(sam))
    }

    /// An alert's chat waits, then opens once from a fresh read of your chats; one not in the list opens Messages.
    func testAnAlertsChatOpensItOrMessages() async {
        let (opener, _, _, _, _) = await made()
        let chat = Chat(chatId: "c1", kind: .direct, name: nil, others: [], lastKind: "text", lastBody: "hi",
                        lastMine: false, lastSender: nil, lastAt: "", unread: true, request: false, waiting: false,
                        event: nil, lastHost: false, isHost: false, lights: true, clubId: nil)
        var reads = 0
        opener.readChats = { reads += 1; return [chat] }
        var waiting = Opener.Waiting()
        waiting.tapped(.chat("c1"))
        XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
        XCTAssertEqual(reads, 0)
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(ChatRoute.chat(chat)))
        XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty, "once")
        XCTAssertEqual(reads, 1)

        waiting.tapped(.chat("gone"))
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(ChatRoute.messages))
    }

    /// A Group's link waits for the app to be ready, then opens its page once.
    func testAGroupsLinkWaitsThenOpensOnce() async {
        let runners = TownGroup(id: "4c2d8e1f-6a3b-4f5c-9d7e-8b1a2c3d4e5f", name: "River Runners", photos: [])
        let (opener, _, _, _, _) = await made(groups: [runners])
        var waiting = Opener.Waiting()
        XCTAssertTrue(waiting.opened(GroupLink.link(for: runners.id)!, signedOut: false))
        XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(runners))
        XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty, "once")
    }

    /// Your own code opens your Profile alone on the stack, over anything pushed; with no signal nothing opens.
    func testYourOwnCodeOpensYouAndAnUnreadOneNothing() async {
        let (opener, _, _, _, box) = await made()
        opener.open(.event(card("e1")))
        opener.open(.code("me-1", addFriend: false))
        XCTAssertEqual(opener.path.count, 1)
        XCTAssertEqual(opener.last, .push(ProfileRoute()))
        XCTAssertEqual(box.selected, [])
        await opener.open(.code("nobody", addFriend: false))?.value
        XCTAssertEqual(opener.last, .nothing)
        XCTAssertEqual(opener.path.count, 1)
    }

    /// A Group's link opens the Group's page from a fresh read; one you can't see yet says so; no signal, nothing.
    func testAGroupsLink() async {
        let (opener, _, _, _, _) = await made(groups: [sewing])
        await opener.open(.groupLink("sewing"))?.value
        XCTAssertEqual(opener.last, .push(sewing))
        await opener.open(.groupLink("hidden"))?.value
        XCTAssertTrue(opener.groupNotReady)
        let (offline, _, _, _, _) = await made(groups: nil)
        await offline.open(.groupLink("sewing"))?.value
        XCTAssertEqual(offline.last, .nothing)
        XCTAssertFalse(offline.groupNotReady)
    }

    /// An Event's link (share-sheet 03) waits for the app to be ready, then opens its page once while the feed has it,
    /// else Town.
    func testAnEventsLinkWaitsThenOpensItsPageOrTown() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        var waiting = Opener.Waiting()
        XCTAssertFalse(waiting.opened(URL(string: "https://blockpartymn.com/e/e2")!, signedOut: false), "not an id: let go")
        let id = "8a1c2b3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"
        XCTAssertTrue(waiting.opened(EventLink.link(for: id.uppercased())!, signedOut: false))
        XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
        XCTAssertEqual(opener.path.count, 0)
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(box.selected, [.town], "the feed doesn't have it")
        XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty, "once")
        XCTAssertNil(opener.open(.eventLink("e2")), "the feed has it: no read")
        XCTAssertEqual(opener.last, .push(card("e2")))
        XCTAssertEqual(opener.path.count, 1)
        await opener.open(.eventLink(id))?.value
        XCTAssertEqual(opener.path.count, 0, "the Town feed, not the last Event page")
    }

    /// A post's link (backlog 80) waits for the app to be ready, then opens the post for whoever may see it, else Town.
    func testAPostsLinkWaitsThenOpensThePostOrTown() async {
        let (opener, _, _, _, _) = await made(tab: .search)
        let id = "5b2c3d4e-6f7a-4b8c-9d0e-1f2a3b4c5d6e"
        var post = TownPost(id: id, poster: .init(id: "sam-1", name: "Sam Rivera"), words: "Snow day", posted: now,
                            leavesAt: now.addingTimeInterval(86_400))
        let thread = CommentThread.of(post, api: CommunityAPI(Supabase(auth: FakeTokenProvider(), send: FakeServer().send)))
        post.comments = 3
        opener.readPost = { [post] in $0 == id ? post : nil }
        var waiting = Opener.Waiting()
        XCTAssertTrue(waiting.opened(PostLink.link(for: id.uppercased())!, signedOut: false))
        XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(PostRoute(post: post)))
        XCTAssertEqual(thread.count, 3, "its page's bubble says the read's count (BP app break-it 52)")
        await opener.open(.postLink("9f8e7d6c-5b4a-4c3d-8e2f-1a0b9c8d7e6f"))?.value
        XCTAssertEqual(opener.last, .tab(.town), "not shown to you: Town")
    }

    /// A News's link (share-sheet 04) opens the News as a tap on its card does while the feed has it, after one full read
    /// when it hadn't; one the feed no longer holds opens its page on the website.
    func testANewsLinkOpensTheNewsOrItsWebPage() async {
        let id = "bb42e212-0995-440c-93d7-67d933014232"
        let news = TownNews(id: id.uppercased(), place: "Bad Habit Brewing", words: "Seltzer.",
                            post: URL(string: "https://www.instagram.com/p/1/")!, leavesAt: .distantFuture)
        let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in })
        var entries: [TownFeedEntry] = []
        let feed = TownFeed(read: { entries }, actions: actions)
        await feed.refresh()
        let send = FakeServer().send
        let supabase = Supabase(auth: FakeTokenProvider(), send: send)
        let opener = Opener(search: SearchModel(supabase: supabase, defaults: UserDefaults(suiteName: "OpenerTests")!, actions: actions),
                            feed: feed, actions: actions, groups: GroupsModel(supabase: supabase),
                            friends: FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { _, _ in .stranger },
                                                 hasAccount: { true }))
        opener.hasWords = { _ in true }
        var pages: [URL] = []
        opener.openOurPage = { pages.append($0) }

        var waiting = Opener.Waiting()
        XCTAssertTrue(waiting.opened(NewsLink.link(for: id)!, signedOut: false))
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(pages, [NewsLink.inApp(for: id)!], "gone from the feed: its web page")
        XCTAssertEqual(opener.path.count, 0)

        entries = [TownFeedEntry(item: .news(news), leavesAt: .distantFuture)]
        await opener.open(.newsLink(id))?.value
        XCTAssertEqual(opener.last, .push(NewsRoute(news: news)))
        XCTAssertEqual(pages.count, 1)
    }

    /// At a cold start the list on screen is the one kept on the phone: a link to an Event it lacks reads the feed
    /// once more, and opens its page when that read has it.
    func testAnEventsLinkReadsTheFeedOnceMoreFirst() async {
        let (opener, _, _, _, box) = await made(tab: .search, later: ["e9"])
        await opener.open(.eventLink("e9"))?.value
        XCTAssertEqual(opener.last, .push(card("e9")))
        XCTAssertFalse(box.selected.contains(.town), "its page, not Town")
    }

    // MARK: A screenshot run's launch opens (codebase-health-4 07)

    /// Each launch open waits for the launch to be over, as a link does, then opens its page once.
    func testEachLaunchOpenWaitsThenOpensOnce() async throws {
        let team = try JSONDecoder().decode(Game.Team.self, from: Data(#"{"name":"","id":"u-x","local":true}"#.utf8))
        let page = "8a1c2b3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"
        let cases: [([String], Opener.Move)] = [
            (["-open-notifications"], .push(NotificationsRoute())),
            (["-open-team", "u-x"], .push(team)),
            (["-open-page", "town"], .push(TownPageKind.town)),
            (["-open-page", "city"], .push(TownPageKind.city)),
            (["-open-page", page], .push(TownPageKind.page(id: page, name: ""))),
            (["-group-admin", "admin"], .push(TownGroup.sample(admin: "admin"))),
            (["-open-event", "E2"], .push(card("e2"))),
            (["-open-map"], .townMap),
            (["-open-profile"], .push(ProfileRoute())),
            (["-open-tab", "you"], .push(ProfileRoute())),
        ]
        for (flags, move) in cases {
            let (opener, _, _, _, _) = await made()
            opener.launch(flags)
            var waiting = Opener.Waiting()
            XCTAssertTrue(opener.openWaiting(&waiting, ready: false).isEmpty)
            XCTAssertEqual(opener.last, .nothing, "\(flags): not while the launch plays")
            for read in opener.openWaiting(&waiting, ready: true) { await read.value }
            XCTAssertEqual(opener.last, move, "\(flags)")
            let pages = opener.path.count
            XCTAssertTrue(opener.openWaiting(&waiting, ready: true).isEmpty, "\(flags): once")
            XCTAssertEqual(opener.path.count, pages)
        }
    }

    /// An Event the Town feed lacks is read for once more, then opens Town, as its link does: no polling.
    func testALaunchEventTheFeedLacksOpensTown() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        opener.launch(["-open-event", "e9"])
        var waiting = Opener.Waiting()
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(box.selected, [.town])
        XCTAssertEqual(opener.path.count, 0)
    }

    /// Several flags open in turn, the map last so an Event's link leaves it up; a Group the Start a group sheet opens
    /// isn't opened again; no flag opens nothing.
    func testLaunchOpensTogether() async {
        let (opener, _, _, actions, _) = await made()
        opener.launch(["-open-map", "-open-event", "e2", "-open-notifications", "-group-admin", "member"])
        var waiting = Opener.Waiting()
        for read in opener.openWaiting(&waiting, ready: true) { await read.value }
        XCTAssertEqual(opener.path.count, 3, "the bell, the Group, the Event")
        XCTAssertTrue(opener.showMap)
        XCTAssertTrue(actions.member(groupID: "sample-group", inGroup: false).isMember, "read as get_groups has it")
        XCTAssertTrue(Opener.launchOpens(["-group-admin", "admin", "-start-group", "Sewing"]).isEmpty)
        XCTAssertTrue(Opener.launchOpens([]).isEmpty)
    }

    /// The tab a run starts on: Friends, then `-open-tab`'s; any other, Town. Your Profile is a page over it
    /// (you-tab 17), and `-profile-settings` has put it on the stack already.
    func testTheLaunchTab() {
        XCTAssertNil(Opener.launchTab([]))
        XCTAssertEqual(Opener.launchTab(["-open-tab", "search"]), .search)
        XCTAssertEqual(Opener.launchTab(["-open-tab", "insights"]), .insights)
        XCTAssertEqual(Opener.launchTab(["-open-profile", "-open-tab", "search"]), .search)
        XCTAssertNil(Opener.launchTab(["-open-tab", "you"]))
        XCTAssertEqual(Opener.launchTab(["-open-friends", "-open-profile"]), .friends)
        XCTAssertNil(Opener.launchTab(["-open-tab", "map"]))
        XCTAssertTrue(Opener.launchOpens(["-open-tab", "you", "-profile-settings"]).isEmpty)
    }

    // MARK: Back where you left off, and the Event page's open count

    /// The Event page put back after a restart is on the stack and isn't counted again; the next open from Town is,
    /// once; one from another tab isn't.
    func testTheReopenedPageIsntCountedAndATownOpenIsOnce() async {
        let (opener, feed, _, _, box) = await made(tab: .town)
        opener.reopen("e1")
        XCTAssertEqual(opener.path.count, 1)
        XCTAssertTrue(LeftOff.reopening("e1"))
        opener.eventPageAppeared("e1")
        XCTAssertEqual(feed.views.unsent.filter { $0.kind == .open }, [])
        opener.eventPageAppeared("e1")
        XCTAssertEqual(feed.views.unsent.filter { $0.kind == .open }, [FeedAction(itemID: "e1", kind: .open)])
        box.tab = .friends
        opener.eventPageAppeared("e2")
        XCTAssertEqual(feed.views.unsent.filter { $0.kind == .open }.count, 1)
    }

    /// An Event the feed no longer has isn't put back.
    func testAGoneEventIsntPutBack() async {
        let (opener, _, _, _, _) = await made()
        opener.reopen("gone")
        XCTAssertEqual(opener.path.count, 0)
        XCTAssertNil(opener.reopened)
    }

    // MARK: The zoom out of a Town card (card-opens-luma 03)

    /// The tapped card's key reaches its own Event's page only, only while fresh, and reading it leaves it there
    /// (a page built twice zooms twice); a newer tap takes over.
    func testATappedCardsZoomReachesOnlyItsOwnPageWhileFresh() async {
        let (opener, _, _, _, _) = await made()
        XCTAssertNil(opener.zoom(for: "e1"))
        let first = UUID(), second = UUID()
        opener.markZoom(first, for: "e1", at: now)
        XCTAssertEqual(opener.zoom(for: "e1", at: now.addingTimeInterval(0.3)), first)
        XCTAssertEqual(opener.zoom(for: "e1", at: now.addingTimeInterval(0.3)), first)
        XCTAssertNil(opener.zoom(for: "e2", at: now.addingTimeInterval(0.3)))
        XCTAssertNil(opener.zoom(for: "e1", at: now.addingTimeInterval(Opener.zoomFresh)))
        opener.markZoom(second, for: "e1", at: now.addingTimeInterval(2))
        XCTAssertEqual(opener.zoom(for: "e1", at: now.addingTimeInterval(2.1)), second)
    }
}
