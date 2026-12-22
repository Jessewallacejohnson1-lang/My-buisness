//
//  TodayPlacesTests.swift
//  BlockPartyTests — where each of today's events sits on the map (`TodayPlaces`, BP app
//  map-reset): one bubble per real spot, the one on now in front, events with no spot off the
//  map, touching bubbles merged, and the day over only when every event is.
//

import CoreLocation
import XCTest
@testable import BlockParty

@MainActor
final class TodayPlacesTests: XCTestCase {

    private let day = "2026-10-30"
    private func at(_ hour: Double) -> Date { Town.midnight(day)!.addingTimeInterval(hour * 3600) }
    private func event(_ id: String, _ time: String? = "7 PM", end: Double? = nil) -> FeedCardItem {
        var card = FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        card.eventDate = day
        card.startTime = time
        card.endAt = end.map(at)
        return card
    }
    private let obbink = CLLocationCoordinate2D(latitude: 45.568417, longitude: -94.317459)
    private let sals = CLLocationCoordinate2D(latitude: 45.5644264, longitude: -94.320549)

    /// Friday Oct 30 at 6:20 PM: two events at Benedicta (one on, one at 7:30) share a bubble with
    /// the one on now in front; Sal's raffle is on; the 11 AM jewelry party is over; the
    /// volleyball game has no spot.
    func testOneBubblePerSpotOnNowFirstEndedAndSpotlessOff() {
        let bac = CLLocationCoordinate2D(latitude: 45.5612, longitude: -94.3183)
        let places = TodayPlaces(
            events: [event("workshop", "7:30 PM", end: 20.5), event("raffle", "5 PM", end: 19),
                     event("reflection", "10 AM", end: 21), event("jewelry", "11 AM", end: 17),
                     event("volleyball", "7 PM")],
            spots: ["workshop": bac, "reflection": bac, "raffle": sals,
                    "jewelry": CLLocationCoordinate2D(latitude: 45.5647, longitude: -94.3201)])
        let bubbles = places.bubbles(now: at(18 + 20.0 / 60))
        XCTAssertEqual(bubbles.map { $0.events.map(\.id) }, [["reflection", "workshop"], ["raffle"]],
                       "soonest first, the one on now in front, the ended and the spotless off")
        XCTAssertEqual(bubbles.map(\.order), [0, 1])
        XCTAssertEqual(bubbles[0].event.id, "reflection")
    }

    /// The Event an Event page asked for (inside-cards 19) is on the map whatever its day, over or called off:
    /// first at a spot it shares with tonight's, its bubble first to pop in, still first once merged, and
    /// left out of whether the day is over.
    func testTheAskedForEventIsFirstWhateverItsDay() {
        var nextWeek = event("auction", "6 PM")
        nextWeek.eventDate = "2026-11-06"
        let far = CLLocationCoordinate2D(latitude: 45.58, longitude: -94.39)
        let places = TodayPlaces(events: [event("lecture", "4 PM", end: 20), event("raffle", "5 PM", end: 19)],
                                 spots: ["lecture": far, "raffle": sals, "auction": sals], asked: nextWeek)
        let now = at(18)
        let bubbles = places.bubbles(now: now)
        XCTAssertEqual(bubbles.map { $0.events.map(\.id) }, [["auction", "raffle"], ["lecture"]],
                       "next week's first at its spot, its bubble first though the lecture started earlier")
        XCTAssertEqual(bubbles.map(\.order), [0, 1])
        let merged = TodayPlaces.merge(bubbles.reversed(), at: [CGPoint(x: 100, y: 100), CGPoint(x: 110, y: 100)],
                                       within: 46, now: now, first: "auction")
        XCTAssertEqual(merged.first?.events.map(\.id), ["auction", "lecture", "raffle"])

        var calledOff = event("concert", "7 PM")
        calledOff.cancelled = true
        let over = TodayPlaces(events: [], spots: ["concert": obbink], asked: calledOff)
        XCTAssertEqual(over.bubbles(now: at(21)).map(\.event.id), ["concert"], "called off still opens the map")
        XCTAssertTrue(over.dayIsOver(now: at(21)), "nothing of today's left")
    }

