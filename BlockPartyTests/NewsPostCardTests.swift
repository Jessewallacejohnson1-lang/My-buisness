//
//  NewsPostCardTests.swift
//  BlockPartyTests — which card a News gets (BP app post-card 02): a business's News with its own photo is a post with
//  its Strip, a Newsroom's keeps the News card, and one with no photo is a
//  neighbour's no-photo post (post-card 03). The mark comes in the read's
//  poster; a read without it (an older server) is a business's.
//

import XCTest
@testable import BlockParty

final class NewsPostCardTests: XCTestCase {

    private func line(poster: String?, image: String? = "https://x/p.webp") throws -> TownNews {
        let posterField = poster.map { #","poster":\#($0)"# } ?? ""
        let imageField = image.map { #","image_url":"\#($0)""# } ?? ""
        let feed = """
        [{"id":"n1","title":"Holiday cookies","created_at":"2026-11-11T15:00:00+00:00","leaves_at":"2099-10-14T15:00:00+00:00",
          "kind":"news","source_url":"https://www.instagram.com/p/abc/","source_name":"Coborn's"\(imageField)\(posterField)}]
        """
        guard case .news(let news)? = try CommunityAPI.townFeedLines(from: Data(feed.utf8)).first else {
            struct NotNews: Error {}
            throw NotNews()
        }
        return news
    }

    func testABusinessNewsWithAPhotoIsAPost() throws {
        let news = try line(poster: #"{"aspect":0.8}"#)
        XCTAssertFalse(news.newsroom)
        XCTAssertTrue(news.drawsAsPost)
    }

    func testANewsroomNewsKeepsTheNewsCard() throws {
        let news = try line(poster: #"{"aspect":1.5,"newsroom":true}"#)
        XCTAssertTrue(news.newsroom)
        XCTAssertFalse(news.drawsAsPost)
    }

    func testANewsWithNoPhotoIsNotThisCard() throws {
        XCTAssertFalse(try line(poster: nil, image: nil).drawsAsPost, "a business's with no photo: post-card 03")
        XCTAssertFalse(try line(poster: #"{"newsroom":true}"#, image: nil).drawsAsPost)
    }

    /// With no photo (post-card 03): a business's is a neighbour's no-photo post, a Newsroom's keeps its small card,
    /// and one with its photo is the photo post, never both.
    func testANewsWithNoPhotoIsATextPostUnlessANewsroomsOne() throws {
        XCTAssertTrue(try line(poster: nil, image: nil).drawsAsTextPost)
        XCTAssertTrue(try line(poster: #"{"newsroom":false}"#, image: nil).drawsAsTextPost)
        XCTAssertFalse(try line(poster: #"{"newsroom":true}"#, image: nil).drawsAsTextPost)
        XCTAssertFalse(try line(poster: nil).drawsAsTextPost)
        XCTAssertFalse(try line(poster: #"{"newsroom":true}"#).drawsAsTextPost)
    }

    /// An Area news's town comes in its poster (BP app area-news 04); the Town's own News has none.
    func testTheTownComesInThePoster() throws {
        XCTAssertEqual(try line(poster: #"{"newsroom":true,"town":"Sartell"}"#, image: nil).town, "Sartell")
        XCTAssertNil(try line(poster: #"{"newsroom":true}"#, image: nil).town)
        XCTAssertNil(try line(poster: nil).town)
    }

    /// The Town's own News ("JoeTown") comes with no picture: the app's Town logo, never a "J". Another place's with
    /// none still shows its letter.
    func testTheTownsOwnNewsWearsTheTownLogo() {
        XCTAssertEqual(Town.picture(source: "JoeTown"), PlacePicture(url: Town.logoURL, kind: .logo))
        XCTAssertNil(Town.picture(source: "Coborn's"))
        XCTAssertNil(Town.picture(source: nil))
    }

    func testAReadWithoutTheMarkIsABusinesss() throws {
        XCTAssertTrue(try line(poster: nil).drawsAsPost)
    }

    /// "November 11 · Instagram": the day it was posted and where; a site's name without its ending.
    func testTheStripSaysWhenAndWhere() throws {
        XCTAssertTrue(try line(poster: nil).postedLine().hasSuffix(" · Instagram"))
        XCTAssertTrue(try line(poster: nil).postedLine().hasPrefix("November 1"), "the post's day, in the phone's zone")
    }

    /// VoiceOver reads the line as a sentence: "Posted November 11 on Instagram" (post-card 11).
    func testTheStripsLineIsReadAloudAsASentence() throws {
        let spoken = try line(poster: nil).postedSpoken()
        XCTAssertTrue(spoken.hasPrefix("Posted November 1"), spoken)
        XCTAssertTrue(spoken.hasSuffix(" on Instagram"), spoken)
    }

    /// With no photo the header's grey line says where it was posted too (post-card 12), an Area news's town in News's place.
    func testANoPhotoPostsLineSaysWhere() throws {
        let news = try line(poster: nil, image: nil)
        let now = try XCTUnwrap(news.published).addingTimeInterval(2 * 86_400)
        XCTAssertEqual(news.whenAndWhere(now: now), "News · 2d · Instagram")
        let sartell = try line(poster: #"{"town":"Sartell"}"#, image: nil)
        XCTAssertEqual(sartell.whenAndWhere(now: now), "Sartell · 2d · Instagram")
    }

    /// The viewer swipes every photo of the post, else its one.
    func testTheViewerHasThePostsPhotos() throws {
        XCTAssertEqual(try line(poster: nil).viewerPhotos.map(\.url.absoluteString), ["https://x/p.webp"])
        let several = try line(poster: #"{"photos":["https://x/1.webp","https://x/2.webp"]}"#)
        XCTAssertEqual(several.viewerPhotos.map(\.url.absoluteString), ["https://x/1.webp", "https://x/2.webp"])
    }
}
