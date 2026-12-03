//
//  GamePhotoTests.swift
//  A game's action photo (BP app game-card 41): read from `private.event_game`'s `photo`, credited to its source, kept
//  through a realtime score, and none when it doesn't read, so the card stays split.
//

import XCTest
@testable import BlockParty

@MainActor
final class GamePhotoTests: XCTestCase {
    private func game(_ more: String = "") throws -> Game {
        let json = #"{"sport":"Hockey","teams":[{"name":"St. Scholastica"},{"name":"Saint Benedict","local":true}]"# + more + "}"
        return try XCTUnwrap(try JSONDecoder().decode(Game.Lenient.self, from: Data(json.utf8)).value)
    }

    func testThePhotoReadsWithItsCredit() throws {
        let photo = try XCTUnwrap(try game(#","photo":{"url":"https://x/csb.webp","credit":"Saint Ben's Athletics","site":"https://gobennies.com/news/a"}"#).photo)
        XCTAssertEqual(photo.url.absoluteString, "https://x/csb.webp")
        XCTAssertEqual(photo.kind, .photo)
        XCTAssertEqual(photo.creditLine, "Saint Ben's Athletics")
    }

    func testNoCreditIsTheSitesName() throws {
        let photo = try XCTUnwrap(try game(#","photo":{"url":"https://x/a.webp","credit":null,"site":"https://www.csbsjurecord.com/x/"}"#).photo)
        XCTAssertEqual(photo.creditLine, "csbsjurecord")
    }

    func testNoPhotoOrOneThatDoesntReadKeepsTheSplitCard() throws {
        XCTAssertNil(try game().photo)
        XCTAssertNil(try game(#","photo":{"credit":"x"}"#).photo, "no url")
        XCTAssertEqual(try game(#","photo":7"#).sport, "Hockey", "a bad photo never costs the game")
    }

    func testARealtimeScoreKeepsThePhoto() throws {
        let scored = try game(#","photo":{"url":"https://x/csb.webp"}"#).with(final: [2, 3], live: nil)
        XCTAssertEqual(scored.photo?.url.absoluteString, "https://x/csb.webp")
        XCTAssertEqual(scored.final, [2, 3])
    }
}
