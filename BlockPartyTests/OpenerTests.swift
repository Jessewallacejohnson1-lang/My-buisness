//
//  OpenerTests.swift
//  BlockPartyTests — where a tap goes (`Opener`, BP app codebase-health-3 06), without a view: each target from each
//  door puts its page on the shell's stack, raises the business page or the map, hands a link out or picks a tab; a
//  target that can't open says so; a code or a Group's link waits for the app, then opens once; the Event page put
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
            entryId: nil)
    }

    /// An opener over the session's models, the Town feed holding e1 and e2, Search a Place with a logo, one with none
    /// and Cathedral's school, and `groups` what a Groups read answers (nil: no signal).
    /// `later`: Events the feed's reads after the first add.
    private func made(groups: [TownGroup]? = [], tab: Tab = .town,
                      later: [String] = []) async -> (Opener, TownFeed, SearchModel, RealLifeActions, Box) {
        let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in })
        let entry = { [self] (id: String) in TownFeedEntry(card: card(id), leavesAt: now.addingTimeInterval(86_400)) }
        var entries = ["e1", "e2"].map(entry)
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
        let you = YouModel(read: { _, _ in [] }, groups: {
            guard let groups else { throw URLError(.notConnectedToInternet) }
            return groups
        })
        let friends = FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { _, _ in .stranger },
                                  hasAccount: { true })
        let opener = Opener(search: search, feed: feed, actions: actions, you: you, friends: friends)
        let box = Box(tab: tab)
        opener.tab = { box.tab }
        opener.select = { box.selected.append($0); box.tab = $0 }
        opener.openLink = { box.links.append($0) }
        opener.openOutside = { box.links.append($0) }
        opener.readNeighbor = { [sam] id in id == sam.userId ? sam : nil }
        opener.userId = { "me-1" }
        opener.hasAccount = { true }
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

    // MARK: A host or a followed row (follows 08, deep-modules 10)

    /// A person, a page and a board open their pages; a board says whether you really follow it, and its City.
    func testAHostRowOpensItsPage() async {
        let (opener, _, _, actions, _) = await made()
        let person = row(.profile, sam.userId, "Sam")
        opener.open(.host(person, picture: .zero))
        XCTAssertEqual(opener.last, .push(FollowedPersonRoute(row: person)))
        opener.open(.host(row(.page, "p-city", Town.cityPage), picture: .zero))
        XCTAssertEqual(opener.last, .push(TownPageKind.city))
        let council = row(.board, "b1", "City Council", kind: "City of Sartell")
        actions.read(following: [council.target])
        opener.open(.host(council, picture: .zero))
        XCTAssertEqual(opener.last, .push(TownBoardRoute(board: .init(id: "b1", name: "City Council", following: true, next: nil),
                                                         city: "City of Sartell")))
    }

    /// A school opens as Search has it, its logo and colours from the first frame (inside-cards 33); one Search hasn't
    /// read opens from the row alone.
    func testASchoolOpensAsSearchHasIt() async throws {
        let (opener, _, search, _, _) = await made()
        let school = try XCTUnwrap(search.schools.compactMap(\.team).first)
        opener.open(.host(row(.team, try XCTUnwrap(school.id), "Cathedral", picture: "https://x/c.png", pictureKind: "logo"), picture: .zero))
        XCTAssertEqual(opener.last, .push(school))
        let other = row(.team, "u-other", "Other")
        opener.open(.host(other, picture: .zero))
        XCTAssertEqual(opener.last, .push(Game.Team(followed: other)))
    }

    /// A Place Search can open flies its business page out of the row's picture, with a logo or without one (its
    /// letter disc); one Search can't open, or an activity, doesn't open, and says so first.
    func testAPlaceOpensItsBusinessPageWithOrWithoutALogo() async throws {
        let (opener, _, search, _, _) = await made()
        for id in ["place-logo", "place-plain"] {
            let place = row(.place, id, id)
            XCTAssertTrue(opener.opens(.host(place, picture: .zero)), id)
            opener.open(.host(place, picture: CGRect(x: 10, y: 10, width: 60, height: 60)))
            let item = try XCTUnwrap(search.items.first { $0.placeID == id })
            XCTAssertEqual(opener.last, .place(item.id), id)
            XCTAssertTrue(opener.business.isOpen, id)
            opener.business.close()
        }
        for dead in [row(.place, "place-unknown", "Gone"), row(.activity, "a1", "Volleyball")] {
            XCTAssertFalse(opener.opens(.host(dead, picture: .zero)), dead.name)
            opener.open(.host(dead, picture: .zero))
            XCTAssertEqual(opener.last, .nothing, dead.name)
        }
        XCTAssertEqual(opener.path.count, 0)
    }

    /// The shell's host door is the opener's, so a card, an Event page and Following all ask the same rule.
    func testTheHostDoorIsTheOpeners() async {
        let (opener, _, _, _, _) = await made()
        let place = row(.place, "place-plain", "Plain Shop")
        XCTAssertTrue(opener.hostDoor.opens(place))
        opener.hostDoor.open(place, .zero)
        XCTAssertTrue(opener.business.isOpen)
        opener.hostDoor.push(sewing)
        XCTAssertEqual(opener.last, .push(sewing))
    }

    /// A business page's Event closes the page and opens the Event on the shell (place-pages 05).
    func testABusinessPagesEventClosesItFirst() async throws {
        let (opener, _, search, _, _) = await made()
        let item = try XCTUnwrap(search.items.first { $0.placeID == "place-logo" })
        opener.open(.place(item, from: .tile(item, box: .zero, radius: 0)))
        opener.eventDoor.open(card("e1"))
        XCTAssertFalse(opener.business.isOpen)
        XCTAssertEqual(opener.last, .push(card("e1")))
    }

    // MARK: Tabs, the map, News and links

    /// A tab target switches only when another tab is up.
    func testATabSwitchesOnlyWhenAnotherIsUp() async {
        let (opener, _, _, _, box) = await made(tab: .town)
        opener.open(.tab(.town))
        XCTAssertEqual(box.selected, [])
        opener.open(.tab(.you))
        XCTAssertEqual(box.selected, [.you])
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

    /// The hello pill: an Event while the feed has it, else Town.
    func testTheHelloPillOpensWhatItNames() async {
        let (opener, _, _, _, box) = await made(tab: .search)
        opener.open(hello: .eventID("e2"))
        XCTAssertEqual(opener.last, .push(card("e2")))
        opener.open(hello: .eventID("gone"))
        XCTAssertEqual(box.selected, [.town])
    }

    // MARK: A code or a Group's link from the camera

    /// A neighbour's code waits for the app to be ready, then opens their page once, over the map.
    func testACodeWaitsThenOpensOnce() async {
        let (opener, _, _, _, _) = await made()
        var code = WaitingCode()
        code.opened(YourCode.link(for: sam.userId), signedOut: false)
        XCTAssertTrue(opener.openWaiting(&code, ready: false).isEmpty)
        XCTAssertEqual(opener.path.count, 0)
        opener.showMap = true
        for read in opener.openWaiting(&code, ready: true) { await read.value }
        XCTAssertEqual(opener.last, .push(sam))
        XCTAssertFalse(opener.showMap)
        XCTAssertTrue(opener.openWaiting(&code, ready: true).isEmpty)
        XCTAssertEqual(opener.path.count, 1)
    }

    /// Your own code opens your Profile, the You tab, over anything pushed; with no signal nothing opens.
    func testYourOwnCodeOpensYouAndAnUnreadOneNothing() async {
        let (opener, _, _, _, box) = await made()
        opener.open(.event(card("e1")))
        opener.open(.code("me-1", addFriend: false))
        XCTAssertEqual(opener.path.count, 0)
        XCTAssertEqual(box.selected, [.you])
        await opener.open(.code("nobody", addFriend: false))?.value
        XCTAssertEqual(opener.last, .nothing)
        XCTAssertEqual(opener.path.count, 0)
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
        var code = WaitingCode()
        XCTAssertFalse(code.opened(URL(string: "https://blockpartymn.com/e/e2")!, signedOut: false), "not an id: let go")
        let id = "8a1c2b3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d"
        XCTAssertTrue(code.opened(EventLink.link(for: id.uppercased())!, signedOut: false))
        _ = opener.openWaiting(&code, ready: false)
        XCTAssertEqual(opener.path.count, 0)
        for read in opener.openWaiting(&code, ready: true) { await read.value }
        XCTAssertEqual(box.selected, [.town], "the feed doesn't have it")
        XCTAssertTrue(opener.openWaiting(&code, ready: true).isEmpty, "once")
        XCTAssertNil(opener.open(.eventLink("e2")), "the feed has it: no read")
        XCTAssertEqual(opener.last, .push(card("e2")))
        XCTAssertEqual(opener.path.count, 1)
        await opener.open(.eventLink(id))?.value
        XCTAssertEqual(opener.path.count, 0, "the Town feed, not the last Event page")
    }

    /// At a cold start the list on screen is the one kept on the phone: a link to an Event it lacks reads the feed
    /// once more, and opens its page when that read has it.
    func testAnEventsLinkReadsTheFeedOnceMoreFirst() async {
        let (opener, _, _, _, box) = await made(tab: .search, later: ["e9"])
        await opener.open(.eventLink("e9"))?.value
        XCTAssertEqual(opener.last, .push(card("e9")))
        XCTAssertFalse(box.selected.contains(.town), "its page, not Town")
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
        box.tab = .blockParty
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
}