    /// Bubbles closer on screen than a bead merge into the first; the rest stay apart.
    func testTouchingBubblesMergeAndPageThroughAllTheirEvents() {
        let places = TodayPlaces(events: [event("bingo", "6 PM"), event("raffle", "5 PM", end: 19), event("lecture", "8 PM")],
                                 spots: ["bingo": obbink, "raffle": sals,
                                         "lecture": CLLocationCoordinate2D(latitude: 45.58, longitude: -94.39)])
        let now = at(18.5)
        let bubbles = places.bubbles(now: now)
        XCTAssertEqual(bubbles.map(\.event.id), ["raffle", "bingo", "lecture"])
        let merged = TodayPlaces.merge(bubbles, at: [CGPoint(x: 100, y: 100), CGPoint(x: 130, y: 110), CGPoint(x: 300, y: 500)],
                                       within: 46, now: now)
        XCTAssertEqual(merged.map { $0.events.map(\.id) }, [["raffle", "bingo"], ["lecture"]])
        XCTAssertEqual(merged[0].id, bubbles[0].id, "the merged bubble keeps the earliest one's spot")
        XCTAssertEqual(TodayPlaces.merge(bubbles, at: [CGPoint(x: 100, y: 100), CGPoint(x: 150, y: 100), CGPoint(x: 300, y: 500)],
                                         within: 46, now: now).count, 3, "46 pt apart still touches nothing")
    }

    /// "Nothing else today" waits for every event, spot or not: a day whose only event left has
    /// no spot isn't over.
    func testTheDayIsOverOnlyWhenEveryEventIs() {
        let places = TodayPlaces(events: [event("raffle", "5 PM", end: 19), event("volleyball", "7 PM")],
                                 spots: ["raffle": sals])
        XCTAssertFalse(places.dayIsOver(now: at(20)), "the volleyball game has no spot but isn't over")
        XCTAssertTrue(places.dayIsOver(now: at(21)))
        XCTAssertTrue(TodayPlaces.none.dayIsOver(now: at(9)), "a day with nothing says so too")

        // Called off before it started is over; an untimed one is never over by the clock.
        var calledOff = event("concert", "9 PM")
        calledOff.cancelled = true
        XCTAssertTrue(TodayPlaces(events: [calledOff], spots: [:]).dayIsOver(now: at(18)), "called off is over")
        XCTAssertFalse(TodayPlaces(events: [calledOff, event("sale", nil)], spots: [:]).dayIsOver(now: at(23)),
                       "an untimed event keeps the day going")
    }

    /// Search's map (happening-now 09) shows today's while one is on or to come, and tomorrow's from the moment the
    /// last of today's ends; a day with nothing turns to tomorrow at once.
    func testSearchsMapTurnsToTomorrowOnceTodaysLastEventEnds() {
        var parade = event("parade", "10 AM")
        parade.eventDate = "2026-10-31"
        var nextWeek = event("auction", "6 PM")
        nextWeek.eventDate = "2026-11-06"
        let cards = [event("raffle", "5 PM", end: 19), event("dj", "9 PM", end: 23), parade, nextWeek]

        let evening = TodayPlaces.shown(cards, now: at(19.5))
        XCTAssertEqual(evening.events.map(\.id), ["raffle", "dj"], "the DJ night keeps today")
        XCTAssertFalse(evening.tomorrow)
        let late = TodayPlaces.shown(cards, now: at(23.25))
        XCTAssertEqual(late.events.map(\.id), ["parade"], "tomorrow's, never next week's")
        XCTAssertTrue(late.tomorrow)
        XCTAssertTrue(TodayPlaces.shown([parade], now: at(9)).tomorrow, "nothing today: tomorrow's at once")
        XCTAssertTrue(TodayPlaces.shown([event("specials", nil), parade], now: at(23.25)).tomorrow,
                      "a week of specials doesn't hold today")
        XCTAssertEqual(TodayPlaces.dayAfter(Town.midnight("2026-12-31")!.addingTimeInterval(23.9 * 3600)), "2027-01-01")
    }

    /// The small map's still puts a spot where Mapbox draws it: the middle in the middle, a spot east to the right
    /// and north up, 0.01° of longitude about 80 pt at its zoom.
    func testSearchsMapPutsEachSpotWhereTheStillDrawsIt() {
        let size = CGSize(width: 370, height: NowMapFrame.height)
        let middle = NowMapFrame.point(NowMapFrame.center, in: size)
        XCTAssertEqual(middle.x, 185, accuracy: 0.001)
        XCTAssertEqual(middle.y, 80, accuracy: 0.001)
        let east = NowMapFrame.point(CLLocationCoordinate2D(latitude: NowMapFrame.center.latitude,
                                                            longitude: NowMapFrame.center.longitude + 0.01), in: size)
        XCTAssertEqual(east.x - 185, 33.5, accuracy: 0.5)  // zoom 11.2 (happening-now 13)
        let north = NowMapFrame.point(obbink, in: size)
        XCTAssertLessThan(north.y, 80, "Obbink is north of the middle")
        XCTAssertGreaterThan(north.x, 185, "and east of it")
    }
}
