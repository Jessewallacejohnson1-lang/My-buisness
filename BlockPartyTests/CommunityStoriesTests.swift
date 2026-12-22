//
//  CommunityStoriesTests.swift
//  Block Party — the Community tab's read (BP app friends 23).
//

import XCTest
@testable import BlockParty

final class CommunityStoriesTests: XCTestCase {
    /// `get_community_stories` sends each story as Liked's News row, alone: it reads in the server's order, a story
    /// with its post's photo draws as a post (the mock's look), and its comments count rides on its poster.
    func testStoriesReadInOrderAndAPhotoStoryDrawsAsAPost() throws {
        let row = { (id: String, photo: String) in """
        {"news":{"id":"\(id)","title":"Prep cocoa sales raise $450","image_url":\(photo),"source_name":"St. John's Prep",
         "created_at":"2026-12-16T14:00:00+00:00","leaves_at":"2027-03-16T14:00:00+00:00","place_picture":null,
         "description":"Sixth graders bought toys for Toys for Tots.","kind":"news",
         "source_url":"https://www.facebook.com/x/\(id)","poster":{"aspect":1.0,"comments":3},"heart_count":4,
         "hearted":false}}
        """ }
        let json = "[" + row("new", #""https://example.com/a.jpg""#) + "," + row("old", "null") + "]"
        let stories = try CommunityAPI.myLikesRows(from: Data(json.utf8)).news
        XCTAssertEqual(stories.map(\.id), ["new", "old"])
        XCTAssertTrue(stories[0].drawsAsPost)
        XCTAssertFalse(stories[1].drawsAsPost)
        XCTAssertEqual([stories[0].comments, stories[0].heartCount], [3, 4])
    }

    /// The sample screens answer the read with the sample News, so the tab shows stories under `-town-samples`.
    func testTheSamplesAnswerTheRead() throws {
        var request = URLRequest(url: URL(string: "https://x.supabase.co/rest/v1/rpc/get_community_stories")!)
        request.httpMethod = "POST"
        let data = try XCTUnwrap(SampleAnswers.answer(request))
        XCTAssertFalse(try CommunityAPI.myLikesRows(from: data).news.isEmpty)
    }
    /// A picked post sits among the News by when it was posted, newest first (friends 24).
    @MainActor func testPickedPostsSitAmongTheNewsNewestFirst() {
        let day = { (n: Double) in Date(timeIntervalSince1970: n * 86_400) }
        let news = { (id: String, n: Double) in
            TownNews(id: id, place: "JoeTown", words: id, post: URL(string: "https://example.com")!, leavesAt: day(99),
                     published: day(n))
        }
        let post = { (id: String, n: Double) in
            TownPost(id: id, poster: .init(id: "p", name: "Marlene"), words: id, posted: day(n), leavesAt: day(99))
        }
        let items = CommunityStories.merged(news: [news("n5", 5), news("n3", 3)],
                                            posts: [post("p1", 1), post("p4", 4), post("p6", 6)])
        XCTAssertEqual(items.map(\.id), ["post:p6", "news:n5", "post:p4", "news:n3", "post:p1"])
    }

    /// The samples read a picked post by its id, as the Town feed sends it (friends 24's frames).
    func testTheSamplesAnswerAPostByItsID() throws {
        var request = URLRequest(url: URL(string: "https://x.supabase.co/rest/v1/rpc/get_post")!)
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: ["p_id": "sample-post-1"])
        let lines = try CommunityAPI.townFeedLines(from: XCTUnwrap(SampleAnswers.answer(request)))
        guard case .post(let post)? = lines.first else { return XCTFail("no post") }
        XCTAssertEqual(post.poster.name, "Marlene Ostendorf")
    }
}
