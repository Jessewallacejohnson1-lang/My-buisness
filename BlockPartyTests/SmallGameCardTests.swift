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
