//
//  SmallGameCardTests.swift
//  A regular game is a small row in the Town feed and a Big game keeps the split card (BP app game-card 48): the feed
//  says which with each game's `big`, and a read without it is a regular game.
//

import SwiftUI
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

    /// The sample is hockey, so its tie is settled in a shootout (game-card 51); soccer's words are `GameShootoutTests`'.
    func testAFinalOnPenaltiesSaysWhoWon() {
        let extra = #", "final": [1, 1], "live": {"score": [1, 1], "period": "OT", "complete": true, "shootout": {"score": [5, 4], "who": "APO"}}"#
        XCTAssertEqual(SmallGameCard.line(game(extra), item, at: at(22)).text, "APO wins 5–4 in a shootout")
    }
}

/// Each logo's seat on the 56 pt square (BP app game-card 49; Jesse, 2026-12-30: "They can touch it, they just can't
/// go past"): whole on its own colour, whatever its shape.
@MainActor
final class SmallGameSeatTests: XCTestCase {
    private let square = CGRect(x: 0, y: 0, width: SmallGameMetric.picture, height: SmallGameMetric.picture)
    /// Under a point's rounding: a corner on the line's edge counts as on its own colour.
    private let hair: CGFloat = 0.01

    private func own(_ side: Int) -> Path { SplitSide(side: side, line: SmallGameMetric.line).path(in: square) }

    func testEveryShapeStaysOnItsOwnColour() {
        // Past both ends of the live files' shapes (0.6 to 5.4 wide, 228 files, 2026-12-30).
        for side in 0..<2 {
            for aspect in stride(from: CGFloat(0.4), through: 6, by: 0.1) {
                let seat = SmallGameMetric.seat(CGSize(width: aspect * 100, height: 100), side: side)
                let inside = seat.insetBy(dx: hair, dy: hair)
                for corner in [CGPoint(x: inside.minX, y: inside.minY), CGPoint(x: inside.maxX, y: inside.minY),
                               CGPoint(x: inside.minX, y: inside.maxY), CGPoint(x: inside.maxX, y: inside.maxY)] {
                    XCTAssertTrue(own(side).contains(corner), "side \(side), \(aspect) wide: \(corner)")
                }
                XCTAssertLessThanOrEqual(max(seat.width, seat.height), SmallGameMetric.logo + hair)
                XCTAssertEqual(seat.width / seat.height, aspect, accuracy: 0.01, "its own shape")
            }
        }
    }

    func testASquareLogoTouchesTheLine() {
        let seat = SmallGameMetric.seat(CGSize(width: 1, height: 1), side: 0)
        XCTAssertEqual(seat.width, 20.4, accuracy: 0.05, "the mock's A")
        XCTAssertEqual(seat.midY, SmallGameMetric.picture / 2 - 4, accuracy: 0.001, "4 pt up")
        XCTAssertFalse(own(0).contains(CGPoint(x: seat.maxX + hair, y: seat.maxY)), "its near corner is on the line's edge")
    }

    func testATallLogoKeepsItsFullHeight() {
        XCTAssertEqual(SmallGameMetric.seat(CGSize(width: 82, height: 100), side: 0).height, SmallGameMetric.logo, accuracy: 0.001)
    }

    func testTheAwayLogoIsTheHomeOneTurnedThroughTheCentre() {
        let home = SmallGameMetric.seat(CGSize(width: 2, height: 1), side: 0)
        let away = SmallGameMetric.seat(CGSize(width: 2, height: 1), side: 1)
        XCTAssertEqual(away.midX, SmallGameMetric.picture - home.midX, accuracy: 0.001)
        XCTAssertEqual(away.midY, SmallGameMetric.picture - home.midY, accuracy: 0.001)
        XCTAssertEqual(away.size.width, home.size.width, accuracy: 0.001)
    }

    func testTheGoingTagCoversNoLogo() {
        let tagTop = SmallGameMetric.picture - (SmallCardMetric.tagHeight - SmallCardMetric.tagDrop)
        for aspect in stride(from: CGFloat(0.4), through: 6, by: 0.1) {
            XCTAssertLessThanOrEqual(SmallGameMetric.seat(CGSize(width: aspect, height: 1), side: 1).maxY, tagTop + hair)
        }
    }

    func testAFileWithNoSizeSitsAsASquare() {
        XCTAssertEqual(SmallGameMetric.seat(.zero, side: 0), SmallGameMetric.seat(CGSize(width: 1, height: 1), side: 0))
    }
}
