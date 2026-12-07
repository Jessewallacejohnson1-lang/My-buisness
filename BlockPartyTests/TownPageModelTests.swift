//
//  TownPageModelTests.swift
//  BlockPartyTests — the Town's two pages (`TownPageModel`, BP app docs/plans/follows ticket 04),
//  driven as the page drives them against an in-memory server: the switch, the City's boards with
//  their next meeting, and Follow on a page and on a board.
//

import XCTest
@testable import BlockParty

@MainActor
final class TownPageModelTests: XCTestCase {

    /// Answers `town_page` from memory, counting each read, and records every follow written.
    @MainActor
    private final class Server {
        var reads: [TownPageKind] = []
        var follows: [String] = []
        var failing = false
        var pages: [TownPageKind: TownPageInfo] = [
            .town: TownPageInfo(id: "town-1", name: "Town", kind: "Town events", picture: nil, pictureKind: "town",
                                events: [.init(id: "e1", title: "Winterwalk", date: "2026-12-04", time: "17:00", location: nil)],
                                boards: []),
            .city: TownPageInfo(id: "city-1", name: "City", kind: "City government", picture: nil, pictureKind: nil,
                                events: [],
                                boards: [.init(id: "b1", name: "City Council", following: false,
                                               next: .init(date: "2026-10-27", time: "18:00")),
                                         .init(id: "b2", name: "Park Board", following: true, next: nil)]),
        ]

        func read(_ kind: TownPageKind) async throws -> TownPageInfo? {
            reads.append(kind)
            if failing { throw URLError(.notConnectedToInternet) }
            return pages[kind]
        }

        func follow(_ target: FollowTarget, _ on: Bool) async throws {
            follows.append("\(target.type.rawValue) \(target.id) \(on)")
        }
    }

    private func actions(_ server: Server) -> RealLifeActions {
        RealLifeActions(signedIn: true, needsAccount: true, hold: .milliseconds(50), flip: .milliseconds(20),
                        retry: .milliseconds(10), setGoing: { _, _ in }, setHeart: { _, _ in },
                        setFollow: server.follow)
    }

    /// The switch: each page is read when it's shown, and kept, so flipping back shows it at once.
    func testTheSwitchShowsEachPageAndKeepsTheOneLeft() async {
        let server = Server()
        let actions = actions(server)
        let model = TownPageModel(shown: .town, read: server.read)
        XCTAssertNil(model.page, "nothing before the read")

        await model.load(actions)
        XCTAssertEqual(model.page?.name, "Town")
        XCTAssertEqual(model.page?.events.map(\.title), ["Winterwalk"])

        model.shown = .city
        XCTAssertNil(model.page, "the City waits for its own read")
        await model.load(actions)
        XCTAssertEqual(model.page?.name, "City")

        model.shown = .town
        XCTAssertEqual(model.page?.name, "Town", "the Town's page is back at once")
        XCTAssertEqual(server.reads, [.town, .city])
    }

    /// A failed read with nothing kept says so; one with a page kept keeps showing it.
    func testAFailedReadKeepsWhatWasShown() async {
        let server = Server()
        let actions = actions(server)
        let model = TownPageModel(shown: .city, read: server.read)
        server.failing = true
        await model.load(actions)
        XCTAssertTrue(model.failed.contains(.city))

        server.failing = false
        await model.load(actions)
        XCTAssertFalse(model.failed.contains(.city))
        server.failing = true
        await model.load(actions)
        XCTAssertEqual(model.page?.name, "City", "a later failure keeps the page")
        XCTAssertFalse(model.failed.contains(.city))
    }

    /// The City lists its boards, each with its next meeting; the Town's own page has none.
    func testTheCityListsItsBoardsWithTheirNextMeeting() async {
        let server = Server()
        let actions = actions(server)
        let model = TownPageModel(shown: .city, read: server.read)
        await model.load(actions)
        XCTAssertEqual(model.boards.map(\.name), ["City Council", "Park Board"])
        XCTAssertEqual(model.boards.map { TownPageModel.nextMeeting($0.next) }, ["Next meeting Tue, Oct 27 · 6 PM", nil])

        model.shown = .town
        await model.load(actions)
        XCTAssertEqual(model.boards, [])
    }

