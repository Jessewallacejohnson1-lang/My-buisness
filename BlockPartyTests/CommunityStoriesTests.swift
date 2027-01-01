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

    /// A live warning (friends 35) reads as News with its area and end, and a row with no `warning` key is plain News.
    /// Its kind is "news": friends 34's app, which knows no warning, draws it as the News card it drew before.
    func testAWarningReadsAsNewsWithItsAreaAndEnd() throws {
        let json = """
        [{"news":{"id":"w","title":"Dense fog advisory","image_url":null,"source_name":"National Weather Service",
         "created_at":"2027-01-10T14:00:00+00:00","leaves_at":"2027-01-10T17:00:00+00:00","place_picture":null,
         "description":"Visibility one quarter mile or less in dense fog.","kind":"news",
         "source_url":"https://forecast.weather.gov/showsigwx.php?warnzone=MNZ049&warncounty=MNC145",
         "poster":{"town":"Stearns County"},"heart_count":0,"hearted":false,
         "warning":{"area":"Stearns County","ends_at":"2027-01-10T17:00:00+00:00"}}},
         {"news":{"id":"n","title":"Plain","source_name":"WJON","created_at":"2027-01-10T14:00:00+00:00",
         "leaves_at":"2027-01-17T14:00:00+00:00","kind":"news","source_url":"https://wjon.com/a/"}}]
        """
        let stories = try CommunityAPI.myLikesRows(from: Data(json.utf8)).news
        XCTAssertEqual(stories.map(\.id), ["w", "n"])
        XCTAssertEqual(stories[0].warning, TownWarning(area: "Stearns County",
                                                       ends: DateHelpers.timestamp("2027-01-10T17:00:00+00:00")))
        XCTAssertNil(stories[1].warning)
    }

    /// "Stearns County · Until 11 AM" today, "Until Fri 6 PM" another day, the area alone with no end.
    func testAWarningsLineSaysItsEnd() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let at = { (day: Int, hour: Int, minute: Int) in
            calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
        }
        let now = at(6, 8, 20)  // a Wednesday
        XCTAssertEqual(TownWarning(area: "Stearns County", ends: at(6, 11, 0)).line(now: now, calendar: calendar),
                       "Stearns County · Until 11 AM")
        XCTAssertEqual(TownWarning(area: "Stearns County", ends: at(6, 9, 30)).line(now: now, calendar: calendar),
                       "Stearns County · Until 9:30 AM")
        XCTAssertEqual(TownWarning(area: "Stearns County", ends: at(8, 18, 0)).line(now: now, calendar: calendar),
                       "Stearns County · Until Fri 6 PM")
        XCTAssertEqual(TownWarning(area: "Stearns County").line(now: now, calendar: calendar), "Stearns County")
    }

    /// The sign by the warning's name; one the list doesn't know gets the triangle.
    func testAWarningsSignByItsName() {
        XCTAssertEqual(["Dense fog advisory", "Winter storm warning", "Freezing rain advisory", "Wind chill warning",
                        "Severe thunderstorm warning", "Tornado warning", "Flood watch", "Wind advisory", "Red flag warning",
                        "Child abduction emergency", "Police ask for help"].map(TownWarning.symbol),
                       ["cloud.fog", "cloud.snow", "cloud.sleet", "thermometer.snowflake", "cloud.bolt.rain", "tornado",
                        "water.waves", "wind", "flame", "exclamationmark.triangle", "exclamationmark.triangle"])
    }

    /// A warning stays on top though a picked post is newer (friends 35).
    @MainActor func testAWarningStaysAbovePickedPosts() {
        let day = { (n: Double) in Date(timeIntervalSince1970: n * 86_400) }
        var fog = TownNews(id: "w", place: "National Weather Service", words: "Fog", post: URL(string: "https://example.com")!,
                           leavesAt: day(99), published: day(1))
        fog.warning = TownWarning(area: "Stearns County", ends: day(99))
        let news = TownNews(id: "n3", place: "JoeTown", words: "n3", post: URL(string: "https://example.com")!,
                            leavesAt: day(99), published: day(3))
        let post = TownPost(id: "p6", poster: .init(id: "p", name: "Marlene"), words: "p6", posted: day(6), leavesAt: day(99))
        XCTAssertEqual(CommunityStories.merged(news: [fog, news], posts: [post]).map(\.id), ["news:w", "post:p6", "news:n3"])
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
