//
//  GamePhotoTests.swift
//  A game never shows a photo (Jesse, 2027-01-01, BP app game-card 53): `private.event_game` still sends its team's
//  action photo, and the app reads the game as if it had none, so its card and its page are its teams' colors.
//

import XCTest
@testable import BlockParty

@MainActor
final class GamePhotoTests: XCTestCase {
    private func game(_ more: String = "") throws -> Game {
        let json = #"{"sport":"Hockey","teams":[{"name":"St. Scholastica"},{"name":"Saint Benedict","local":true}]"# + more + "}"
        return try XCTUnwrap(try JSONDecoder().decode(Game.Lenient.self, from: Data(json.utf8)).value)
    }

    func testASentPhotoIsTheSameGameAsNone() throws {
        let sent = try game(#","photo":{"url":"https://x/csb.webp","credit":"Saint Ben's Athletics","site":"https://gobennies.com/news/a"}"#)
        XCTAssertEqual(sent, try game())
        XCTAssertEqual(sent.with(final: [2, 3], live: nil), try game().with(final: [2, 3], live: nil), "a realtime score brings none either")
    }

    func testABadPhotoNeverCostsTheGame() throws {
        XCTAssertEqual(try game(#","photo":7"#).sport, "Hockey")
        XCTAssertEqual(try game(#","photo":{"credit":"x"}"#).sport, "Hockey")
    }
}
