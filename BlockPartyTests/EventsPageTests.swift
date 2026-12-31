//
//  EventsPageTests.swift
//  Block Party — Search's Events page (BP app backlog 168): which Events get a big card, the order in a day, the words
//  of a long one, and the category bars.
//

import XCTest
@testable import BlockParty

@MainActor
final class EventsPageTests: XCTestCase {
    private func town(_ stamp: String) -> Date {
        let f = DateFormatter()
        f.calendar = Town.gregorian
        f.timeZone = Town.gregorian.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: stamp)!
    }

    /// An Event with a photo of its own; `cover` gives it its place's cover instead.
    private func event(_ id: String, _ date: String, _ time: String? = "7 PM", until end: String? = nil,
                       interest: String? = nil, title: String? = nil, cover: Bool = false, photo has: Bool = true) throws -> DailyEvent {
        var row = UpcomingEvent(id: id, title: title ?? id, eventDate: date, startTime: time, location: "Klinefelter Park",
                                goingCount: 0, createdAt: "")
        row.endAt = end.map(town)
        row.interest = interest
        if has {
            row.placePicture = try JSONDecoder().decode(PlacePicture.self, from: Data(
                #"{"url": "https://example.org/a.jpg", "kind": "photo", "cover": \#(cover)}"#.utf8))
        }
        return try XCTUnwrap(YouCalendar.event(from: row))
    }

    private func rank(_ ids: [String]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($0.element, $0.offset) })
    }

    /// One host's repeat is one row; two schools' meets of one name are two.
    func testTwoHostsEventsOfOneNameAreTwoRows() throws {
        func meet(_ id: String, _ date: String, _ host: String) throws -> DailyEvent {
            var event = try event(id, date, "4 PM", title: "Math League Meet")
            event.item.hostName = host
            return event
        }
        let meets = try [meet("s1", "2027-02-01", "Sartell High School"), meet("s2", "2027-02-08", "Sartell High School"),
                         meet("t1", "2027-02-22", "Tech High School")]
        let rows = EventsPage.rows(meets, now: town("2026-12-31 11:00"))
        XCTAssertEqual(rows.map(\.event.id), ["s1", "t1"])
        XCTAssertEqual(rows.map(\.more.count), [1, 0])
    }

    // MARK: Which Events (backlog 170)

    /// Every Event of the calendar with no bar on, those that fit with one; the Town feed's only while the calendar can't
    /// be read. The Town feed still says which are big: one it doesn't have stays small.
    func testTheFullListIsTheCalendars() throws {
        let now = town("2026-12-31 11:00")
        let band = try event("band", "2027-01-02", interest: "live_music"), mass = try event("mass", "2027-01-03", interest: "faith")
        let yoga = try event("yoga", "2027-03-04", interest: "health")
        let health = try XCTUnwrap(BrowseByCategory.shown([yoga], now: now).first)
        XCTAssertEqual(EventsPage.events(nil, calendar: [band, mass, yoga], feed: [band]).map(\.id), ["band", "mass", "yoga"])
        XCTAssertEqual(EventsPage.events(health, calendar: [band, mass, yoga], feed: [band]).map(\.id), ["yoga"])
        XCTAssertEqual(EventsPage.events(nil, calendar: nil, feed: [band]).map(\.id), ["band"], "no calendar: the feed's")
        XCTAssertEqual(EventsPage.events(nil, calendar: [], feed: [band]).map(\.id), [], "a read calendar with nothing is nothing")
        let rows = EventsPage.rows(EventsPage.events(nil, calendar: [band, mass, yoga], feed: [band]), now: now)
        XCTAssertEqual(EventsPage.big(rows, rank: rank(["band"]), now: now), [rows[0].id])
    }

    // MARK: Big or small

    /// Nine Events: the Town feed's best three are big, wherever they fall in time.
    func testTheBestThirdIsBig() throws {
        let now = town("2026-12-31 11:00")
        let events = try (1...9).map { try event("e\($0)", "2027-01-0\($0)") }
        let rows = EventsPage.rows(events, now: now)
        let big = EventsPage.big(rows, rank: rank(["e7", "e2", "e5", "e1", "e3", "e4", "e6", "e8", "e9"]), now: now)
        XCTAssertEqual(Set(rows.filter { big.contains($0.id) }.map(\.event.id)), ["e7", "e2", "e5"])
    }

    /// Three a day at most: the fourth best of one day stays small, and its place goes to nobody.
    func testThreeBigCardsADayAtMost() throws {
        let now = town("2026-12-31 11:00")
        let today = try (1...5).map { try event("t\($0)", "2026-12-31", "\($0 + 1) PM") }
        let later = try (1...7).map { try event("l\($0)", "2027-01-0\($0)") }
        let rows = EventsPage.rows(today + later, now: now)
        let big = EventsPage.big(rows, rank: rank((today + later).map(\.id)), now: now)
        XCTAssertEqual(Set(rows.filter { big.contains($0.id) }.map(\.event.id)), ["t1", "t2", "t3"])
    }

    /// A place's cover photo is never big, nor an Event the Town feed doesn't rank; a short list still has one big card.
    func testACoverPhotoOrAnUnrankedEventIsNeverBig() throws {
        let now = town("2026-12-31 11:00")
        let rows = EventsPage.rows([try event("cover", "2027-01-01", cover: true), try event("own", "2027-01-02"),
                                    try event("unranked", "2027-01-03")], now: now)
        XCTAssertEqual(EventsPage.big(rows, rank: rank(["cover", "own"]), now: now), [rows[1].id])
        XCTAssertEqual(EventsPage.big(rows, rank: [:], now: now), [], "the feed ranks none: no big card")
    }

    // MARK: The order in a day

    /// Big first, then small, each by time; one on for weeks last in its size, under today.
    func testBigFirstThenByTimeAndLongOnesLast() throws {
        let now = town("2026-12-31 11:00")
        let events = [try event("winter", "2026-11-30", nil, until: "2027-02-20 22:00"),
                      try event("lights", "2026-12-02", nil, until: "2026-12-31 23:59"),
                      try event("dinner", "2026-12-31", "4 PM"), try event("band", "2026-12-31", "7 PM"),
                      try event("pizza", "2026-12-31", nil), try event("game", "2027-01-01", "5 PM")]
        let rows = EventsPage.rows(events, now: now)
        let ids = Dictionary(uniqueKeysWithValues: rows.map { ($0.event.id, $0.id) })
        let days = EventsPage.days(rows, big: [ids["lights"]!, ids["band"]!], now: now)
        XCTAssertEqual(days.map { $0.rows.map(\.event.id) }, [["band", "lights", "pizza", "dinner", "winter"], ["game"]])
        XCTAssertEqual(days.map(\.at), [0, 6], "each day's place in the list: its title, then its Events")
    }

    /// Only Events with a photo, none over, a repeat once.
    func testOnlyEventsWithAPhotoThatArentOver() throws {
        let now = town("2026-12-31 11:00")
        let rows = EventsPage.rows([try event("bare", "2027-01-01", photo: false), try event("gone", "2026-12-30"),
                                    try event("yoga1", "2027-01-02", title: "Yoga"), try event("yoga2", "2027-01-09", title: "Yoga")],
                                   now: now)
        XCTAssertEqual(rows.map(\.event.id), ["yoga1"])
        XCTAssertEqual(rows.first?.more.map(\.id), ["yoga2"])
    }

    /// A long Event says how long it runs; the others keep their own time.
    func testALongEventSaysHowLongItRuns() throws {
        let now = town("2026-12-31 11:00")
        XCTAssertEqual(EventsPage.time(try event("a", "2026-11-30", nil, until: "2027-02-20 22:00"), now: now).text, "Until Feb 20")
        XCTAssertEqual(EventsPage.time(try event("b", "2026-12-02", nil, until: "2026-12-31 23:59"), now: now).text, "Last day")
        XCTAssertEqual(EventsPage.time(try event("c", "2026-12-31", "7 PM"), now: now).text, "7 PM")
    }

    /// The first screen's photos, for the wait at a tap: two big cards fill it, or a screen of small ones; a big card's
    /// at its own frame, a small one's 80 pt square.
    func testTheFirstScreensPhotos() throws {
        let now = town("2026-12-31 11:00")
        let rows = EventsPage.rows(try (1...9).map { try event("e\($0)", "2027-01-01", "\($0) PM") }, now: now)
        let bigs = EventsPage.firstPhotos(rows, big: Set(rows.prefix(3).map(\.id)), width: 402, now: now)
        XCTAssertEqual(bigs.map(\.box), Array(repeating: CGSize(width: 370, height: 222), count: 2))
        let small = EventsPage.firstPhotos(rows, big: [], width: 402, now: now)
        XCTAssertEqual(small.map(\.box), Array(repeating: CGSize(width: 80, height: 80), count: 7))
    }

    /// A small row's place: short, as the Town feed's small card says it, and with its town when it isn't St. Joseph.
    func testASmallRowsPlaceSaysItsTown() throws {
        var item = try event("a", "2027-01-01").item
        for (written, shown) in [("Milk & Honey Ciders, St. Joseph, MN", "Milk & Honey Ciders"),
                                 ("Paramount Center for the Arts, St. Cloud, MN", "Paramount Center for the Arts, St. Cloud"),
                                 ("St. Cloud Apollo High School Performing Arts Center/Auditorium", "Apollo High School, St. Cloud"),
                                 ("Cathedral High School, St. Cloud", "Cathedral High School, St. Cloud"),
                                 ("St. Cloud Civic Center", "St. Cloud Civic Center"), ("Sartell High School Gym, Main", "Sartell High School")] {
            item.location = written
            XCTAssertEqual(EventsPage.place(item), shown)
        }
    }

    // MARK: The category bars (backlog 76 and 109)

    /// A bar shows only with an Event not over, never one a tile opens (Sports, Campus life), the most different Events
    /// first (a repeat counts once), a tie in onboarding's order, and your own Interests before all.
    func testTheBarsShowOnlyCategoriesWithEventsComingUp() throws {
        let now = town("2026-12-21 12:00")
        let band = try event("band", "2026-12-22", interest: "live_music"), mass = try event("mass", "2026-12-20", interest: "faith")
        let game = try event("game", "2027-01-08", interest: "watch_sports"), talk = try event("talk", "2027-01-09", interest: "college")
        let trivia = try event("trivia", "2026-12-23", interest: "games")
        let again = try event("trivia2", "2026-12-30", interest: "games", title: "trivia")
        let yoga = try event("yoga", "2026-12-23", "9 AM", interest: "health"), bingo = try event("bingo", "2026-12-24", interest: "games")
        XCTAssertEqual(BrowseByCategory.shown([band, mass, game, talk], now: now).map(\.label), ["Arts & music"])
        XCTAssertEqual(BrowseByCategory.shown([yoga, band, trivia, again], now: now).map(\.label),
                       ["Arts & music", "Fun & games", "Health & fitness"], "two trivia nights are one")
        XCTAssertEqual(BrowseByCategory.shown([yoga, band, trivia, bingo], now: now).map(\.label),
                       ["Fun & games", "Arts & music", "Health & fitness"], "the busiest first")
        XCTAssertEqual(BrowseByCategory.shown([yoga, band, trivia, bingo], now: now, picked: ["play_sports"]).map(\.label),
                       ["Health & fitness", "Fun & games", "Arts & music"], "your own Interests first")
        XCTAssertTrue(BrowseByCategory.shown([mass], now: now).isEmpty)
        XCTAssertEqual(Set(Interests.circles.map(\.label)).subtracting(BrowseByCategory.onTiles), Set(BrowseByCategory.looks.keys),
                       "each has its symbol and colour")
    }
}
