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
}
