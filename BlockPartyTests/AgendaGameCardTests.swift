//
//  AgendaGameCardTests.swift
//  A game on You's Agenda (BP app backlog 47): what its top line says, which score it shows and which side fades.
//

import XCTest
@testable import BlockParty

final class AgendaGameCardTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func game(final: [Int]? = nil, live: [Int]? = nil, at: Date? = nil) -> Game {
        let finalJSON = final.map { "[\($0[0]), \($0[1])]" } ?? "null"
        let stamp = at.map { DateHelpers.timestampString($0) }.map { ", \"at\": \"\($0)\"" } ?? ""
        let liveJSON = live.map { "{\"score\": [\($0[0]), \($0[1])], \"period\": \"Q3\", \"complete\": false\(stamp)}" } ?? "null"
        let json = """
        {"sport": "Football", "occasion": null, "final": \(finalJSON), "live": \(liveJSON),
         "teams": [{"name": "Saint John's", "short": "Saint John's"}, {"name": "Gustavus Adolphus", "short": "Gustavus"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    func testNoScoreShowsTheTimeThenNow() {
        let g = game()
        XCTAssertEqual(AgendaGameCard.top(g, on: false, at: now), .time)
        XCTAssertEqual(AgendaGameCard.top(g, on: true, at: now), .now)
        XCTAssertNil(AgendaGameCard.score(g))
        XCTAssertFalse(AgendaGameCard.faded(g, 0) || AgendaGameCard.faded(g, 1))
    }

    func testLiveShowsTheScoreAndFadesNeither() {
        let g = game(live: [21, 14], at: now.addingTimeInterval(-30))
        XCTAssertEqual(AgendaGameCard.top(g, on: true, at: now), .live)
        XCTAssertEqual(AgendaGameCard.score(g), [21, 14])
        XCTAssertFalse(AgendaGameCard.faded(g, 0) || AgendaGameCard.faded(g, 1))
    }

    func testAQuietLiveScoreStaysButSaysNow() {
        let g = game(live: [21, 14], at: now.addingTimeInterval(-3600))
        XCTAssertEqual(AgendaGameCard.top(g, on: true, at: now), .now)
        XCTAssertEqual(AgendaGameCard.score(g), [21, 14])
    }

    func testFinalFadesTheLoser() {
        let g = game(final: [23, 33])
        XCTAssertEqual(AgendaGameCard.top(g, on: false, at: now), .final)
        XCTAssertEqual(AgendaGameCard.score(g), [23, 33])
        XCTAssertTrue(AgendaGameCard.faded(g, 0))
        XCTAssertFalse(AgendaGameCard.faded(g, 1))
    }

    func testATieFadesNeither() {
        let g = game(final: [2, 2])
        XCTAssertEqual(AgendaGameCard.top(g, on: false, at: now), .final)
        XCTAssertFalse(AgendaGameCard.faded(g, 0) || AgendaGameCard.faded(g, 1))
    }
}
