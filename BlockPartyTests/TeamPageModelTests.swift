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
}
