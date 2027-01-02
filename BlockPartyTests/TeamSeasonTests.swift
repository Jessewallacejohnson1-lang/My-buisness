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

    /// Avg. score is gone (team-pages 10, Jesse's pick 2): Last 4 sits beside Overall and the conference.
    func testTheRecordCardSaysOverallAndTheConference() throws {
        let s = try season()
        let blocks = TeamSeasonWords.blocks(s.season!)
        XCTAssertEqual(blocks.map(\.0), ["12–0", "9–0"])
        XCTAssertEqual(blocks.map(\.1), ["Overall", "MIAC"])
        XCTAssertEqual(TeamSeasonWords.record(5, 3, 3), "5–3–3")
    }

    // MARK: The schedule (team-pages 10)

    /// ROCORI Boys Basketball's schedule as `team_season` sends it, cut down: two finals, one past game with no
    /// score, today's game, two on Dec 30, one in January, a row from the source with no Event, and one bad row.
    private let rocori = Data("""
    {"activity": {"id": "622fbb7d", "name": "Basketball - Boys"},
     "team": {"id": "t", "slug": "rocori", "name": "ROCORI", "short": "ROCORI", "logo": null, "colors": ["#E2462C"]},
     "photos": [], "season": {"season": "2026-27", "wins": 3, "losses": 1, "ties": 0, "conf": null, "conf_wins": null,
                             "conf_losses": null, "conf_ties": null, "points_for": 239, "points_against": 240},
     "next": null, "results": [], "tabs": [], "players": [],
     "schedule": [
      {"id": "e1", "date": "2026-12-08", "time": "7:15 PM", "home": false, "other": {"name": "Bemidji", "logo": null}, "us": 68, "them": 57},
      {"id": "e2", "date": "2026-12-11", "time": "7:15 PM", "home": false, "other": {"name": "Apollo", "logo": null}, "us": 59, "them": 78},
      {"id": null, "date": "2026-12-12", "time": null, "home": null, "other": {"name": "Orono", "logo": null}, "us": 60, "them": 60},
      {"id": "e3", "date": "2026-12-15", "time": "7:15 PM", "home": true, "other": {"name": "Cathedral", "logo": null}, "us": null, "them": null},
      {"id": "e4", "date": "2026-12-19", "time": "2 PM", "home": false, "other": {"name": "St. Francis", "logo": null}, "us": null, "them": null},
      {"id": "e5", "date": "2026-12-30", "time": "12:45 PM", "home": true, "other": {"name": "Spring Lake Park", "logo": null}, "us": null, "them": null},
      {"id": "e6", "date": "2026-12-30", "time": "4:45 PM", "home": true, "other": {"name": "North Branch", "logo": null}, "us": null, "them": null},
      {"id": "e7", "date": "2027-01-05", "time": "7:15 PM", "home": true, "other": {"name": "Hutchinson", "logo": null}, "us": null, "them": null},
      {"id": "bad", "date": "2027-01-08", "other": null}
     ]}
    """.utf8)

    /// Dec 19, 2026, 2 PM on the Town's clock.
    private let dec19 = DateHelpers.townDay("2026-12-19")!.addingTimeInterval(14 * 3600)

    func testTheScheduleReadsEveryGoodRowAndABadOneNeverBlanksThePage() throws {
        let s = try Supabase.decode(rocori, as: TeamSeason.self)
        let games = TeamSeasonWords.games(s)
        XCTAssertEqual(games.count, 8)
        XCTAssertEqual(games.map(\.id).first, "e1")
        XCTAssertNil(games[2].id)
        XCTAssertEqual(games.map(\.mark), ["W", "L", "T", nil, nil, nil, nil, nil])
    }

    func testTheScheduleIsCutByMonth() throws {
        let months = TeamSeasonWords.months(TeamSeasonWords.games(try Supabase.decode(rocori, as: TeamSeason.self)))
        XCTAssertEqual(months.map(\.month), ["December", "January"])
        XCTAssertEqual(months.map(\.games.count), [7, 1])
    }

    func testARowSaysTheScoreNoScoreOrItsTime() throws {
        let games = TeamSeasonWords.games(try Supabase.decode(rocori, as: TeamSeason.self))
        XCTAssertEqual(games.map { TeamSeasonWords.trailing($0, now: dec19) },
                       ["68–57", "59–78", "60–60", "No score", "2 PM", "12:45 PM", "4:45 PM", "7:15 PM"])
        XCTAssertEqual(TeamSeasonWords.days("2026-12-19", now: dec19), 0)
        XCTAssertEqual(TeamSeasonWords.disc("2026-12-19").day, "19")
        XCTAssertEqual(TeamSeasonWords.disc("2026-12-19").weekday, "SAT")
    }

    /// Last 4 is the newest four finals, oldest at the left; a tie is its own T (Jesse, 2026-12-19).
    func testLastFourIsTheNewestFourFinalsOldestFirst() {
        func game(_ us: Double?, _ them: Double?) -> TeamSeason.Game {
            .init(id: nil, date: "2026-12-01", time: nil, home: nil, other: .init(name: "X", logo: nil), us: us, them: them)
        }
        let games = [game(50, 40), game(63, 57), game(49, 48), game(60, 60), game(59, 78), game(nil, nil)]
        XCTAssertEqual(TeamSeasonWords.lastFour(games), ["W", "W", "T", "L"])
        XCTAssertEqual(TeamSeasonWords.lastFour([game(1, 2)]), ["L"])
    }

    /// A server before team-pages 10 sends no schedule: the results, oldest first, then the next game.
    func testAnOlderServersResultsAndNextGameMakeTheSchedule() throws {
        let games = TeamSeasonWords.games(try season())
        XCTAssertEqual(games.map(\.title), ["St. Scholastica", "DePauw"])
        XCTAssertEqual(games.map(\.mark), ["W", "W"])
    }

    func testTheLeadersAreEachTabsTopPlayerWithTheirSecondNumber() throws {
        let leaders = TeamSeasonWords.leaders(try season())
        XCTAssertEqual(leaders.map(\.name), ["Trey Feeney", "Aiden McMahon"])
        XCTAssertEqual(leaders[0].value, "4,972")
        XCTAssertEqual(leaders[0].unit, "yds · 58 TD")
        XCTAssertEqual(leaders[1].uni, "23")
    }

    // MARK: The team before a coach enters stats (team-pages 16)

    private func team(_ sport: String, _ players: [(String?, String, String?)], stats: [String: [String: String]] = [:])
        throws -> TeamSeason {
        let rows: [[String: Any]] = players.map { uni, name, pos in
            ["uni": uni ?? NSNull() as Any, "name": name, "pos": pos ?? NSNull() as Any, "stats": stats]
        }
        var all = try XCTUnwrap(JSONSerialization.jsonObject(with: rocori) as? [String: Any])
        all["activity"] = ["id": "a", "name": sport]
        all["players"] = rows
        all["tabs"] = [["name": "Players", "cols": ["PTS"], "sort": "PTS", "leaders": []] as [String: Any]]
        return try Supabase.decode(JSONSerialization.data(withJSONObject: all), as: TeamSeason.self)
    }

    private func words(_ s: TeamSeason) -> [String] {
        TeamSeasonWords.squad(s).map { "\($0.heading ?? "-"): " + $0.players.map { $0.uni ?? "?" }.joined(separator: " ") }
    }

    func testTheTeamIsListedByPositionThenByNumber() throws {
        let s = try team("Basketball - Boys", [("12", "C. Nystrom", "G"), ("3", "M. Okafor", "PG/SG"), ("44", "G. Vanderhoof", "C"),
                                              ("11", "N. Ekstrand", "SF"), ("5", "J. Halvorsen", "g"), (nil, "A. Lund", "G")])
        XCTAssertEqual(words(s), ["Guards: 3 5 12 ?", "Forward: 11", "Center: 44"])
    }

    /// "G" is a guard, a goalie or a goalkeeper, and "D" the Defense or Defenders: the sport says which.
    func testALetterIsReadByItsSport() throws {
        let line: [(String?, String, String?)] = [("1", "A. A", "G"), ("2", "B. B", "D"), ("3", "C. C", "D"), ("4", "D. D", "F")]
        XCTAssertEqual(words(try team("Hockey - Girls", line)), ["Forward: 4", "Defense: 2 3", "Goalie: 1"])
        XCTAssertEqual(words(try team("Soccer (boys)", line)), ["Goalkeeper: 1", "Defenders: 2 3", "Forward: 4"])
        XCTAssertEqual(words(try team("Football", [("7", "A. A", "WR/DB"), ("50", "B. B", "OL/DL"), ("51", "C. C", "OL")])),
                       ["Receiver: 7", "Offensive line: 50 51"])
        XCTAssertEqual(words(try team("Volleyball (girls)", [("2", "A. A", "S"), ("9", "B. B", "MH"), ("4", "C. C", "MH")])),
                       ["Middle hitters: 4 9", "Setter: 2"])
    }

    func testAPositionTheAppDoesNotKnowComesLastAndATeamOfThemHasNoHeading() throws {
        XCTAssertEqual(words(try team("Girls Hockey", [("1", "A. A", nil), ("2", "B. B", "XX"), ("3", "C. C", "F")])),
                       ["Forward: 3", "Players: 1 2"])
        XCTAssertEqual(words(try team("Girls Hockey", [("2", "B. B", nil), ("1", "A. A", nil)])), ["-: 1 2"])
    }

    /// One player's line brings the stats table back; a player with none stays out of it.
    func testTheListGivesWayToTheStatsTable() throws {
        XCTAssertFalse(TeamSeasonWords.hasStats(try team("Football", [("1", "A. A", "QB")])))
        XCTAssertTrue(TeamSeasonWords.hasStats(try team("Football", [("1", "A. A", "QB")], stats: ["Players": ["PTS": "4"]])))
        XCTAssertTrue(TeamSeasonWords.hasStats(try season()))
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

    /// A server before team-pages 11 sends a meet sport no schedule: its meets make the Schedule, oldest first, a
    /// meet with no place among them.
    func testAnOlderServersMeetsMakeTheSchedule() throws {
        let s = try Supabase.decode(swim, as: TeamSeason.self)
        let games = TeamSeasonWords.games(s)
        XCTAssertEqual(games.map(\.title), ["Willmar", "Central Lakes Conference", "Section 6A"])
        XCTAssertEqual(games.map(\.mark), ["W", nil, nil])
        XCTAssertEqual(games[1].place, 1)
        XCTAssertEqual(TeamSeasonWords.trailing(games[2], now: dec19), "No result")
        XCTAssertEqual(TeamSeasonWords.small(games[0], scoring: s.scoring), "Dual")
        XCTAssertEqual(TeamSeasonWords.small(games[1], scoring: s.scoring), "563 pts")
        XCTAssertNil(TeamSeasonWords.small(TeamSeasonWords.games(try season())[0], scoring: nil), "a game has no small line")
        let tenOnly = Data(String(decoding: swim, as: UTF8.self).replacingOccurrences(of: #""scoring": "points","#, with:
            #""scoring": "points", "schedule": [{"id": "e1", "date": "2026-10-20", "time": "6 PM", "home": false, "other": {"name": "Apollo", "logo": null}, "us": null, "them": null}],"#).utf8)
        XCTAssertEqual(TeamSeasonWords.games(try Supabase.decode(tenOnly, as: TeamSeason.self)).count, 3,
                       "ticket 10's schedule for a meet sport (games only) gives way to its meets")
    }

    // MARK: Meet sports' Schedule (team-pages 11)

    /// ROCORI Girls Nordic as the new `team_season` answers it: a meet with no place, a two-day meet, meets to come, one
    /// with its Event, and a dual.
    private let nordic = Data("""
    {"activity": {"id": "a5", "name": "Nordic Ski Racing - Girls"}, "scoring": "points",
     "team": {"id": "t6", "slug": "rocori", "name": "ROCORI", "short": "ROCORI", "logo": null, "colors": null},
     "photos": [], "next": null, "results": [], "tabs": [], "players": [], "season": null, "meets": [],
     "schedule": [
      {"id": null, "date": "2026-12-03", "time": "9 AM", "kind": "meet", "name": "Detroit Mountain Invite",
       "round": null, "place": null, "of": null, "score": null},
      {"id": null, "date": "2026-12-11", "end": "2026-12-12", "time": "10 AM", "kind": "meet",
       "name": "Section 8 Meet", "round": "Section", "place": 11, "of": 40, "score": "79"},
      {"id": null, "date": "2026-12-15", "time": null, "home": true, "kind": "dual",
       "other": {"name": "Tech", "logo": null}, "us": 134.63, "them": 134},
      {"id": null, "date": "2026-12-19", "end": "2026-12-20", "time": "9 AM", "kind": "meet", "name": "Holiday Relays",
       "round": null, "place": null, "of": null, "score": null},
      {"id": "e9", "date": "2027-01-16", "time": "11 AM", "kind": "meet", "name": "Bemidji Nordic Invite",
       "round": null, "place": null, "of": null, "score": null, "card": null}
     ]}
    """.utf8)

    func testAMeetRowSaysItsPlaceNoResultOrItsTime() throws {
        let games = TeamSeasonWords.games(try Supabase.decode(nordic, as: TeamSeason.self))
        XCTAssertEqual(games.count, 5, "a meet has no other team and still reads")
        XCTAssertEqual(games.map(\.isMeet), [true, true, false, true, true])
        XCTAssertEqual(TeamSeasonWords.trailing(games[0], now: dec19), "No result")
        XCTAssertEqual(TeamSeasonWords.trailing(games[2], now: dec19), "134.63–134", "a dual keeps its decimals")
        XCTAssertEqual(games[2].mark, "W")
        XCTAssertEqual(TeamSeasonWords.trailing(games[3], now: dec19), "9 AM", "under way: its second day is to come")
        XCTAssertEqual(TeamSeasonWords.trailing(games[4], now: dec19), "11 AM")
        XCTAssertEqual(games[1].title, "Section 8", "the league's trailing Meet goes")
        func title(_ name: String) -> String {
            TeamSeason.Game(id: nil, date: "2026-11-20", time: nil, home: nil, kind: "meet", name: name).title
        }
        XCTAssertEqual(["MSHSL State Swim & Dive Meet", "Section 6A Girls Swim Meet", "1st Annual Carl Shuldes Invitational",
                        "True Team Sections", "Meet"].map(title),
                       ["State", "Section 6A", "Carl Shuldes Invitational", "True Team Sections", "Meet"])
        XCTAssertEqual(TeamSeasonWords.points(games[1].with(score: "1283"), scoring: "points"), "1,283 pts")
        XCTAssertNil(games[1].mark, "a meet has a place, never a W or an L")
    }

    func testATwoDayMeetIsOneRowWithBothDays() throws {
        let games = TeamSeasonWords.games(try Supabase.decode(nordic, as: TeamSeason.self))
        let disc = TeamSeasonWords.disc(games[1].date, end: games[1].end)
        XCTAssertEqual(disc.day, "11–12")
        XCTAssertEqual(disc.weekday, "FRI")
        XCTAssertEqual(TeamSeasonWords.disc(games[0].date, end: games[0].end).day, "3")
    }

    func testTheNextMeetIsTheFirstStillToComeWithNoResult() throws {
        let games = TeamSeasonWords.games(try Supabase.decode(nordic, as: TeamSeason.self))
        XCTAssertEqual(TeamSeasonWords.nextMeet(games, now: dec19)?.name, "Holiday Relays", "its first day is today")
        let dec21 = dec19.addingTimeInterval(2 * 86_400)
        XCTAssertEqual(TeamSeasonWords.nextMeet(games, now: dec21)?.name, "Bemidji Nordic Invite")
        XCTAssertNil(TeamSeasonWords.nextMeet(Array(games.prefix(3)), now: dec19), "a season over has none")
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
        let line = try XCTUnwrap(TeamSeasonWords.games(s).first)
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
        let line = TeamSeasonWords.games(s)[1]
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

private extension TeamSeason.Game {
    func with(score: String) -> Self { var g = self; g.score = score; return g }
}