    /// Follow on a page writes the page; a board's row reads as the page says, and its Follow
    /// writes that board alone.
    func testFollowOnAPageAndOnABoard() async throws {
        let server = Server()
        let actions = actions(server)
        let model = TownPageModel(shown: .city, read: server.read)
        await model.load(actions)
        let page = try XCTUnwrap(model.page)
        let council = model.boards[0].target, parks = model.boards[1].target
        XCTAssertFalse(actions.follow(council).isFollowing)
        XCTAssertTrue(actions.follow(parks).isFollowing, "the page's own word, before any tap")

        actions.toggleFollow(page.target)
        XCTAssertTrue(actions.follow(page.target).isFollowing, "Following at once")
        actions.toggleFollow(council)
        actions.toggleFollow(parks)
        XCTAssertTrue(actions.follow(council).isFollowing)
        XCTAssertFalse(actions.follow(parks).isFollowing, "one tap undoes it")
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(Set(server.follows), ["page city-1 true", "board b1 true", "board b2 false"])
    }

    /// A campus calendar's page (follows 08) opens by its id from its host or Following row and reads
    /// like any other; the Town's own two still open by name, behind their switch.
    func testAHostRowOpensItsPage() async {
        let row = { (name: String) in
            FollowRow(targetType: .page, targetId: "id-\(name)", name: name, kind: nil, picture: nil, pictureKind: nil)
        }
        XCTAssertEqual(TownPageKind.of(row(Town.cityPage)), .city)
        XCTAssertEqual(TownPageKind.of(row(Town.townPage)), .town)
        let libraries = TownPageKind.of(row("CSB SJU Libraries"))
        XCTAssertEqual(libraries, .page(id: "id-CSB SJU Libraries", name: "CSB SJU Libraries"))
        XCTAssertEqual(libraries.name, "CSB SJU Libraries", "its name before the read")
        XCTAssertNil(libraries.photo, "its photo comes with its read")
        XCTAssertFalse(TownPageKind.switchable.contains(libraries), "no switch on it")
        XCTAssertEqual(TownPageKind(slug: "city"), .city)
        XCTAssertNil(TownPageKind(slug: "csbsju-libraries"))

        let server = Server()
        server.pages[libraries] = TownPageInfo(id: "id-CSB SJU Libraries", name: "CSB SJU Libraries", kind: "College",
                                               picture: "https://x.co/photo.webp", pictureKind: "photo",
                                               pictureCredit: "csbsju.edu", events: [], boards: [])
        let model = TownPageModel(shown: libraries, read: server.read)
        await model.load(actions(server))
        XCTAssertEqual(model.page?.pictureCredit, "csbsju.edu")
        XCTAssertEqual(server.reads, [libraries])
    }

    /// `town_page`'s row as PostgREST sends it, its photo's credit included; a read from before the
    /// credit still decodes.
    func testAPageReadsItsPhotosCredit() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let json = #"{"id":"p1","name":"CSB SJU Libraries","kind":"College","picture":"https://x/p.webp","#
            + #""picture_kind":"photo","picture_credit":"csbsju.edu","events":[],"boards":[]}"#
        XCTAssertEqual(try decoder.decode(TownPageInfo.self, from: Data(json.utf8)).pictureCredit, "csbsju.edu")
        let before = json.replacingOccurrences(of: #""picture_credit":"csbsju.edu","#, with: "")
        XCTAssertNil(try decoder.decode(TownPageInfo.self, from: Data(before.utf8)).pictureCredit)
    }

