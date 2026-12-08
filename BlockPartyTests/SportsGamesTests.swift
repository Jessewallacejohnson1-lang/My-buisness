//
//  SportsGamesTests.swift
//  Today's games on Search's Sports page (BP app game-card 45): each chip's white pill says the start time, "Now" while
//  the game is on ("Live" and the score when one comes in), or "Final"; games on now come first and finished ones last, the read's order kept between.
//

import XCTest
@testable import BlockParty

final class SportsGamesTests: XCTestCase {
    private func game(final: [Int]? = nil) -> Game {
        let finalJSON = final.map { "[\($0[0]), \($0[1])]" } ?? "null"
        let json = """
        {"sport": "Boys Basketball", "final": \(finalJSON),
         "teams": [{"name": "Sartell", "short": "Sartell"}, {"name": "Tech", "short": "Tech"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    private func card(_ title: String, at time: String, final: [Int]? = nil) -> FeedCardItem {
        var card = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        card.eventDate = "2026-12-08"
        card.startTime = time
        card.game = game(final: final)
        return card
    }

    /// 7:30 PM in St. Joseph on 2026-12-08.
    private var evening: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Town.timeZone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 19, minute: 30))!
    }

    @MainActor
    func testThePillSaysTheTimeNowOrFinal() {
        let later = card("Later", at: "9 PM"), on = card("On", at: "7 PM"), over = card("Over", at: "4 PM", final: [61, 58])
        XCTAssertEqual(GameChip.status(later, game: later.game!, at: evening).text, "9 PM")
        XCTAssertNil(GameChip.status(later, game: later.game!, at: evening).dot)
        XCTAssertEqual(GameChip.status(on, game: on.game!, at: evening).text, "Now")
        XCTAssertEqual(GameChip.status(on, game: on.game!, at: evening).dot, Hue.now)
        XCTAssertEqual(GameChip.status(over, game: over.game!, at: evening).text, "Final")
        XCTAssertEqual(GameChip.spoken(on, game: on.game!, at: evening), "Sartell vs Tech, Boys Basketball, Now")
    }

    @MainActor
    func testGamesOnNowComeFirstAndFinishedOnesLast() {
        let games = [card("Followed, later", at: "9 PM"), card("Over", at: "4 PM", final: [61, 58]),
                     card("On", at: "7 PM"), card("Later", at: "9:15 PM")]
        XCTAssertEqual(SportsGames.order(games, live: nil, at: evening).map(\.title),
                       ["On", "Followed, later", "Later", "Over"])
    }
}
