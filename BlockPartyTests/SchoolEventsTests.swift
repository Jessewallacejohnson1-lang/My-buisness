//
//  SchoolEventsTests.swift
//  BlockPartyTests — a school's page as a feed (BP app school-feed 02): its chips, which game gets the big card, the
//  words each small card says, and the top folding as it scrolls.
//

import XCTest
@testable import BlockParty

@MainActor
final class SchoolEventsTests: XCTestCase {
    /// Wednesday 2026-11-11, 3 PM in St. Joseph.
    private let now = Town.gregorian.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 15))!

    /// A card as `school_feed` sends it: an Event, a game when `final` or `game` is given, and its activity.
    private func card(_ id: String, _ date: String, activity: String? = "bb", game: Bool = false,
                      final: [Int]? = nil) throws -> SchoolFeed.Card {
        var json: [String: Any] = ["id": id, "title": "Event \(id)", "event_date": date, "start_time": "4 PM",
                                   "going_count": 0, "created_at": "2026-11-01T00:00:00Z"]
        if game || final != nil {
            var game: [String: Any] = ["sport": "Boys Basketball",
                                       "teams": [["name": "Kennedy", "short": "Kennedy"], ["name": "North", "short": "North"]]]
            if let final { game["final"] = final }
            json["game"] = game
        }
        let event = try Supabase.decode(JSONSerialization.data(withJSONObject: json), as: UpcomingEvent.self)
        return SchoolFeed.Card(id: event.id, activity: activity, day: event.eventDate, event: event)
    }

    /// One chip per activity from today on, in the feed's order: yesterday's final on top gives none.
    func testChipsAreEachActivityComingSoonestFirst() throws {
        let coming = [try card("final", "2026-11-10", activity: "wrestle", final: [3, 1]),
                      try card("a", "2026-11-11", activity: "bowl"), try card("b", "2026-11-12", activity: "bb"),
                      try card("c", "2026-11-13", activity: "bowl"), try card("d", "2026-11-14", activity: nil)]
        XCTAssertEqual(SchoolEvents.chips(coming, now: now), ["bowl", "bb"])
    }

    /// school-feed 03: More lists every activity without a chip, in the school's order.
    func testMoreIsEveryActivityWithNothingComing() {
        XCTAssertEqual(SchoolEvents.more(["band", "bb", "bowl", "choir"], chips: ["bowl", "bb"]), ["band", "choir"])
        XCTAssertEqual(SchoolEvents.more(["bb"], chips: ["bb"]), [])
    }

    /// Only a game today, or yesterday's final, gets the big photo card (Jesse, 2026-12-17).
    func testOnlyAGameTodayOrYesterdaysFinalIsBig() throws {
        XCTAssertTrue(SchoolEvents.big(try card("today", "2026-11-11", game: true), now: now))
        XCTAssertTrue(SchoolEvents.big(try card("final", "2026-11-10", final: [2, 1]), now: now))
        XCTAssertFalse(SchoolEvents.big(try card("tomorrow", "2026-11-12", game: true), now: now))
        XCTAssertFalse(SchoolEvents.big(try card("noScore", "2026-11-10", game: true), now: now), "no final: small")
        XCTAssertFalse(SchoolEvents.big(try card("bowl", "2026-11-11"), now: now), "not a game: small")
    }

    /// A chip says the activity as a person does: no grades, no long name in brackets, no "Boys/Girls".
    func testAChipSaysTheActivityPlainly() {
        XCTAssertEqual(SchoolEvents.name("Boys Basketball 6-8"), "Boys Basketball")
        XCTAssertEqual(SchoolEvents.name("PTO (Kennedy Community School Parent Teacher Organization)"), "PTO")
        XCTAssertEqual(SchoolEvents.name("Boys/Girls Nordic Skiing"), "Nordic Skiing")
        XCTAssertEqual(SchoolEvents.name("Sports Sampler Grade 6"), "Sports Sampler")
        XCTAssertEqual(SchoolEvents.name("VEX Robotics"), "VEX Robotics")
        XCTAssertEqual(SchoolEvents.name("Hockey - Girls"), "Girls Hockey")
    }

    /// The activity rides over a title only when the title doesn't name it (Mock 4: "Robotics" over the Rumble).
    func testTheActivityShowsOnlyWhenTheTitleDoesntNameIt() {
        XCTAssertEqual(SchoolEvents.label(title: "Rum River Middle School Rumble", activity: "VEX Robotics"), "VEX Robotics")
        XCTAssertNil(SchoolEvents.label(title: "Knowledge Bowl", activity: "Knowledge Bowl 6-8"))
        XCTAssertNil(SchoolEvents.label(title: "Boys Swim vs Willmar · JV", activity: "Boys Swimming 7-12"))
        XCTAssertNil(SchoolEvents.label(title: "PTO Meeting at The House", activity: "PTO (Parent Teacher Organization)"))
        XCTAssertEqual(SchoolEvents.label(title: "9th Annual Rogers Holiday Matness", activity: "Wrestling 7-12"), "Wrestling")
        XCTAssertNil(SchoolEvents.label(title: "Anything", activity: nil))
    }

    /// At the school itself the place line is its room or nothing; anywhere else, as the Town card says it.
    func testAPlaceAtTheSchoolIsItsRoomOrNothing() {
        let school = "Kennedy Community School"
        XCTAssertEqual(SchoolEvents.place(["Kennedy Community School Kennedy Gym"], school: school), ["Kennedy Gym"])
        XCTAssertEqual(SchoolEvents.place(["Kennedy Community School, St. Joseph", school], school: school), [])
        XCTAssertEqual(SchoolEvents.place([school], school: school), [])
        XCTAssertEqual(SchoolEvents.place(["Rogers High School Fieldhouse"], school: school), ["Rogers High School Fieldhouse"])
        XCTAssertEqual(SchoolEvents.place(["Buffalo Lake-Hector-Stewart High School"], school: school),
                       ["Buffalo Lake-Hector-Stewart High School", "Buffalo Lake-Hector-Stewart High"], "a shorter try last")
    }

    /// Over the top's 168 pt (the logo four times the mock's) and 6 pt: the Schools step's sheet.
    func testTheTopFoldsIntoTheBarOverItsHeight() {
        XCTAssertEqual(SchoolFold.progress(-40), 0, "a pull down leaves it open")
        XCTAssertEqual(SchoolFold.progress(0), 0)
        XCTAssertEqual(SchoolFold.progress(87), 0.5)
        XCTAssertEqual(SchoolFold.progress(174), 1)
        XCTAssertEqual(SchoolFold.progress(400), 1)
        XCTAssertEqual(SchoolFold.topScale(1), 0.75)
    }

    func testTheBarsTitleComesInOverTheFoldsLastStretch() {
        XCTAssertEqual(SchoolFold.titleOpacity(0.5), 0)
        XCTAssertEqual(SchoolFold.titleOpacity(0.7), 0)
        XCTAssertEqual(SchoolFold.titleOpacity(0.85), 0.5, accuracy: 0.001)
        XCTAssertEqual(SchoolFold.titleOpacity(1), 1)
    }

    func testTheBarsGlassIsTheSchoolsColourBrightened() {
        XCTAssertEqual(TeamPage.brighter(0x1B2859, by: 2), 0x3650B2, "Kennedy's navy, the mock's glass")
        XCTAssertEqual(TeamPage.brighter(0xA0A0A0, by: 2), 0xFFFFFF, "no channel past full")
    }

    /// The first card sits 172 pt from the screen's top under the 62 pt clock (Mock 4).
    func testTheFeedStartsUnderTheRowAndChips() {
        XCTAssertEqual(SchoolFeedMetric.top + 62, 172)
    }

    /// A title keeps its words but not the middle-school tag the mock leaves off: the school's page is its level.
    func testATitleDropsTheMiddleSchoolTag() {
        XCTAssertEqual(SchoolEvents.title("Girls Basketball vs Stride Academy · MS"), "Girls Basketball vs Stride Academy")
        XCTAssertEqual(SchoolEvents.title("Apollo Volleyball vs Brainerd · JV"), "Apollo Volleyball vs Brainerd · JV")
        XCTAssertEqual(SchoolEvents.title("MS Art Night"), "MS Art Night")
    }
}
