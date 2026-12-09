//
//  TeamSeasonTests.swift
//  BlockPartyTests — a team's page (`TeamSeason`, BP app team-pages 01): `team_season`'s answer read as the server
//  sends it, the record card's words, the stat table's order, and the Leaders card picking each tab's top player.
//

import XCTest
@testable import BlockParty

final class TeamSeasonTests: XCTestCase {

    /// Saint John's football as `team_season` answered it on 2026-12-08, cut to two players and two games.
    private let answer = Data("""
    {"activity": {"id": "a41f8f07-7ce9-4f49-b7ff-9844f1cb4248", "name": "Football"},
     "team": {"id": "t1", "slug": "saint-johns", "name": "Saint John's University", "short": "Saint John's",
              "logo": null, "colors": ["#BC0E33", "#02A2E2"]},
     "photos": [{"url": "https://x/action.webp", "credit": null}],
     "season": {"season": "2026", "wins": 12, "losses": 0, "ties": 0, "conf": "MIAC", "conf_wins": 9,
                "conf_losses": 0, "conf_ties": 0, "points_for": 588, "points_against": 113, "source": "x"},
     "next": null,
     "results": [{"date": "2026-12-05", "other": "DePauw", "logo": null, "home": true, "us": 45, "them": 14,
                  "round": "NCAA Third Round"},
                 {"date": "2026-11-07", "other": "St. Scholastica", "logo": null, "home": false, "us": 56, "them": 6,
                  "round": null}],
     "tabs": [{"name": "Passing", "cols": ["GP", "YDS", "TD"], "sort": "YDS",
               "leaders": [{"col": "YDS", "label": "Passing", "unit": "yds", "also": "TD"}]},
              {"name": "Defense", "cols": ["GP", "TOT"], "sort": "TOT",
               "leaders": [{"col": "TOT", "label": "Tackles", "unit": "tackles", "also": null}]}],
     "players": [{"uni": "12", "name": "Reece Dawson", "pos": null, "stats": {"Passing": {"GP": "8", "YDS": "436", "TD": "5"}}},
                 {"uni": "1", "name": "Trey Feeney", "pos": null,
                  "stats": {"Passing": {"GP": "12", "YDS": "4972", "TD": "58"}, "Defense": {"GP": "12", "TOT": "1.0"}}},
                 {"uni": "23", "name": "Aiden McMahon", "pos": null, "stats": {"Defense": {"GP": "9", "TOT": "71.0"}}}]}
    """.utf8)

    private func season() throws -> TeamSeason { try Supabase.decode(answer, as: TeamSeason.self) }

    /// A college's team keeps Follow; a high school's or younger gets the star (BP app team-pages 07).
    func testACollegeIsToldByItsSlug() throws {
        XCTAssertEqual(try season().team.slug, "saint-johns")
        XCTAssertTrue(TeamSeasonPage.colleges.contains("saint-johns"))
        XCTAssertFalse(TeamSeasonPage.colleges.contains("cathedral"))
    }

    func testTheAnswerReadsAsTheServerSendsIt() throws {
        let s = try season()
        XCTAssertEqual(s.season?.confWins, 9)
        XCTAssertEqual(s.results.map(\.mark), ["W", "W"])
        XCTAssertEqual(s.players.count, 3)
        XCTAssertEqual(s.players[1].stats["Passing"]?["YDS"], "4972")
    }

    func testTheRecordCardSaysOverallTheConferenceAndTheAverageScore() throws {
        let s = try season()
        let blocks = TeamSeasonWords.blocks(s.season!, games: 12)
        XCTAssertEqual(blocks.map(\.0), ["12–0", "9–0", "49–9"])
        XCTAssertEqual(blocks.map(\.1), ["Overall", "MIAC", "Avg. score"])
        XCTAssertEqual(TeamSeasonWords.record(5, 3, 3), "5–3–3")
    }

    func testTheLeadersAreEachTabsTopPlayerWithTheirSecondNumber() throws {
        let leaders = TeamSeasonWords.leaders(try season())
        XCTAssertEqual(leaders.map(\.name), ["Trey Feeney", "Aiden McMahon"])
        XCTAssertEqual(leaders[0].value, "4,972")
        XCTAssertEqual(leaders[0].unit, "yds · 58 TD")
        XCTAssertEqual(leaders[1].uni, "23")
    }

    /// A second number of 0 says nothing ("55 hits · 0 HR"), so the leader line leaves it out.
    func testALeadersSecondNumberOfZeroIsLeftOut() throws {
        let zero = Data(String(decoding: answer, as: UTF8.self)
            .replacingOccurrences(of: #""YDS": "4972", "TD": "58""#, with: #""YDS": "4972", "TD": "0""#).utf8)
        let leaders = TeamSeasonWords.leaders(try Supabase.decode(zero, as: TeamSeason.self))
        XCTAssertEqual(leaders[0].unit, "yds")
    }

    func testATableSortsByItsColumnAndKeepsOnlyPlayersWithALineInIt() throws {
        let s = try season()
        XCTAssertEqual(TeamSeasonWords.ranked(s.players, tab: "Passing", by: "TD").map(\.name), ["Trey Feeney", "Reece Dawson"])
        XCTAssertEqual(TeamSeasonWords.ranked(s.players, tab: "Defense", by: "TOT").map(\.name), ["Aiden McMahon", "Trey Feeney"])
        XCTAssertEqual(TeamSeasonWords.number(".352"), 0.352)
        XCTAssertEqual(TeamSeasonWords.number("+3"), 3)
        XCTAssertNil(TeamSeasonWords.number("-"))
    }
}
