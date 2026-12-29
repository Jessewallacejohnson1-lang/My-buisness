//
//  LatestNewsTests.swift
//  BlockPartyTests — a Newsroom's latest News on its page (BP app area-news 11): which stories show, in what order,
//  and what the read asks for.
//

import XCTest
@testable import BlockParty

@MainActor
final class LatestNewsTests: XCTestCase {
    private let now = DateHelpers.timestamp("2026-12-29T18:00:00+00:00")!

    private func row(_ id: String, _ title: String, published: String = "2026-12-27T15:00:00+00:00",
                     created: String? = nil, posted: String? = nil, starts: String? = nil, ends: String? = nil,
                     town: String? = nil, link: String? = "https://thenewsleaders.com/a", photos: String = "[]") -> String {
        let text = { (value: String?) in value.map { "\"\($0)\"" } ?? "null" }
        return """
        {"id":"\(id)","title":"\(title)","blurb":"The council votes in January on the plan.","source_name":"The Newsleaders",
         "source_url":\(text(link)),"town":\(text(town)),"created_at":"\(created ?? published)","posted_at":\(text(posted)),
         "published_at":"\(published)","starts_at":\(text(starts)),"ends_on":\(text(ends)),"place_photos":\(photos)}
        """
    }

    private func stories(_ rows: String...) throws -> [TownNews] {
        try LatestNews.stories(from: Data("[\(rows.joined(separator: ","))]".utf8), now: now)
    }

    func testNewestFirstByTheDayItsPostWentUp() throws {
        let news = try stories(row("a", "Added today, posted last week", published: "2026-12-29T12:00:00+00:00",
                                   posted: "2026-12-21T12:00:00+00:00"),
                               row("b", "Two days old"),
                               row("c", "Held back until today", published: "2026-12-29T12:00:00+00:00",
                                   created: "2026-12-20T12:00:00+00:00", posted: "2026-12-20T12:00:00+00:00"))
        XCTAssertEqual(news.map(\.id), ["c", "b", "a"])
        XCTAssertEqual(news.map { LatestNews.when($0, now: now) }, ["6h", "2d", "1w"])
    }

    func testAStoryLeavesAfterItsLastDay() throws {
        let news = try stories(row("ended", "Offices closed on Christmas", ends: "2026-12-28"),
                               row("last-day", "Drop-off closes tonight", ends: "2026-12-29"),
                               row("was-on", "Meeting last night", starts: "2026-12-28T23:00:00+00:00"),
                               row("its-own-date", "Swim academy coming", published: "2026-12-19T12:17:42+00:00",
                                   starts: "2026-12-19T06:00:00+00:00"),
                               row("told-after", "What the council decided", starts: "2026-12-20T23:00:00+00:00"))
        XCTAssertEqual(Set(news.map(\.id)), ["last-day", "its-own-date", "told-after"])
    }

    func testATitleToldAgainShowsOnceAtItsNewest() throws {
        let news = try stories(row("old", "Holiday: City Offices Closed", published: "2026-12-20T15:00:00+00:00"),
                               row("new", "Holiday: city offices closed"))
        XCTAssertEqual(news.map(\.id), ["new"])
    }

    func testARowNeedsAStoryToOpen() throws {
        XCTAssertEqual(try stories(row("none", "No link", link: nil), row("blank", "Blank link", link: "")), [])
    }

    /// The page can't tell who is under 18, so a story kept to adults shows to nobody there.
    func testAnAdultsStoryStaysOut() throws {
        let news = try stories(row("plus", "Wine night, 21+"), row("over", "Bingo for 18 and over"),
                               row("must", "Must be 21 to enter"), row("dollars", "A $21+ gift for the shelter"),
                               row("route", "Highway 21 closes"))
        XCTAssertEqual(Set(news.map(\.id)), ["dollars", "route"])
    }

    func testItsPhotoAndTown() throws {
        let news = try stories(row("a", "New roundabout", town: "Sartell",
                                   photos: #"[{"url":"https://x.co/1.jpg","width":1200,"height":800,"whole":false}]"#))
        XCTAssertEqual(news.first?.photo, URL(string: "https://x.co/1.jpg"))
        XCTAssertEqual(news.first?.photoAspect, 1.5)
        XCTAssertEqual(news.first?.newsroom, true)
        XCTAssertEqual(news.first.flatMap { LatestNews.when($0, now: now) }, "Sartell · 2d")
    }

    /// A Place's News by its registry entry, the City's by the name its News carry; only what is out, read again after
    /// a minute, and a read that fails keeps the list.
    func testTheReadAndItsMinute() async {
        let server = FakeServer()
        server.answers["board_items"] = .init(body: "[\(row("a", "New roundabout"))]")
        let model = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: server.send))
        let asked = { (request: URLRequest?) in
            Dictionary((URLComponents(url: request!.url!, resolvingAgainstBaseURL: false)?.queryItems ?? [])
                .map { ($0.name, [$0.value ?? ""]) }, uniquingKeysWith: +)
        }

        await model.loadNews(.place("newsleaders"), now: now)
        XCTAssertEqual(model.latestNews[.place("newsleaders")]?.map(\.id), ["a"])
        let place = asked(server.requests.last)
        XCTAssertEqual(place["place_entry_id"], ["eq.newsleaders"])
        XCTAssertEqual(place["newsroom"], ["is.true"])
        XCTAssertEqual(place["status"], ["eq.published"])
        XCTAssertEqual(place["published_at"], ["gt.2026-11-29T18:00:00Z", "lte.2026-12-29T18:00:00Z"])

        await model.loadNews(.place("newsleaders"), now: now.addingTimeInterval(30))
        XCTAssertEqual(server.requests.count, 1, "read under a minute ago")
        await model.loadNews(.place("newsleaders"), again: true, now: now.addingTimeInterval(30))
        XCTAssertEqual(server.requests.count, 2, "a pull to refresh reads it anyway")
        server.failure = URLError(.notConnectedToInternet)
        await model.loadNews(.place("newsleaders"), now: now.addingTimeInterval(90))
        XCTAssertGreaterThan(server.requests.count, 2)
        XCTAssertEqual(model.latestNews[.place("newsleaders")]?.map(\.id), ["a"], "a failed read keeps the last")

        server.failure = nil
        await model.loadNews(.source("City of St. Joseph"), now: now)
        XCTAssertEqual(asked(server.requests.last)["source_name"], ["eq.City of St. Joseph"])
    }
}
