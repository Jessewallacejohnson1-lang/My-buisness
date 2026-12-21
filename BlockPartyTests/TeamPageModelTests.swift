//
//  TeamPageModelTests.swift
//  BlockPartyTests — a school's page (`TeamPageModel`, BP app school-search 05 and 06), driven as the page drives it
//  against an in-memory server: one message when the page can't be read, its feed read beside it (BP app school-feed
//  02), and a failed refresh keeping what was shown.
//

import XCTest
@testable import BlockParty

@MainActor
final class TeamPageModelTests: XCTestCase {

    /// Answers `team_page` and `school_feed` from memory and keeps the functions asked.
    @MainActor
    private final class Server {
        var page: String? = TeamPageModelTests.kennedy
        var feed: String? = TeamPageModelTests.feed
        var asked: [String] = []

        var send: Supabase.Send {
            Supabase.Send { @MainActor [self] request in
                let function = request.url!.lastPathComponent
                asked.append(function)
                let body = function == "team_page" ? page : function == "school_feed" ? feed : nil
                let response = HTTPURLResponse(url: request.url!, statusCode: body == nil ? 500 : 200, httpVersion: nil,
                                               headerFields: nil)!
                return (Data((body ?? "{}").utf8), response)
            }
        }
    }

    /// Kennedy with two activities that have events, and one that has none.
    nonisolated static let kennedy = """
    {"id": "u-kennedy", "name": "Kennedy Community School", "short": "Kennedy", "logo": null, "colors": ["#1B2859"],
     "games": [],
     "activities": [
       {"id": "bball", "name": "Girls Basketball 6-8", "note": null, "kind": "sport", "following": false,
        "next": {"title": "Girls Basketball vs Stride Academy · MS", "date": "2026-11-12", "time": "4 PM"}},
       {"id": "kbowl", "name": "Knowledge Bowl 6-8", "note": null, "kind": "club", "following": false,
        "next": {"title": "Banquet", "date": "2026-11-16", "time": "4:15 PM"}},
       {"id": "chess", "name": "Chess Club", "note": null, "kind": "club", "following": false, "next": null}],
     "events": [
       {"id": "g1", "title": "Girls Basketball vs Stride Academy · MS", "date": "2026-11-12", "time": "4 PM",
        "location": "Stride Academy", "activity": "bball"},
       {"id": "m1", "title": "Eden Valley Knowledge Bowl Meet", "date": "2026-11-16", "time": "4 PM", "location": null,
        "activity": "kbowl"},
       {"id": "n1", "title": "Activities Night", "date": "2026-11-17", "time": "6 PM", "location": null,
        "activity": "gone"}]}
    """

    /// Two coming cards and one past, each with its activity; one card that isn't an Event is left out.
    nonisolated static let feed = """
    {"coming": [
       {"id": "g1", "title": "Girls Basketball vs Stride Academy · MS", "event_date": "2026-11-12", "start_time": "4 PM",
        "going_count": 0, "created_at": "2026-11-01T00:00:00Z", "activity": "bball"},
       {"id": "m1", "title": "Eden Valley Knowledge Bowl Meet", "event_date": "2026-11-16", "start_time": "4 PM",
        "going_count": 0, "created_at": "2026-11-01T00:00:00Z", "activity": "kbowl"},
       {"broken": true}],
     "past": [
       {"id": "p1", "title": "Activities Night", "event_date": "2026-11-01", "start_time": "6 PM",
        "going_count": 0, "created_at": "2026-10-01T00:00:00Z", "activity": null}]}
    """

    private func model(_ server: Server) -> TeamPageModel {
        TeamPageModel(team: Game.Team(school: LocalSchool(id: "kennedy", uuid: "u-kennedy", name: "Kennedy",
                                                         schoolName: "Kennedy Community School", logoUrl: nil)),
                      supabase: Supabase(auth: FakeTokenProvider(), send: server.send))
    }

