//
//  SampleAnswersTests.swift
//  BlockPartyTests — every sample answer decodes through the real decoders, and the saved ones move on to today
//  (BP app codebase-health-3 24). A sample that no longer matches the server fails here.
//

import XCTest
@testable import BlockParty

final class SampleAnswersTests: XCTestCase {
    private let now = Date()

    /// Every Town feed sample, whatever flag stages it, is a row `get_town_feed`'s decoder keeps.
    func testEveryTownFeedSampleDecodes() {
        let rows = TownFixtures.eventRows(now: now) + TownFixtures.gameRows(now: now) + TownFixtures.postRows(now: now)
            + TownFixtures.newsRows(now: now) + [TownFixtures.flyerRow(now: now)]
        let entries = TownFixtures.entries(rows)
        XCTAssertEqual(entries.count, rows.count, "a row the decoder left out")
        XCTAssertEqual(entries.compactMap(\.card).count, 7 + TownFixtures.gameRows(now: now).count)
        XCTAssertEqual(entries.compactMap(\.post).count, 2)
        XCTAssertEqual(entries.compactMap(\.news).count, 7)
    }

    /// What the samples are for survives the decoder: the market's saved photo keeps its credit, the council meeting
    /// shows the City's logo, the park concert names two friends Going and why it's in the feed.
    func testTheSamplesKeepWhatTheyStage() throws {
        let cards = Dictionary(uniqueKeysWithValues: TownFixtures.entries(TownFixtures.eventRows(now: now))
            .compactMap(\.card).map { ($0.id, $0) })
        guard case .placePhoto(_, let credit, _, _)? = cards["e2"]?.image else { return XCTFail("e2's photo") }
        XCTAssertEqual(credit, "Resurrection Lutheran")
        guard case .placeLogo? = cards["e5"]?.image else { return XCTFail("e5's logo") }
        XCTAssertEqual(cards["e1"]?.friendsGoing.map(\.name), ["Sam", "Marlene"])
        XCTAssertNotNil(cards["e1"]?.why)
        XCTAssertEqual(cards["e3"]?.ages, "Ages 12 and under")
        XCTAssertEqual(cards["e4"]?.price, "Free, donations welcome")
    }

    /// A sample keeps its clock time and is never over: late in the evening, tonight's 7 PM concert is tomorrow's.
    func testASampleIsNeverOverByEvening() {
        let evening = Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 21))!
        let card = TownFixtures.entries(TownFixtures.eventRows(now: evening)).compactMap(\.card).first { $0.id == "e1" }
        XCTAssertEqual(card?.eventDate, "2026-12-06")
    }

    /// The samples keep the feed's order the UI tests and stills lean on: the park concert first, the council next.
    func testTheSamplesKeepTheirOrder() {
        let ids = TownFixtures.entries(TownFixtures.eventRows(now: now)).compactMap(\.card).map(\.id)
        XCTAssertEqual(ids.filter(["e1", "e5", "e2"].contains), ["e1", "e5", "e2"])
    }

    /// You's Going and Liked samples are rows their reads' decoders keep, Liked's hearted.
    func testYouSamplesDecode() throws {
        let going = YouCalendar.goingRows(now: now)
        XCTAssertFalse(going.isEmpty)
        XCTAssertEqual(YouCalendar.samples(now: now).count, going.count)
        let likedRows = YouCalendar.likedRows(now: now)
        let liked = try CommunityAPI.myLikesRows(from: JSONSerialization.data(withJSONObject: likedRows))
        XCTAssertEqual(liked.events.count + liked.news.count, likedRows.count)
        XCTAssertTrue(liked.events.allSatisfy(\.hearted))
        XCTAssertEqual(liked.news.map(\.place), ["The Wandering Cow"])
    }

    /// Every saved answer is JSON, and a read filed today is found tomorrow.
    func testSavedAnswersAreJSON() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "sample-answers", withExtension: "json"))
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let answers = try XCTUnwrap(all["answers"] as? [String: String])
        XCTAssertFalse(answers.isEmpty)
        for (key, answer) in answers {
            XCTAssertNoThrow(try JSONSerialization.jsonObject(with: Data(answer.utf8), options: .fragmentsAllowed), key)
        }
    }

    /// A saved answer's dates and times move on by the days since it was saved; an address with a date in it stays.
    func testASavedAnswerMovesOnToToday() throws {
        let saved = #"[{"d":"2026-12-05","t":"2026-12-05T18:00:00+00:00","u":"https://x.co/2026-12-05.jpg"}]"#
        let moved = try XCTUnwrap(SampleAnswers.moved(saved, days: 2).flatMap { String(data: $0, encoding: .utf8) })
        XCTAssertEqual(moved, #"[{"d":"2026-12-07","t":"2026-12-07T18:00:00Z","u":"https://x.co/2026-12-05.jpg"}]"#)
    }

    /// A request is filed by its days from today, so the same read on another day finds the same answer.
    func testARequestIsFiledByDaysFromToday() throws {
        func request(_ day: String) -> URLRequest {
            var request = URLRequest(url: URL(string: "https://x.co/rest/v1/club_events?event_date=gte.\(day)")!)
            request.httpMethod = "GET"
            return request
        }
        let today = Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 12))!
        let tomorrow = today.addingTimeInterval(86_400)
        XCTAssertEqual(SampleAnswers.key(request("2026-12-05"), now: today), "GET /rest/v1/club_events?event_date=gte.@d0 ")
        XCTAssertEqual(SampleAnswers.key(request("2026-12-06"), now: tomorrow), SampleAnswers.key(request("2026-12-05"), now: today))
    }
}