    /// An Organizer's page brings its logo, About, links and Claim (business-accounts 08); a read from before them,
    /// and a logo with no hue, still decode.
    func testAnOrganizersPageReadsItsProfile() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let json = #"{"id":"p","name":"Trivia Mafia","kind":"Trivia nights","picture":null,"picture_kind":null,"events":[],"boards":[],"about":"Pub trivia.","links":[{"kind":"website","url":"https://triviamafia.com/"},{"kind":"facebook","url":"https://www.facebook.com/triviamafia"}],"logo":{"url":"https://x/logo.webp","hue":null},"claimable":true,"email_domain":"triviamafia.com"}"#
        let page = try decoder.decode(TownPageInfo.self, from: Data(json.utf8))
        XCTAssertEqual(page.about, "Pub trivia.")
        XCTAssertEqual(BusinessPage.rows(page.links ?? []).map(\.text), ["triviamafia.com", "Facebook"])
        XCTAssertEqual(page.logo?.url, "https://x/logo.webp")
        XCTAssertNil(page.logo?.hue)
        XCTAssertEqual(page.claimable, true)
        XCTAssertEqual(page.emailDomain, "triviamafia.com")
        let before = #"{"id":"p","name":"Joetown","kind":"Town events","picture":null,"picture_kind":"town","events":[],"boards":[]}"#
        let old = try decoder.decode(TownPageInfo.self, from: Data(before.utf8))
        XCTAssertNil(old.logo)
        XCTAssertNil(old.claimable)
    }

    /// A Town page's and a board's Event rows say how each repeats, for the Event page they open when the Town
    /// feed hasn't their card (BP app inside-cards 23); a one-off, and a read from before it, say none.
    func testAPagesEventRowsSayHowTheyRepeat() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let json = #"[{"id":"e1","title":"Planning Commission","date":"2026-11-09","time":"6 PM","location":null,"#
            + #""recurrence":"Every 2nd Monday"},{"id":"e2","title":"Park Board","date":"2026-11-10","time":null,"#
            + #""location":null,"recurrence":null},{"id":"e3","title":"Tree sale","date":"2026-11-11","time":null,"location":null}]"#
        let rows = try decoder.decode([TownPageInfo.Event].self, from: Data(json.utf8))
        XCTAssertEqual(rows.map(\.recurrence), ["Every 2nd Monday", nil, nil])
    }

    /// A Town page's and a board's Event rows bring their Event card (BP app inside-cards 27): your heart and its
    /// count. A read from before it, and a card that doesn't decode, leave the row its own few facts.
    func testAPagesEventRowsBringTheirCard() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let card = #"{"id":"e1","title":"Winterwalk","event_date":"2026-12-04","start_time":"17:00","location":null,"#
            + #""going_count":3,"going":false,"heart_count":12,"hearted":true,"created_at":"2026-11-01T00:00:00Z"}"#
        let json = #"[{"id":"e1","title":"Winterwalk","date":"2026-12-04","time":"17:00","location":null,"card":"#
            + card + "},"
            + #"{"id":"e2","title":"Park Board","date":"2026-12-05","time":null,"location":null,"card":{"id":"e2"}},"#
            + #"{"id":"e3","title":"Tree sale","date":"2026-12-06","time":null,"location":null}]"#
        let rows = try decoder.decode([TownPageInfo.Event].self, from: Data(json.utf8))
        XCTAssertEqual(rows.map(\.title), ["Winterwalk", "Park Board", "Tree sale"], "a bad card never costs its row")
        XCTAssertEqual(rows.map { $0.card?.hearted }, [true, nil, nil])
        XCTAssertEqual(rows[0].card?.heartCount, 12)
    }

    /// A row opens the Town feed's card when the feed has it, else the row's own card, so the Event page shows your
    /// heart and its count on the first frame; with neither, the row's few facts, not hearted.
    func testARowOpensTheFeedsCardElseItsOwn() {
        let actions = actions(Server())
        let mine = UpcomingEvent(id: "e1", title: "Winterwalk", eventDate: "2026-12-04", startTime: "17:00",
                                 location: nil, goingCount: 0, createdAt: "", heartCount: 12, hearted: true)
        let row = TownPageInfo.Event(id: "e1", title: "Winterwalk", date: "2026-12-04", time: "17:00", location: nil,
                                     recurrence: "Every Friday", card: mine)
        XCTAssertEqual(actions.heart(TownEventRow.item(row, feed: [])), .init(isHearted: true, count: 12))

        var feeds = mine
        feeds.heartCount = 40
        feeds.hearted = false
        XCTAssertEqual(actions.heart(TownEventRow.item(row, feed: [FeedCardItem(feeds)])),
                       .init(isHearted: false, count: 40), "the Town feed's card first")

        var light = row
        light.card = nil
        let item = TownEventRow.item(light, feed: [])
        XCTAssertEqual(actions.heart(item), .init(isHearted: false, count: 0))
        XCTAssertEqual(item.recurrence, "Every Friday", "the row's own facts")
    }

    func testBoardInitials() {
        XCTAssertEqual(TownPageModel.initials("City Council"), "CC")
        XCTAssertEqual(TownPageModel.initials("Economic Development Authority"), "EDA")
        XCTAssertEqual(TownPageModel.initials("Board of Appeal and Equalization"), "BAE")
    }
}
