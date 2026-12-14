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

    /// Two sisters are both "S. Bauer" (team-pages 06): each is her own row, told apart by her number.
    func testTwoSistersWithOneShortNameAreTwoRows() {
        let one = TeamSeason.Player(uni: "2", name: "S. Bauer", pos: nil, stats: [:])
        let two = TeamSeason.Player(uni: "43", name: "S. Bauer", pos: nil, stats: [:])
        XCTAssertNotEqual(one.id, two.id)
    }

    // MARK: Meet results (team-pages 04)

    /// Sartell-St. Stephen girls swim as `team_season` answers it: scored in points (codebase-health-4 10), duals
    /// and meets in `meets`, `results` empty; a meet with no place yet among them.
    private let swim = Data("""
    {"activity": {"id": "a1", "name": "Swim & Dive - Girls"},
     "team": {"id": "t2", "slug": "sartell", "name": "Sartell", "short": "Sartell", "logo": null, "colors": ["#1A4EA2"]},
     "photos": [], "next": null, "results": [], "tabs": [], "players": [],
     "scoring": "points",
     "season": {"season": "2026-27", "wins": 10, "losses": 0, "ties": 0, "conf": null, "conf_wins": null,
                "conf_losses": null, "conf_ties": null, "points_for": null, "points_against": null, "source": "x"},
     "meets": [{"kind": "meet", "date": "2026-11-13", "name": "Section 6A Girls Swim Meet", "round": "Section",
                "place": null, "of": null, "score": null, "check": "none", "logo": null, "other": null},
               {"kind": "meet", "date": "2026-10-31", "name": "Central Lakes Conference Meet", "round": "Conference",
                "place": 1, "of": 11, "score": "563", "check": "wjon", "logo": null, "other": null},
               {"kind": "dual", "date": "2026-10-13", "opponent": "Willmar", "other": "Willmar", "logo": null,
                "home": null, "us": 110, "them": 64, "round": null, "team_id": "willmar"}]}
    """.utf8)

    func testMeetsReadAndAMeetWithNoPlaceStaysOff() throws {
        let s = try Supabase.decode(swim, as: TeamSeason.self)
        let lines = TeamSeasonWords.lines(s)
        XCTAssertEqual(lines.map(\.title), ["Central Lakes Conference", "Willmar"])
        XCTAssertEqual(lines[0].place, 1)
        XCTAssertEqual(TeamSeasonWords.lines(try season()).map(\.title), ["DePauw", "St. Scholastica"],
                       "a game sport's results become the same rows")
    }

    func testAMeetTeamsCardSaysItsDualsAndItsFurthestFinish() throws {
        let s = try Supabase.decode(swim, as: TeamSeason.self)
        let blocks = TeamSeasonWords.meetBlocks(s)
        XCTAssertEqual(blocks.map(\.0), ["10–0", "1st"])
        XCTAssertEqual(blocks.map(\.1), ["Duals", "Conference"])
        XCTAssertTrue(TeamSeasonWords.meetBlocks(try season()).isEmpty, "a game sport keeps Overall")
    }

    func testCrossCountryWithNoDualsShowsNoZeroAndTheStateBeatsTheConference() throws {
        let xc = Data("""
        {"activity": {"id": "a2", "name": "Cross Country (girls)"},
         "team": {"id": "t3", "slug": "rocori", "name": "ROCORI", "short": "ROCORI", "logo": null, "colors": null},
         "photos": [], "next": null, "results": [], "tabs": [], "players": [], "season": null, "scoring": "points",
         "meets": [{"kind": "meet", "date": "2026-11-07", "name": "State Meet", "round": "State", "place": 7,
                    "of": null, "score": null},
                   {"kind": "meet", "date": "2026-10-20", "name": "Central Lakes Conference", "round": "Conference",
                    "place": 3, "of": 8, "score": "78"}]}
        """.utf8)
        let s = try Supabase.decode(xc, as: TeamSeason.self)
        XCTAssertEqual(TeamSeasonWords.meetBlocks(s).map(\.0), ["7th"])
        XCTAssertEqual(TeamSeasonWords.meetBlocks(s).map(\.1), ["State"])
    }

    func testGymnasticsKeepsItsDecimalsAndItsBestScore() throws {
        let gym = Data("""
        {"activity": {"id": "a3", "name": "Floor Routines"}, "scoring": "score",
         "team": {"id": "t4", "slug": "sauk-rapids-rice", "name": "Sauk Rapids-Rice", "short": "Sauk Rapids-Rice",
                  "logo": null, "colors": null},
         "photos": [], "next": null, "results": [], "tabs": [], "players": [],
         "season": {"season": "2026-27", "wins": 1, "losses": 0, "ties": 0, "conf": null, "conf_wins": null,
                    "conf_losses": null, "conf_ties": null, "points_for": null, "points_against": null, "source": "x"},
         "meets": [{"kind": "dual", "date": "2026-12-04", "opponent": "Willmar", "other": "Willmar", "logo": null,
                    "home": null, "us": 134.63, "them": 134, "round": null}]}
        """.utf8)
        let s = try Supabase.decode(gym, as: TeamSeason.self)
        let line = try XCTUnwrap(TeamSeasonWords.lines(s).first)
        XCTAssertEqual(line.mark, "W")
        XCTAssertEqual(TeamSeasonWords.score(line.us!), "134.63")
        XCTAssertEqual(TeamSeasonWords.score(line.them!), "134")
        XCTAssertEqual(TeamSeasonWords.meetBlocks(s).map(\.0), ["1–0", "134.63"])
        XCTAssertEqual(TeamSeasonWords.meetBlocks(s).map(\.1), ["Duals", "Best score"])
    }

    func testTheGenderComesFirstInATeamsName() {
        XCTAssertEqual(TeamSeasonWords.sportName("Swim & Dive - Girls"), "Girls Swim & Dive")
        XCTAssertEqual(TeamSeasonWords.sportName("Gymnastics"), "Gymnastics")
        XCTAssertEqual(TeamSeasonWords.sportName("Girls Cross Country"), "Girls Cross Country")
    }

    func testPlacesReadAsSpoken() {
        XCTAssertEqual([1, 2, 3, 4, 11, 12, 13, 21, 22].map(TeamSeasonWords.ordinal),
                       ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd"])
    }

    func testAMeetRowSaysItsPlaceWholeToVoiceOver() throws {
        let s = try Supabase.decode(swim, as: TeamSeason.self)
        let line = TeamSeasonWords.lines(s)[0]
        XCTAssertEqual(TeamSeasonWords.result(line, scoring: s.scoring), "1st of 11 teams, 563 points")
        XCTAssertEqual(TeamSeasonWords.points(line, scoring: s.scoring), "563 pts")
        XCTAssertEqual(TeamSeasonWords.points(line, scoring: "strokes"), "563")
        XCTAssertEqual(TeamSeasonWords.result(line, scoring: "score"), "1st of 11 teams, score 563")
    }

    /// Meet or game is the season's scoring alone (codebase-health-4 10), never the sport's name: a meet team before
    /// its first meet still says Next meet, and a football team says Next game.
    func testMeetOrGameIsTheSeasonsScoring() throws {
        XCTAssertTrue(TeamSeasonWords.isMeetSport(try Supabase.decode(swim, as: TeamSeason.self)))
        XCTAssertFalse(TeamSeasonWords.isMeetSport(try season()))
        let firstMeet = Data("""
        {"activity": {"id": "a4", "name": "Football"}, "scoring": "points",
         "team": {"id": "t5", "slug": "sartell", "name": "Sartell", "short": "Sartell", "logo": null, "colors": null},
         "photos": [], "next": null, "results": [], "tabs": [], "players": [], "season": null, "meets": []}
        """.utf8)
        XCTAssertTrue(TeamSeasonWords.isMeetSport(try Supabase.decode(firstMeet, as: TeamSeason.self)))
    }
}