    private let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                          setGoing: { _, _ in }, setHeart: { _, _ in })

    /// The page's read failing says so once.
    func testAFailedPageSaysSoOnce() async {
        let server = Server()
        server.page = nil
        let model = model(server)
        await model.load(actions)
        XCTAssertTrue(model.failed)
        XCTAssertEqual(Set(server.asked), ["team_page", "school_feed"])
    }

    /// A feed that can't be read says so too: the page has nothing to show under its chips.
    func testAFailedFeedSaysSo() async {
        let server = Server()
        server.feed = nil
        let model = model(server)
        await model.load(actions)
        XCTAssertNotNil(model.profile)
        XCTAssertNil(model.feed)
        XCTAssertTrue(model.failed)
    }

    /// The page reads its feed beside it: coming and past cards in the server's order, each with its activity, a card
    /// that doesn't read left out.
    func testThePageBringsItsFeed() async throws {
        let model = model(Server())
        await model.load(actions)
        XCTAssertFalse(model.failed)
        XCTAssertEqual(model.profile?.activities.count, 3)
        let feed = try XCTUnwrap(model.feed)
        XCTAssertEqual(feed.coming.map(\.id), ["g1", "m1"])
        XCTAssertEqual(feed.coming.map(\.activity), ["bball", "kbowl"])
        XCTAssertEqual(feed.past.map(\.id), ["p1"])
        XCTAssertNil(feed.past[0].activity)
    }

    /// A school followed where this page never saw it (before sign-in, another phone) reads as Following once the page
    /// loads (BP app added-pill 08). The follow read answers after `team_page`, so a read the load doesn't wait for is
    /// cancelled and fails this.
    func testTheSchoolsFollowIsReadOnLoad() async {
        let school = FollowTarget(type: .team, id: "u-kennedy")
        let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in },
                                      readFollow: { _ in
                                          try await Task.sleep(for: .milliseconds(50))
                                          return FollowCard(following: true, followers: 40, friends: [], friendsCount: 0)
                                      })
        XCTAssertFalse(actions.follow(school).isFollowing, "nothing known before the page")
        await model(Server()).load(actions)
        XCTAssertTrue(actions.follow(school).isFollowing)
    }

    /// A refresh that fails keeps the page and its feed on screen.
    func testAFailedRefreshKeepsThePage() async throws {
        let server = Server()
        let model = model(server)
        await model.load(actions)
        server.page = nil
        server.feed = nil
        await model.load(actions)
        XCTAssertNotNil(model.profile)
        XCTAssertEqual(model.feed?.coming.count, 2)
        XCTAssertFalse(model.failed)
        XCTAssertEqual(server.asked.sorted(), ["school_feed", "school_feed", "team_page", "team_page"], "one of each a load")
    }
    // MARK: - Pages (school-feed 06)

    /// A school with `count` Events, 2 a day from today, answering `school_feed` as the server does: with `p_cards`,
    /// every row and the first ones as cards; with `p_ids`, those cards. Keeps each read's arguments.
    @MainActor
    private final class Pages {
        let cards: [[String: Any]]
        var fails = false
        /// Cards taken out since the first read: asked for by id, they don't come.
        var missing: Set<String> = []
        var reads: [[String: Any]] = []

        init(count: Int) {
            cards = (0..<count).map { i in
                ["id": "e\(i)", "title": "Event \(i)", "event_date": "2026-12-\(10 + i / 2)", "start_time": "4 PM",
                 "going_count": i, "created_at": "2026-11-01T00:00:00Z", "activity": i % 3 == 0 ? "bball" : "kbowl"]
            }
        }

        var send: Supabase.Send {
            Supabase.Send { @MainActor [self] request in
                let function = request.url!.lastPathComponent
                let args = (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
                var body: Any = [:]
                if function == "team_page" {
                    body = try JSONSerialization.jsonObject(with: Data(TeamPageModelTests.kennedy.utf8))
                } else if function == "school_feed" {
                    reads.append(args)
                    if let ids = args["p_ids"] as? [String] {
                        body = ["cards": cards.filter { ids.contains($0["id"] as! String) && !missing.contains($0["id"] as! String) }.map { $0.filter { $0.key != "activity" } }]
                    } else {
                        let first = args["p_cards"] as? Int ?? .max
                        body = ["coming": cards.enumerated().map { i, card in
                            i < first ? card : card.filter { ["id", "activity", "event_date"].contains($0.key) }
                        }, "past": []]
                    }
                }
                let failed = fails && args["p_ids"] != nil
                let response = HTTPURLResponse(url: request.url!, statusCode: failed ? 500 : 200, httpVersion: nil,
                                               headerFields: nil)!
                return (try JSONSerialization.data(withJSONObject: body), response)
            }
        }
    }

    private func model(_ pages: Pages) -> TeamPageModel {
        TeamPageModel(team: Game.Team(school: LocalSchool(id: "kennedy", uuid: "u-kennedy", name: "Kennedy",
                                                         schoolName: "Kennedy Community School", logoUrl: nil)),
                      supabase: Supabase(auth: FakeTokenProvider(), send: pages.send))
    }

    /// Scrolls the page to its end as a neighbour does: each row without its card that comes on screen asks.
    private func scrollToEnd(_ model: TeamPageModel, only activity: String? = nil) async {
        for _ in 0..<20 {
            let rows = (model.feed?.coming ?? []).filter { activity == nil || $0.activity == activity }
            guard let missing = rows.first(where: { $0.event == nil }) else { return }
            await model.fill(from: missing.id, order: rows.map(\.id))
        }
    }

    /// The first read brings 20 cards and every row; scrolled to the end, the page holds the same cards in the same
    /// order as one read of them all, read 30 at a time.
    func testScrollingToTheEndShowsTheSameCardsInTheSameOrder() async throws {
        let pages = Pages(count: 75)
        let model = model(pages)
        await model.load(actions)
        let first = try XCTUnwrap(model.feed)
        XCTAssertEqual(first.coming.count, 75, "every row at once")
        XCTAssertEqual(first.events.count, 20)
        XCTAssertEqual(pages.reads.first?["p_cards"] as? Int, 20)

        await scrollToEnd(model)
        let feed = try XCTUnwrap(model.feed)
        XCTAssertEqual(feed.coming.map(\.id), pages.cards.map { $0["id"] as! String })
        XCTAssertEqual(feed.coming.compactMap(\.event).map(\.title), pages.cards.map { $0["title"] as! String })
        XCTAssertEqual(feed.coming.map(\.activity), pages.cards.map { $0["activity"] as? String }, "each keeps its activity")
        XCTAssertEqual(pages.reads.compactMap { ($0["p_ids"] as? [String])?.count }, [30, 25])
    }

    /// With a chip picked, a row asks for the next rows of its activity, not the ones the page doesn't show.
    func testAPickedChipReadsItsOwnRows() async throws {
        let pages = Pages(count: 75)
        let model = model(pages)
        await model.load(actions)
        await scrollToEnd(model, only: "bball")
        let read = try XCTUnwrap(pages.reads.last?["p_ids"] as? [String])
        XCTAssertTrue(read.allSatisfy { id in pages.cards.contains { $0["id"] as? String == id && $0["activity"] as? String == "bball" } })
        XCTAssertTrue(model.feed!.coming.filter { $0.activity == "bball" }.allSatisfy { $0.event != nil })
        XCTAssertTrue(model.feed!.coming.contains { $0.activity == "kbowl" && $0.event == nil }, "the others wait")
    }

    /// A failed read leaves its rows waiting, and their next coming on screen reads them; a refresh keeps the cards
    /// already read.
    func testAFailedReadTriesAgainAndARefreshKeepsTheCards() async throws {
        let pages = Pages(count: 50)
        let model = model(pages)
        await model.load(actions)
        pages.fails = true
        await model.fill(from: "e20", order: model.feed!.coming.map(\.id))
        XCTAssertEqual(model.feed?.events.count, 20)
        XCTAssertEqual(model.feed?.coming.count, 50, "no row lost")
        pages.fails = false
        await model.fill(from: "e20", order: model.feed!.coming.map(\.id))
        XCTAssertEqual(model.feed?.events.count, 50)

        await model.load(actions)
        XCTAssertEqual(model.feed?.events.count, 50, "kept through a refresh")
    }

    /// Rows still loading after a failed read (a fast fling asks twice: row 20, then row 70) are read on a refresh,
    /// each of them and not only the last that asked; rows between that never asked wait for their turn on screen.
    func testEveryWaitingRowIsReadNotOnlyTheLast() async throws {
        let pages = Pages(count: 75)
        let model = model(pages)
        await model.load(actions)
        let order = model.feed!.coming.map(\.id)
        pages.fails = true
        await model.fill(from: "e20", order: order)
        await model.fill(from: "e70", order: order)
        pages.fails = false
        await model.load(actions)
        let held = Set(model.feed!.events.map(\.id))
        XCTAssertTrue(held.isSuperset(of: ["e20", "e49", "e70", "e74"]))
        XCTAssertFalse(held.contains("e60"))
    }

    /// A row whose card doesn't come back (taken out since the first read) leaves the page, as a card that doesn't
    /// read always did.
    func testARowWhoseCardDidNotComeLeaves() async throws {
        let pages = Pages(count: 25)
        let model = model(pages)
        await model.load(actions)
        pages.missing = ["e22"]
        await model.fill(from: "e20", order: model.feed!.coming.map(\.id))
        XCTAssertEqual(model.feed?.coming.count, 24)
        XCTAssertFalse(model.feed!.coming.contains { $0.id == "e22" })
        XCTAssertTrue(model.feed!.coming.allSatisfy { $0.event != nil })
    }
}
