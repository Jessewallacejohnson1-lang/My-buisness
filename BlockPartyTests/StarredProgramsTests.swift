//
//  StarredProgramsTests.swift
//  BlockPartyTests — the Friends tab's starred programs and Find Groups! (BP app friends 18): which tabs the row has,
//  what a program's card says, and what typing finds.
//

import XCTest
@testable import BlockParty

@MainActor
final class StarredProgramsTests: XCTestCase {

    private static func season(_ activity: String, short: String = "Saint John's",
                               slug: String = "saint-johns") throws -> TeamSeason {
        let json = """
        {"activity": {"id": "a1", "name": "\(activity)"},
         "team": {"id": "t1", "slug": "\(slug)", "name": "Saint John's University", "short": "\(short)",
                  "logo": null, "colors": ["#C20430"]},
         "photos": [], "season": null, "next": null, "results": [], "meets": null, "tabs": [], "players": []}
        """
        return try JSONDecoder().decode(TeamSeason.self, from: Data(json.utf8))
    }

    private static func program(_ activity: String, short: String = "Saint John's", slug: String = "saint-johns",
                                kind: String = "sport", games: [DailyEvent]? = nil) throws -> StarredProgram {
        StarredProgram(id: "a1", season: try season(activity, short: short, slug: slug), kind: kind, games: games)
    }

    private static func final(_ event: DailyEvent) throws -> DailyEvent {
        var event = event
        event.item.game = try JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Basketball", "teams": [{"name": "Saint John's"}, {"name": "Bethel"}], "final": [72, 65]}
            """.utf8))
        return event
    }

    // MARK: Tabs

    func testTheRowHasATabForEachOfUpToThreeStarredProgramsAfterGoingChatsElseOneStarred() {
        // Community first, Going chats last while you're Going (friends 30).
        let five: [FriendsPill] = [.community, .chats, .friends, .groups, .going]
        XCTAssertEqual(FriendsPill.tabs(starred: [], going: true), five, "none starred: no tab")
        XCTAssertEqual(FriendsPill.tabs(starred: ["a", "b", "c"], going: true),
                       five + [.program("a"), .program("b"), .program("c")])
        XCTAssertEqual(FriendsPill.tabs(starred: ["a", "b", "c", "d"], going: true), five + [.starred])
    }

    // MARK: A program's card

    func testAProgramIsNamedAsTheTicketSaysAndFoundByNameSchoolOrSport() throws {
        let program = try Self.program("Swim & Dive - Girls", short: "Cathedral", slug: "cathedral")
        XCTAssertEqual(program.name, "Cathedral Girls Swim & Dive")
        XCTAssertEqual(program.label, "Girls Swim & Dive")
        XCTAssertTrue(program.matches("cathedral"))
        XCTAssertTrue(program.matches("swim"))
        XCTAssertFalse(program.matches("hockey"))
        let college = try Self.program("Football")
        XCTAssertEqual(college.name, "SJU Football", "the ticket's words: a college by its letters")
        XCTAssertTrue(college.matches("saint john"), "still found by the school's name")
    }

    func testGamesRunByTheirRealStartComingFirstThenNewestFinal() throws {
        let morning = Town.gregorian.startOfDay(for: Date()).addingTimeInterval(6 * 3600)
        let samples = DailyEvent.suggestionSamples(on: morning)
        var eleven = samples[0], one = samples[1], old = try Self.final(samples[2]), older = try Self.final(samples[3])
        eleven.starts = morning.addingTimeInterval(5 * 3600)
        one.starts = morning.addingTimeInterval(7 * 3600)
        old.starts = morning.addingTimeInterval(-86_400)
        older.starts = morning.addingTimeInterval(-3 * 86_400)
        let ordered = StarredProgram.ordered([older, one, old, eleven])
        XCTAssertEqual(ordered.map(\.starts), [eleven, one, old, older].map(\.starts))
    }

    func testACardSaysTheNextGameAndWhereAndNothingOnceOnlyFinalsAreLeft() throws {
        let morning = Town.gregorian.startOfDay(for: Date()).addingTimeInterval(6 * 3600)
        let samples = DailyEvent.suggestionSamples(on: morning)
        var later = samples[5]
        later.starts = later.starts.addingTimeInterval(3 * 86_400)
        later.ends = later.starts.addingTimeInterval(7200)
        later.item.eventDate = Town.day(later.starts)

        XCTAssertEqual(try Self.program("Basketball").lines(now: morning), [], "nothing until its games are read")
        XCTAssertEqual(try Self.program("Basketball", games: []).lines(now: morning), [], "no games: no line")
        let today = try XCTUnwrap(EventWhen.short(date: samples[5].item.eventDate, time: samples[5].item.startTime,
                                                  now: morning))
        XCTAssertTrue(today.hasPrefix("Today") || today.hasPrefix("Tonight"))
        XCTAssertEqual(try Self.program("Basketball", games: [samples[5], later]).lines(now: morning),
                       ["Plays " + today.prefix(1).lowercased() + today.dropFirst(), samples[5].item.location!],
                       "the soonest game not over, its verb before a lowercase today")
        XCTAssertEqual(try Self.program("Basketball", games: [Self.final(samples[5])]).lines(now: morning), [],
                       "only finals: no line, its finals say the season is over")
        XCTAssertEqual(try Self.program("Chamber Choir", kind: "arts", games: [samples[5]]).lines(now: morning), [],
                       "a choir has no games")

        let evening = samples[5].ends.addingTimeInterval(60)
        let played = try Self.program("Basketball", games: [samples[5], try Self.final(samples[4]), later])
        XCTAssertEqual(played.shownGames(now: evening)?.map(\.id), [samples[4].id, later.id],
                       "a past game with no score shows neither as coming nor as a final")
    }

    // MARK: Find Groups!

    func testFindGroupsShowsTheStarredProgramsThatMatchThenGroupsByNameOrKind() throws {
        let groups = [TownGroup(id: "run", name: "St. Joe Run Club", kind: "Running"),
                      TownGroup(id: "lions", name: "St. Joseph Lions Club", kind: "Service club")]
        let programs = [try Self.program("Basketball"), try Self.program("Hockey")]

        let all = GroupCardsList.found("  ", groups: groups, programs: programs)
        XCTAssertEqual(all.groups.map(\.id), ["run", "lions"], "nothing typed: every Group")
        XCTAssertTrue(all.programs.isEmpty, "and no programs")

        XCTAssertEqual(GroupCardsList.found("service", groups: groups, programs: programs).groups.map(\.id), ["lions"])
        let hockey = GroupCardsList.found("hock", groups: groups, programs: programs)
        XCTAssertEqual(hockey.programs.map(\.label), ["Hockey"])
        XCTAssertTrue(hockey.groups.isEmpty)
        let club = GroupCardsList.found("CLUB", groups: groups, programs: programs)
        XCTAssertEqual(club.groups.count, 2, "case aside")
    }
}
