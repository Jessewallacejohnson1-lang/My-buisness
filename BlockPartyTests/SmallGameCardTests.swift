//
//  SmallGameCardTests.swift
//  A regular game is a small row in the Town feed and a Big game keeps the split card (BP app game-card 48): the feed
//  says which with each game's `big`, and a read without it is a regular game.
//

import XCTest
@testable import BlockParty

final class SmallGameCardTests: XCTestCase {
    private func game(big: String?) -> Game {
        let bigJSON = big.map { ", \"big\": \($0)" } ?? ""
        let json = """
        {"sport": "Football", "occasion": null\(bigJSON),
         "teams": [{"name": "Saint John's", "short": "Saint John's"}, {"name": "Concordia", "short": "Concordia"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    func testABigGameSaysSo() {
        XCTAssertTrue(game(big: "true").big)
    }

    func testEveryOtherGameIsRegular() {
        XCTAssertFalse(game(big: "false").big)
        XCTAssertFalse(game(big: nil).big, "a read that doesn't send it")
        XCTAssertFalse(game(big: "null").big)
    }

    func testABigGameStaysBigThroughALiveUpdate() {
        XCTAssertTrue(game(big: "true").with(final: [14, 7], live: nil).big)
    }
}

/// The row's second line in each state (the mock's B): before, Now, Live, Final, and a final won on penalties.
@MainActor
final class SmallGameLineTests: XCTestCase {
    /// 7:30 PM in St. Joseph on Sunday, Nov 15, 2026, with `minute` past.
    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        var parts = DateComponents(year: 2026, month: 11, day: 15, hour: hour, minute: minute)
        parts.timeZone = Town.timeZone
        return Town.gregorian.date(from: parts)!
    }

    private var item: FeedCardItem {
        var item = FeedCardItem(id: "g", title: "Apollo vs Tech", dateChip: "", metaLine: "",
                                image: .eventPhoto(URL(string: "https://x/g.webp")!), recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                                eventDate: "2026-11-15", startTime: "7 PM")
        item.liveKind = true
        return item
    }

    private func game(_ extra: String = "") -> Game {
        let json = """
        {"sport": "Boys Hockey", "occasion": null\(extra),
         "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Tech", "short": "Tech"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    func testBeforeItSaysTheSportAndWhen() {
        let line = SmallGameCard.line(game(), item, at: at(12))
        XCTAssertNil(line.dot)
        XCTAssertTrue(line.text.hasPrefix("Boys Hockey · "), line.text)
        XCTAssertTrue(line.text.hasSuffix("7 PM"), line.text)
        XCTAssertEqual(line.short.map { "Boys Hockey · \($0)" }, line.text, "where it doesn't fit, the when alone")
    }

    func testUnderTodayItSaysTheTimeAlone() {
        var item = item
        item.eventDate = Town.format(.now, "yyyy-MM-dd")  // a card's "Today" reads the real clock
        let line = SmallGameCard.line(game(), item, at: at(12), timeOnly: true)
        XCTAssertEqual(line.text, "Boys Hockey · 7 PM")
        XCTAssertEqual(line.short, "7 PM")
    }

    func testOnWithNoScoreItSaysNow() {
        let line = SmallGameCard.line(game(), item, at: at(19, 10))
        XCTAssertNotNil(line.dot)
        XCTAssertEqual(line.text, "Now · Boys Hockey")
    }

    func testAFinalSaysFinalAndTheSport() {
        let line = SmallGameCard.line(game(#", "final": [4, 2]"#), item, at: at(22))
        XCTAssertNil(line.dot)
        XCTAssertEqual(line.text, "Final · Boys Hockey")
    }

    func testAFinalOnPenaltiesSaysWhoWon() {
        let extra = #", "final": [1, 1], "live": {"score": [1, 1], "period": "OT", "complete": true, "shootout": {"score": [5, 4], "who": "APO"}}"#
        XCTAssertEqual(SmallGameCard.line(game(extra), item, at: at(22)).text, "APO wins 5–4 on penalties")
    }
}
