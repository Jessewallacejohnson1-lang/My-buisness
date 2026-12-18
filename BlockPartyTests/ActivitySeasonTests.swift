//
//  ActivitySeasonTests.swift
//  BlockPartyTests — what an activity's page says with nothing coming (BP app school-feed 03): its season from the
//  MSHSL calendar, "Off season" with when it comes back, "Starts Mon, Apr 5" with Sign up, and the school year it reads.
//

import XCTest
@testable import BlockParty

@MainActor
final class ActivitySeasonTests: XCTestCase {
    /// Friday 2026-12-18, 3 PM in St. Joseph: winter.
    private let december = Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 15))!

    private func row(_ season: String, starts: String? = nil, by: String? = nil,
                     url: String? = nil) -> ActivitySeason {
        ActivitySeason(season: season, starts: starts, signupBy: by, signupUrl: url)
    }

    func testSeasonsFollowTheMSHSLCalendar() {
        XCTAssertEqual(LocalSports.season(of: "Girls Tennis 7-12"), .fall)
        XCTAssertEqual(LocalSports.season(of: "Boys Tennis 7-12"), .spring)
        XCTAssertEqual(LocalSports.season(of: "Swim & Dive - Girls"), .fall)
        XCTAssertEqual(LocalSports.season(of: "Boys Swimming 7-12"), .winter)
        XCTAssertEqual(LocalSports.season(of: "Boys Volleyball 7-12"), .spring)
        XCTAssertEqual(LocalSports.season(of: "Volleyball 6-8 (girls)"), .fall)
        XCTAssertEqual(LocalSports.season(of: "Dance Team-Competitive 7-12"), .winter)
        XCTAssertEqual(LocalSports.season(of: "Baseball 6-8"), .spring)
        XCTAssertNil(LocalSports.season(of: "VEX Robotics"))
    }

    func testASportOutOfSeasonSaysWhenItComesBack() {
        let quiet = ActivityQuiet.make(name: "Baseball 6-8", sport: true, row: nil, now: december)
        XCTAssertEqual(quiet, ActivityQuiet(small: "Off season", big: "Check back in the spring"))
        XCTAssertEqual(ActivityQuiet.make(name: "Football 7-8", sport: true, row: nil, now: december).big,
                       "Check back in the fall")
    }

    func testInItsSeasonOrWithNoSeasonItKeepsItsPlainWords() {
        XCTAssertEqual(ActivityQuiet.make(name: "Wrestling 7-12", sport: true, row: nil, now: december), ActivityQuiet())
        XCTAssertEqual(ActivityQuiet.make(name: "PTO", sport: false, row: nil, now: december), ActivityQuiet())
        // A club's name is never read for a sport's season.
        XCTAssertEqual(ActivityQuiet.make(name: "Golf Club", sport: false, row: nil, now: december), ActivityQuiet())
        // "All year" is never out of season, and wins over the sport's.
        XCTAssertEqual(ActivityQuiet.make(name: "Baseball", sport: true, row: row("all year"), now: december),
                       ActivityQuiet())
    }

    func testARowsSeasonWinsOverTheSports() {
        let quiet = ActivityQuiet.make(name: "Middle School Swimming (boys and girls)", sport: true,
                                       row: row("spring"), now: december)
        XCTAssertEqual(quiet.big, "Check back in the spring")
        XCTAssertEqual(ActivityQuiet.make(name: "Spelling Bee", sport: false, row: row("fall"), now: december).big,
                       "Check back in the fall")
    }

    func testAStartDateAheadSaysItWithSignUpWhileItsOpen() {
        let url = "https://example.org/register"
        let quiet = ActivityQuiet.make(name: "Baseball 6-8", sport: true, row: row("spring", starts: "2027-04-05", url: url),
                                       now: december)
        XCTAssertEqual(quiet, ActivityQuiet(small: "Off season", big: "Starts Mon, Apr 5", signUp: URL(string: url)))
        // Sign up hides once its last day has passed; today still counts.
        XCTAssertNil(ActivityQuiet.make(name: "Baseball", sport: true,
                                        row: row("spring", starts: "2027-04-05", by: "2026-12-17", url: url),
                                        now: december).signUp)
        XCTAssertNotNil(ActivityQuiet.make(name: "Baseball", sport: true,
                                           row: row("spring", starts: "2027-04-05", by: "2026-12-18", url: url),
                                           now: december).signUp)
        // In its season, no "Off season" over the date.
        XCTAssertEqual(ActivityQuiet.make(name: "Boys Basketball", sport: true, row: row("winter", starts: "2027-01-04"),
                                          now: december), ActivityQuiet(big: "Starts Mon, Jan 4"))
        // A start already past says nothing of it.
        XCTAssertEqual(ActivityQuiet.make(name: "Wrestling", sport: true, row: row("winter", starts: "2026-11-23"),
                                          now: december), ActivityQuiet())
    }

    func testTheSchoolYearTurnsOnJulyFirst() {
        XCTAssertEqual(ActivityQuiet.schoolYear(december), "2026-27")
        let june30 = Town.gregorian.date(from: DateComponents(year: 2027, month: 6, day: 30, hour: 12))!
        let july1 = Town.gregorian.date(from: DateComponents(year: 2027, month: 7, day: 1, hour: 12))!
        XCTAssertEqual(ActivityQuiet.schoolYear(june30), "2026-27")
        XCTAssertEqual(ActivityQuiet.schoolYear(july1), "2027-28")
    }
}
