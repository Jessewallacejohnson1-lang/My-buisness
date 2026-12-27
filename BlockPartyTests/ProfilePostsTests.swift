//
//  ProfilePostsTests.swift
//  BlockPartyTests — a person's posts on their Profile (BP app backlog 71): the read asks for that person (you, when
//  none is named) and keeps the Town feed's posts; a failed read keeps what it had; Posts is the second tab.
//

import XCTest
@testable import BlockParty

@MainActor
final class ProfilePostsTests: XCTestCase {
    private let server = FakeServer()
    private static let me = "3F2504E0-4F89-11D3-9A0C-0305E82C3301"
    private lazy var api = CommunityAPI(Supabase(auth: FakeTokenProvider(userId: Self.me), send: server.send))

    private static let rows = """
    [{"id":"p1","title":"Downtown was packed tonight","created_at":"2026-12-20T15:00:00+00:00",
      "leaves_at":"2026-12-27T15:00:00+00:00","kind":"post","poster":{"id":"me","name":"Jesse"}},
     {"id":"p2","title":"Just friends","created_at":"2026-12-19T15:00:00+00:00",
      "leaves_at":"2026-12-26T15:00:00+00:00","kind":"post","poster":{"id":"me","name":"Jesse","friends_only":true}}]
    """

    private func asked() throws -> String? {
        let request = try XCTUnwrap(server.requests.last)
        XCTAssertEqual(request.url?.lastPathComponent, "get_person_posts")
        return (try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])?["p_user"] as? String
    }

    func testYourPostsAskForYouAndKeepTheFeedsPosts() async throws {
        server.answers["rpc/get_person_posts"] = .init(body: Self.rows)
        let posts = try await api.personPosts()
        XCTAssertEqual(try asked(), Self.me)
        XCTAssertEqual(posts.map(\.id), ["p1", "p2"], "newest first, as the server sends them")
        XCTAssertEqual(posts.map(\.friendsOnly), [false, true])
    }

    func testANeighboursPostsAskForThem() async throws {
        let sam = "3F2504E0-4F89-11D3-9A0C-0305E82C3302"
        _ = try await api.personPosts(sam)
        XCTAssertEqual(try asked(), sam)
    }

    func testAFailedReadKeepsWhatItHadAndSaysSo() async {
        server.answers["rpc/get_person_posts"] = .init(body: Self.rows)
        let read = PostsRead(of: "me") { [api] in try await api.personPosts() }
        XCTAssertNil(read.posts, "nothing while it first reads")
        await read.load()
        XCTAssertEqual(read.shown(nil).map(\.id), ["p1", "p2"])
        XCTAssertFalse(read.failed)

        server.failure = URLError(.notConnectedToInternet)
        await read.load()
        XCTAssertTrue(read.failed)
        XCTAssertEqual(read.posts?.map(\.id), ["p1", "p2"], "a failed read keeps the posts")

        server.failure = nil
        server.answers["rpc/get_person_posts"] = .init(body: "[]")
        await read.load()
        XCTAssertEqual(read.posts?.count, 0, "an empty answer: No posts yet")
        XCTAssertFalse(read.failed)
    }

    func testPostsIsTheSecondTab() {
        XCTAssertEqual(ProfileTab.allCases, [.going, .posts, .groups, .liked])
        XCTAssertEqual(ProfileTab.posts.label, "Posts")
    }
}
