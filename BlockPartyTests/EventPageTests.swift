//
//  EventPageTests.swift
//  BlockPartyTests — what the event page is handed, and what it starts from.
//
//  Town and Your Day open the one event page from a `FeedCardItem`. These pin the
//  Your Day conversion and the page's pure rules, with no network. Its Join is
//  `RealLifeActions`', tested in RealLifeActionsTests.
//

import CoreLocation
import SwiftUI
import UIKit
import XCTest
@testable import BlockParty

@MainActor
final class EventPageTests: XCTestCase {

    /// The Attend bar goes beside Back once the Event's name is under it, and back 24 pt before (inside-cards 46).
    func testTheAttendBarGoesUpOnceTheNameIsUnderIt() {
        // The name's foot at 426, the bar's at 106: the line is 320 down.
        let place = { (offset: CGFloat, end: CGFloat) in
            EventPage.barPlace(offset: offset, end: end, titleFoot: 426, barFoot: 106)
        }
        XCTAssertEqual(place(0, 900), .foot)
        XCTAssertEqual(place(296, 900), .foot, "24 pt before the line")
        XCTAssertEqual(place(297, 900), .between)
        XCTAssertEqual(place(320, 900), .between, "on the line: as it was")
        XCTAssertEqual(place(321, 900), .top)
        XCTAssertEqual(place(-80, 900), .foot, "pulled down")
        XCTAssertEqual(place(400, 280), .foot, "a short page's bounce past its end")
        XCTAssertEqual(place(500, -40), .foot, "a page that doesn't scroll")
        XCTAssertEqual(EventPage.barPlace(offset: 500, end: 900, titleFoot: 0, barFoot: 106), .foot, "no name laid out yet")
    }

    /// Between the teams at a game's top once its score is under it (inside-cards 47): the score, final or live, as the
    /// page's own; before it starts, its start time; with no time known, "VS".
    func testAGamesTopSaysItsScoreOrItsStartTime() throws {
        func card(_ game: String, time: String? = "13:00") throws -> FeedCardItem {
            var item = readsCard()
            item.eventDate = "2026-10-31"
            item.startTime = time
            item.game = try JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Football", "occasion": null, \(game)
             "teams": [{"name": "Saint John's", "short": "Saint John's"}, {"name": "Gustavus", "short": "Gustavus"}]}
            """.utf8))
            return item
        }
        XCTAssertEqual(EventPage.topScore(try card(#""final": [24, 21],"#)), "24 – 21")
        XCTAssertEqual(EventPage.topScore(try card(#""live": {"score": [14, 3], "period": "Q3", "complete": false},"#)), "14 – 3")
        XCTAssertEqual(EventPage.topScore(try card("")), "1 PM", "before it starts")
        XCTAssertEqual(EventPage.topScore(try card("", time: nil)), "VS", "no time known")
    }

    // MARK: The page's reads (codebase-health-5 14)

    /// What the fake reads were asked, by read.
    private final class Asked {
        var parts: [String] = []
        var places: [String] = []
        var players: [String] = []
    }

    private func model(parts: [EventPart] = [], places: [String] = [], asked: Asked) -> EventPageModel {
        EventPageModel(reads: .init(parts: { asked.parts.append($0); return parts },
                                    morePlaces: { asked.places.append($0); return places },
                                    players: { asked.players.append($0); return nil },
                                    weather: { _ in nil }, map: { _, _, _ in nil }))
    }

    private func readsCard(found: Bool = false) -> FeedCardItem {
        var item = FeedCardItem(id: "e9", title: "Winter Fest", dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        item.found = found
        return item
    }

    private func readsGame() throws -> Game {
        let json = """
        {"sport": "Boys Basketball", "occasion": null,
         "teams": [{"name": "Albany", "short": "Albany", "logo": "https://x/albany.png"},
                   {"name": "ROCORI", "short": "ROCORI", "logo": "https://x/rocori.png", "local": true}]}
        """
        return try JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    /// The Schedule's parts read while a finger moves the page land once it rests, and only once (card-opens-luma 02): a
    /// page that lands rows under the finger jumps.
    func testLateRowsLandOnceThePageRests() async {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let read = [EventPart(title: "Santa arrives", start: now, end: now.addingTimeInterval(3600))]
        let asked = Asked()
        let page = model(parts: read, asked: asked)
        page.scroll(moving: true)
        await page.open(readsCard(), game: nil, animation: nil)
        XCTAssertEqual(page.parts, [], "held while the page moves")
        XCTAssertFalse(page.partsLanding)
        page.scroll(moving: false)
        XCTAssertEqual(page.parts, read, "lands at rest")
        XCTAssertTrue(page.partsLanding, "its change in height is held still")
        page.partsLanding = false
        page.scroll(moving: true)
        page.scroll(moving: false)
        XCTAssertFalse(page.partsLanding, "lands once: a second rest lands nothing")

        let still = model(parts: read, asked: Asked())
        await still.open(readsCard(), game: nil, animation: nil)
        XCTAssertEqual(still.parts, read, "a page at rest lands them at once")
        XCTAssertTrue(still.partsLanding)
    }

    /// A game never has parts or other places, so its page asks for neither.
    func testAGameAsksForNoParts() async throws {
        let asked = Asked()
        await model(asked: asked).open(readsCard(), game: try readsGame(), animation: nil)
        XCTAssertEqual(asked.parts, [])
        XCTAssertEqual(asked.places, [])
        XCTAssertEqual(asked.players, [], "a game with no plays has no player lines to ask for")
    }

    /// Only a neighbour's own Event can be at more places (town-feed 54): a found one never is, so it asks for its parts alone.
    func testANeighboursEventAsksForMorePlaces() async {
        let asked = Asked()
        let page = model(places: ["Millstream Park"], asked: asked)
        await page.open(readsCard(), game: nil, animation: nil)
        XCTAssertEqual(asked.places, ["e9"])
        XCTAssertEqual(page.morePlaces, ["Millstream Park"])
        XCTAssertEqual(asked.parts, ["e9"])

        let found = Asked()
        await model(places: ["Millstream Park"], asked: found).open(readsCard(found: true), game: nil, animation: nil)
        XCTAssertEqual(found.places, [])
        XCTAssertEqual(found.parts, ["e9"])
    }

    /// Luma's temperature in whole degrees, in the unit the phone's region uses (inside-cards 38).
    func testTheTemperatureReadsAsLumasInThePhonesUnit() {
        let cold = Measurement(value: -5.6, unit: UnitTemperature.celsius)
        XCTAssertEqual(EventWeather.degrees(cold, locale: Locale(identifier: "en_US")), "22°")
        XCTAssertEqual(EventWeather.degrees(cold, locale: Locale(identifier: "en_GB")), "-6°C")
    }

    private static let photoURL = URL(string: "https://example.com/walk.jpg")!

    /// Which Events' pages read the weather (inside-cards 42), photo page or not: a spot on our map, a place line, an hour
    /// within Apple's 10 days; never a game or one called off. All day, the photo page reads the day's high.
    func testWhichEventsAskForTheWeather() throws {
        let now = try XCTUnwrap(Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12)))
        func card(day: String = "2026-12-11", time: String = "7 PM", spot: Bool = true, place: String? = "Millstream Park",
                  allDay: Bool = false, off: Bool = false) -> FeedCardItem {
            var item = FeedCardItem(id: "e", title: "Music", dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                    goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                                    eventDate: day, startTime: allDay ? nil : time)
            (item.location, item.allDay, item.cancelled) = (place, allDay, off)
            if spot { item.spot = .at(CLLocationCoordinate2D(latitude: 45.56, longitude: -94.32)) }
            return item
        }
        for photo in [true, false] {
            let ask = try XCTUnwrap(EventPage.weatherAsk(card(), game: false, photo: photo, now: now))
            XCTAssertEqual(Town.gregorian.component(.hour, from: ask.hour), 19)
            XCTAssertFalse(ask.day)
        }
        XCTAssertNil(EventPage.weatherAsk(card(spot: false), game: false, photo: true, now: now))
        XCTAssertNil(EventPage.weatherAsk(card(place: nil), game: false, photo: true, now: now))
        XCTAssertNil(EventPage.weatherAsk(card(day: "2026-12-21"), game: false, photo: true, now: now))
        XCTAssertNotNil(EventPage.weatherAsk(card(day: "2026-12-19"), game: false, photo: true, now: now))
        XCTAssertNil(EventPage.weatherAsk(card(), game: true, photo: true, now: now))
        XCTAssertNil(EventPage.weatherAsk(card(off: true), game: false, photo: true, now: now))
        XCTAssertEqual(EventPage.weatherAsk(card(allDay: true), game: false, photo: true, now: now)?.day, true)
        XCTAssertEqual(EventPage.weatherAsk(card(allDay: true), game: false, photo: false, now: now)?.day, false)
        // On now, all day: one ask for the day, not a new one each hour.
        let today = card(day: "2026-12-10", allDay: true)
        let later = try XCTUnwrap(Town.gregorian.date(byAdding: .hour, value: 3, to: now))
        XCTAssertEqual(EventPage.weatherAsk(today, game: false, photo: true, now: now),
                       EventPage.weatherAsk(today, game: false, photo: true, now: later))
        XCTAssertEqual(EventPage.weatherAsk(card(), game: false, photo: true, now: now)?.photo, true)
    }

    /// The circle's logo is cut to what's drawn (inside-cards 39): a mark in the middle of an empty file comes out alone,
    /// and an empty file stays as it is.
    func testALogoIsCutToWhatsDrawn() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let logo = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10), format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 3, y: 5, width: 4, height: 2))
        }
        XCTAssertEqual(logo.cgImage?.inkBox, CGRect(x: 3, y: 5, width: 4, height: 2))
        XCTAssertEqual(logo.inked.size, CGSize(width: 4, height: 2))
        let empty = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10), format: format).image { _ in }
        XCTAssertNil(empty.cgImage?.inkBox)
        XCTAssertEqual(empty.inked.size, CGSize(width: 10, height: 10))
    }

    /// More this week: the same host, then the same place, then the same kind, each picked in the Town feed's order and
    /// shown by day, 3 at
    /// most, within today and the next six days; not the page's own Event, another date of it, one called off or over
    /// (first-look 08).
    @MainActor
    func testMoreThisWeekFillsByHostThenPlaceThenKind() {
        func card(_ title: String, day: String = "2026-12-10", time: String = "7 PM", host: String = "",
                  place: String? = nil, kind: EventCategory? = nil, off: Bool = false) -> FeedCardItem {
            var item = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                    goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                                    eventDate: day, startTime: time)
            (item.hostName, item.location, item.category, item.cancelled) = (host, place, kind, off)
            if place == "Great Hall" { item.spot = .at(CLLocationCoordinate2D(latitude: 45.56, longitude: -94.32)) }
            return item
        }
        let page = card("Cabaret", host: "Chorale", place: "Great Hall", kind: .musicArts)
        let cards = [card("Cabaret", day: "2026-12-11", host: "Chorale"), card("Jazz", kind: .musicArts),
                     card("Hall talk", place: "Great Hall"), card("Choir tea", host: "Chorale", off: true),
                     card("Far concert", day: "2026-12-20", kind: .musicArts), card("Bingo", kind: .food),
                     card("Gone", time: "9 AM", kind: .musicArts), card("Joy", day: "2026-12-13", kind: .musicArts),
                     card("Band", kind: .musicArts), card("Chorale party", day: "2026-12-12", host: "Chorale"),
                     page]
        let now = Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 14))!
        XCTAssertEqual(EventPage.moreThisWeek(page, cards: cards, now: now).map(\.item.title),
                       ["Chorale party", "Hall talk", "Jazz"])
        XCTAssertTrue(EventPage.moreThisWeek(card("Lone", kind: .faith), cards: cards, now: now).isEmpty)
        let brunch = card("Chorale brunch", day: "2026-12-11", host: "Chorale")
        XCTAssertEqual(EventPage.moreThisWeek(page, cards: cards + [brunch], now: now).map(\.item.title),
                       ["Chorale brunch", "Chorale party", "Hall talk"], "a step's by day: Fri before Sat")
    }

    /// The same place is the same map spot, not the same words (first-look 13): White Peony's "Online" reveal never
    /// offers Saint John's "Online" certificate, nor two Events that name only a town; two games in one gym still match.
    @MainActor
    func testMoreThisWeekNeverMatchesOnlineAsAPlace() {
        func card(_ title: String, host: String, place: String, kind: EventCategory? = nil,
                  spot: EventSpot? = nil) -> FeedCardItem {
            var item = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                    goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                                    eventDate: "2026-12-15", startTime: "6:30 PM")
            (item.hostName, item.location, item.category, item.spot) = (host, place, kind, spot)
            return item
        }
        let now = Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 14))!
        let certificate = card("Certificate", host: "Saint John's", place: "Online", kind: .faith, spot: .noPlace)
        for spot: EventSpot? in [nil, .noPlace] {
            let reveal = card("Reveal", host: "White Peony", place: "Online", kind: .food, spot: spot)
            XCTAssertEqual(EventPage.moreThisWeek(reveal, cards: [certificate, reveal], now: now).map(\.item.title), [])
            XCTAssertEqual(EventPage.moreThisWeek(certificate, cards: [certificate, reveal], now: now).map(\.item.title), [])
        }
        let town = [card("Fair", host: "A", place: "St. Cloud"), card("Run", host: "B", place: "St. Cloud")]
        XCTAssertEqual(EventPage.moreThisWeek(town[0], cards: town, now: now).map(\.item.title), [])
        let gym = EventSpot.at(CLLocationCoordinate2D(latitude: 45.15255, longitude: -95.00505))
        let games = [card("Willmar vs Sartell", host: "Sartell High School", place: "WHS West Gym", spot: gym),
                     card("Willmar vs Fergus", host: "Fergus Falls High School", place: "WHS West Gym", spot: gym)]
        XCTAssertEqual(EventPage.moreThisWeek(games[0], cards: games, now: now).map(\.item.title), ["Willmar vs Fergus"])
    }

    func testUpcomingEventBecomesFeedCardItem() {
        let item = FeedCardItem(event(imageUrl: Self.photoURL.absoluteString))

        XCTAssertEqual(item.id, "event-1")
        XCTAssertEqual(item.title, "Neighborhood walk")
        XCTAssertTrue(item.isJoined, "rsvpd becomes isJoined")
        XCTAssertEqual(item.goingCount, 12)
        XCTAssertEqual(item.category, .outdoors)
        XCTAssertEqual(item.hostName, "Wobegon Walkers", "the club is the host")
        XCTAssertEqual(item.image, .eventPhoto(Self.photoURL))
        XCTAssertNil(item.description, "an event without the organizer's words has no About")

        var described = event(imageUrl: nil)
        described.description = "Bring water and a hat."
        XCTAssertEqual(FeedCardItem(described).description, "Bring water and a hat.", "its words are the About")

        // No photo of its own and no saved place picture: ink. Nothing is looked up.
        let noPhoto = FeedCardItem(event(imageUrl: nil))
        XCTAssertEqual(noPhoto.image, .fallback)
        XCTAssertNil(noPhoto.place)

        // `.other` is the fallback for a null column, not a category: nothing fills in.
        XCTAssertNil(FeedCardItem(event(imageUrl: nil, category: .other)).category)
    }

    /// Where it happens, as the feeds send it (`public.place_picture`): its saved photo
    /// with the site or the author that credits it, else its logo on its backdrop.
    func testThePlacesPictureIsTheCardsWhenTheEventHasNone() {
        let site = URL(string: "https://www.stjosephmn.gov/")!
        let photo = PlacePicture(url: Self.url("hall"), kind: .photo, site: site)
        var withPhoto = event(imageUrl: nil)
        withPhoto.placePicture = photo
        let card = FeedCardItem(withPhoto)
        XCTAssertEqual(card.image, .placePhoto(Self.url("hall"), credit: "stjosephmn"), "its site, without www. or .gov")
        XCTAssertEqual(card.image.attribution, "stjosephmn")

        let commons = PlacePicture(url: Self.url("abbey"), kind: .photo, credit: "Bobak Ha'Eri · CC BY 3.0", site: site)
        XCTAssertEqual(commons.creditLine, "Bobak Ha'Eri · CC BY 3.0", "a free photo names its author, not the site")

        // Its own photo leads; the place's photo is the page's second.
        var both = event(imageUrl: Self.photoURL.absoluteString)
        both.placePicture = photo
        let bothCard = FeedCardItem(both)
        XCTAssertEqual(bothCard.image, .eventPhoto(Self.photoURL))
        XCTAssertEqual(bothCard.place, card.image)

        var withLogo = event(imageUrl: nil)
        withLogo.placePicture = PlacePicture(url: Self.url("sals"), kind: .logo, hue: 7)
        let logo = FeedCardItem(withLogo).image.logo
        XCTAssertEqual(logo?.url, Self.url("sals"))
        XCTAssertEqual(logo?.hue, 7)
        XCTAssertEqual(logo?.chroma, true)
        XCTAssertNil(FeedCardItem(withLogo).image.url, "a logo is not a photo")
        XCTAssertNil(PlacePicture(url: Self.url("x"), kind: .logo).creditLine, "a logo has no credit")
        withLogo.placePicture = PlacePicture(url: Self.url("grey"), kind: .logo)
        XCTAssertEqual(FeedCardItem(withLogo).image.logo?.chroma, false, "no hue: a grey backdrop")
    }

    /// A picture that doesn't decode costs only the picture, never the feed, and a feed
    /// kept from before the place picture still reads.
    func testTheFeedsSendThePlacesPictureAndABadOneCostsNothing() throws {
        let feed = """
        [{"id":"e1","recurrence":null,"leaves_at":"2026-10-20T01:00:00+00:00","card":{"id":"e1",
         "title":"City Council Meeting","event_date":"2026-10-19","start_time":"6 PM",
         "location":null,"image_url":null,"category":null,"club_name":null,"source_name":"City of St. Joseph",
         "end_at":null,"all_day":false,"created_at":"2026-10-06T16:08:20+00:00","going_count":0,
         "place_picture":{"url":"https://example.com/joetown.webp","kind":"logo","hue":24},
         "description":"Open to the public.","going":false}},
         {"id":"e2","recurrence":null,"leaves_at":"2026-10-22T05:00:00+00:00","card":{"id":"e2",
         "title":"Bake sale","event_date":"2026-10-21","start_time":null,"location":null,
         "image_url":null,"category":null,"club_name":null,"source_name":"City of St. Joseph",
         "end_at":null,"all_day":false,"created_at":"2026-10-06T16:08:20+00:00","going_count":0,
         "place_picture":{"kind":"poster"},"going":false}},
         {"id":"e3","recurrence":null,"leaves_at":"2026-10-22T05:00:00+00:00","card":{"id":"e3",
         "title":"Fall Festival","event_date":"2026-10-21","start_time":null,"location":null,
         "image_url":null,"category":null,"club_name":null,"source_name":"City of St. Joseph",
         "end_at":null,"all_day":false,"created_at":"2026-10-06T16:08:20+00:00","going_count":0,
         "going":false}}]
        """
        let rows = try CommunityAPI.townFeedRows(from: Data(feed.utf8))
        XCTAssertEqual(rows.count, 3)
        XCTAssertEqual(rows[0].event.placePicture?.kind, .logo)
        XCTAssertEqual(rows[0].event.placePicture?.hue, 24)
        XCTAssertNil(rows[1].event.placePicture, "an unreadable picture is none")
        XCTAssertNil(rows[2].event.placePicture, "a kept feed from before has none")
        XCTAssertEqual(rows[0].event.description, "Open to the public.")
        XCTAssertNil(rows[2].event.description, "a kept feed from before the description still reads")

        let going = """
        [{"card":{"id":"e1","title":"Plant Bingo","event_date":"2026-10-24","start_time":"4 PM",
         "location":"Milk & Honey Ciders","image_url":null,"category":null,"club_name":null,
         "source_name":"Milk & Honey Ciders","end_at":null,"all_day":false,"created_at":"2026-10-06T16:08:20+00:00",
         "going_count":1,"place_picture":{"url":"https://example.com/orchard.webp",
         "kind":"photo","credit":null,"site":"https://www.milkandhoneyciders.com/events"},
         "description":"Plant bingo for Angel Reins Stable.","going":true}}]
        """
        let event = try XCTUnwrap(CommunityAPI.myGoingRows(from: Data(going.utf8)).first)
        XCTAssertEqual(FeedCardItem(event).image.attribution, "milkandhoneyciders")
        XCTAssertEqual(FeedCardItem(event).description, "Plant bingo for Angel Reins Stable.", "the You tab's page has its About")
    }

    /// A tall flyer starts under the clock, so the island never covers its title; a wide one sits with
    /// even gaps, on the Event page's 402 x 310 frame (Jesse, 2026-11-05).
    func testATallFlyerStartsUnderTheClockAndAWideOneDoesnt() {
        let room = CGSize(width: 402, height: 310)
        XCTAssertEqual(FeedCardURLPhoto.flyerTop(image: CGSize(width: 1254, height: 1568), room: room, top: 62), 62)
        XCTAssertEqual(FeedCardURLPhoto.flyerTop(image: CGSize(width: 1080, height: 1080), room: room, top: 62), 62)
        XCTAssertEqual(FeedCardURLPhoto.flyerTop(image: CGSize(width: 1600, height: 960), room: room, top: 62), 0)
        XCTAssertEqual(FeedCardURLPhoto.flyerTop(image: CGSize(width: 1254, height: 1568), room: room, top: 0), 0,
                       "a card with no bar over it starts at its own top")
    }

    /// The page shows the Event's own picture alone, and the place's photos no longer follow it
    /// (BP app inside-cards 15).
    func testThePageShowsOnlyTheEventsOwnPicture() {
        let event = FeedCardImageSource.eventPhoto(Self.photoURL)
        let venue = FeedCardImageSource.placePhoto(Self.url("park"), credit: "Ada Lovelace")
        let more = (1...3).map { FeedCardImageSource.eventPhoto(Self.url("\($0)")) }
        let page = EventPage.self

        XCTAssertEqual(page.photoList(event: event, venue: [venue]), [event], "the place's photo no longer follows")
        XCTAssertEqual(page.photoList(event: event, venue: more), [event])
        let logo = FeedCardItem({ var e = self.event(imageUrl: nil)
            e.placePicture = PlacePicture(url: Self.url("sals"), kind: .logo); return e }()).image
        XCTAssertEqual(page.photoList(event: logo, venue: [venue]), [venue],
                       "a logo is not a photo: an Event with none of its own shows the place's")
        XCTAssertEqual(page.photoList(event: .fallback, venue: []), [])
    }

    /// The host row's round picture: a place's photo shows, except the place's cover when it is the Event's only
    /// picture, which the page leaves out (town-feed 72): then the letter (BP app backlog 20).
    func testTheHostRowLeavesOutACoverThePageLeftOut() {
        let row = { (type: FollowTargetType, picture: String?) in
            FollowRow(targetType: type, targetId: "h", name: "Church of Saint Joseph", kind: nil,
                      picture: picture, pictureKind: picture == nil ? nil : "photo")
        }
        let mass = "https://x/mass.jpg", cover = URL(string: "https://x/mass.jpg")
        let shows = EventHostRow.showsPhoto
        XCTAssertTrue(shows(row(.place, mass), nil), "a place's photo, as before")
        XCTAssertFalse(shows(row(.place, mass), cover), "the cover the page left out: the letter")
        XCTAssertTrue(shows(row(.place, "https://x/bakery.jpg"), cover), "a co-host's own photo still shows")
        XCTAssertFalse(shows(row(.place, nil), nil), "no picture: the letter")
        XCTAssertTrue(shows(row(.profile, nil), cover), "a person keeps their picture, or the blank one")
    }

    func testAFlyersPageShowsTheFlyerAlone() {
        var flyer = FeedCardItem({ var e = self.event(imageUrl: nil)
            e.placePicture = PlacePicture(url: Self.photoURL, kind: .photo, whole: true); return e }())
        flyer.placeMore = [.placePhoto(Self.url("park"), credit: nil)]
        XCTAssertTrue(flyer.whole)
        XCTAssertEqual(flyer.photos().compactMap(\.url), [Self.photoURL], "it doesn't swipe to the place's photo")
        XCTAssertEqual(flyer.photos(failed: [Self.photoURL]).compactMap(\.url), [Self.url("park")],
                       "a flyer that fails gives way to the place's photo")
    }

    /// A flyer already says what it is, so its card sets no title of ours; a lineup's flyer names other Events too, so
    /// its title stays (BP app town-feed 82).
    func testAFlyerThatSaysItDropsTheTitleButALineupKeepsIt() {
        let card = { (whole: Bool, lineup: Bool) in
            FeedCardItem({ var e = self.event(imageUrl: nil)
                e.placePicture = PlacePicture(url: Self.photoURL, kind: .photo, whole: whole, lineup: lineup); return e }())
        }
        XCTAssertTrue(card(true, false).flyerSaysIt, "Banff's poster says Banff Mountain Film Festival")
        XCTAssertFalse(card(true, true).flyerSaysIt, "Bad Habit's week of Events: the title says which one")
        XCTAssertFalse(card(false, false).flyerSaysIt, "a photo keeps its title")
    }

    /// An exhibit's page swipes through its pieces, then its flyer (BP app event-photos 25; town-feed 59 for the flyer).
    /// One that fails to load leaves the set; one picture alone doesn't swipe.
    func testAnExhibitsPageSwipesThroughItsPiecesThenItsFlyer() {
        let own = Self.url("horse"), flyer = Self.url("flyer")
        let pieces = ["coat", "hands"].map { FeedCardImageSource.placePhoto(Self.url($0), credit: "Chloe Briggs") }
        let pages = { (own: URL?, pieces: [FeedCardImageSource], flyer: URL?, failed: Set<URL>) in
            EventPage.heroPages(own: own.map { .eventPhoto($0) }, pieces: pieces, flyer: flyer, failed: failed)
        }

        XCTAssertEqual(pages(own, pieces, flyer, []).map(\.url), [own, Self.url("coat"), Self.url("hands"), flyer])
        XCTAssertEqual(pages(own, pieces, flyer, []).map(\.flyer), [false, false, false, true], "the flyer comes last, whole")
        XCTAssertEqual(pages(own, pieces, nil, []).last?.picture.attribution, "Chloe Briggs", "a piece keeps its credit")
        XCTAssertEqual(pages(own, pieces, nil, [Self.url("coat")]).map(\.url), [own, Self.url("hands")],
                       "a piece that fails leaves the set")
        XCTAssertEqual(pages(own, [], flyer, []).map(\.url), [own, flyer], "an own photo and its flyer, as before")
        XCTAssertEqual(pages(own, [], nil, []).count, 0, "one picture doesn't swipe")
        XCTAssertEqual(pages(own, pieces, flyer, [Self.url("coat"), Self.url("hands"), flyer]).count, 0)
        XCTAssertEqual(pages(nil, pieces, flyer, []).count, 0, "no own photo: no set")
        XCTAssertEqual(pages(own, pieces, flyer, [own]).map(\.url), [Self.url("coat"), Self.url("hands"), flyer],
                       "its first piece fails: the next leads")
        XCTAssertEqual(pages(own, pieces + [.eventPhoto(own)], nil, []).map(\.url), [own, Self.url("coat"), Self.url("hands")],
                       "each picture once")
        XCTAssertEqual(pages(own, [], flyer, [own]).count, 0, "only the flyer left: it shows alone")
    }

    /// Where the hero rests between two pages, for its height, its colour and its dots: the page on the left and how
    /// far toward the next, never past either end.
    func testTheSwipeReadsAsAPageAndHowFarTowardTheNext() {
        let at = { (x: CGFloat, count: Int) in EventPage.between(x, count: count) }
        XCTAssertEqual(at(0, 3).page, 0)
        XCTAssertEqual(at(1.25, 3).page, 1)
        XCTAssertEqual(at(1.25, 3).toward, 0.25, accuracy: 0.0001)
        XCTAssertEqual(at(2, 3).page, 1, "on the last page: the one before it, all the way across")
        XCTAssertEqual(at(2, 3).toward, 1, accuracy: 0.0001)
        XCTAssertEqual(at(-0.3, 3).toward, 0, accuracy: 0.0001, "a rubber band past the first stays on it")
        XCTAssertEqual(at(2.4, 3).toward, 1, accuracy: 0.0001, "and past the last on it")
    }

    func testAPictureThatFailsToLoadGivesWayToTheNext() {
        let event = FeedCardImageSource.eventPhoto(Self.photoURL)
        let venue = FeedCardImageSource.placePhoto(Self.url("park"), credit: "Ada Lovelace")
        let page = EventPage.self

        XCTAssertEqual(page.photoList(event: event, venue: [venue], failed: [Self.photoURL]), [venue],
                       "the place's photo takes its place, never a hole")
        XCTAssertEqual(page.photoList(event: event, venue: [.placePhoto(Self.photoURL, credit: "Ada")],
                                      failed: [Self.photoURL]), [],
                       "the same picture under another name has failed too")
        XCTAssertEqual(page.photoList(event: event, venue: [], failed: [Self.photoURL]), [],
                       "nothing loaded, no hero")
    }

    /// A full-width picture (420.33 pt on iPhone Air) asks for the same decode as a 420 pt card, so the photo is
    /// decoded once and cached once.
    func testThePageHeroSharesItsCardsDecodeWidth() {
        XCTAssertEqual(FeedCardURLPhoto.pixelWidth(points: 420 + 1.0 / 3, scale: 3), 1260)
        XCTAssertEqual(FeedCardURLPhoto.pixelWidth(points: 420, scale: 3), 1260)
        XCTAssertEqual(FeedCardURLPhoto.pixelWidth(points: 32, scale: 3), 96, "an avatar is unchanged")
    }

    /// A photo decodes to fill its frame's height too, never past its own size: by width alone the Grey
    /// Face Rescue photo (1600 x 1067) came out 1206 x 804 for the Event page's 1206 x 1230 px top, and was
    /// stretched 1.53 times (BP app event-photo-sharp).
    func testAPhotoDecodesToFillItsFrame() {
        let photo = CGSize(width: 1600, height: 1067)
        XCTAssertEqual(FeedCardURLPhoto.decodeSide(image: photo, box: CGSize(width: 1206, height: 1230)), 1600,
                       "the Event page's top takes the whole photo")
        XCTAssertEqual(FeedCardURLPhoto.decodeSide(image: photo, box: CGSize(width: 1206, height: 804)), 1206,
                       "a card of the photo's own shape decodes at its width, as before")
        XCTAssertEqual(FeedCardURLPhoto.decodeSide(image: photo, box: CGSize(width: 96, height: 96)), 144,
                       "a round face covers its circle")
        XCTAssertEqual(FeedCardURLPhoto.decodeSide(image: .zero, box: CGSize(width: 1206, height: 1230)), 1230,
                       "a file that doesn't say its size decodes at the frame's long side")
        XCTAssertEqual(FeedCardURLPhoto.decodeSide(image: CGSize(width: 1000, height: 2000),
                                                   box: CGSize(width: 1206, height: 804), fit: true), 804,
                       "a tall flyer shown whole fits the card's height, no bigger")
    }

    /// An Event page's picture is a card 20 pt in from each side (BP app card-opens-luma 01): a photo keeps its own
    /// shape between 1.91:1 and 4:5; a flyer never crops, full width up to 4:5 tall, narrower and centred past it.
    func testThePictureIsACardOfItsOwnShape() {
        XCTAssertEqual(EventLook.card(aspect: 4.0 / 3, flyer: false, width: 402), CGSize(width: 362, height: 271.5))
        XCTAssertEqual(EventLook.card(aspect: 3, flyer: false, width: 402).height, 362 / 1.91, accuracy: 0.01,
                       "a panorama crops to 1.91:1")
        XCTAssertEqual(EventLook.card(aspect: 0.5, flyer: false, width: 402), CGSize(width: 362, height: 452.5),
                       "a tall photo crops to 4:5")
        XCTAssertEqual(EventLook.card(aspect: 0.8, flyer: true, width: 402), CGSize(width: 362, height: 452.5),
                       "a 4:5 flyer fills the width")
        XCTAssertEqual(EventLook.card(aspect: 0.5, flyer: true, width: 402), CGSize(width: 226.25, height: 452.5),
                       "a taller flyer stays whole, narrower")
        XCTAssertEqual(EventLook.card(aspect: 2, flyer: true, width: 402), CGSize(width: 362, height: 181),
                       "a wide flyer stays whole too")
        XCTAssertEqual(EventLook.card(aspect: 0, flyer: false, width: 402), CGSize(width: 362, height: 362),
                       "no shape yet: square")
    }

    /// A photo stretched past 1.10 times to fill the Event page's top shows whole, as a flyer (Jesse, 2026-11-17).
    func testAPhotoTooSmallForTheTopShowsWhole() {
        let top = CGSize(width: 402, height: 410)
        XCTAssertTrue(EventPage.tooSmall(aspect: 1600.0 / 1067, height: 1067, frame: top, scale: 3),
                      "1600 x 1067 is stretched 1.15 times")
        XCTAssertFalse(EventPage.tooSmall(aspect: 2000.0 / 1333, height: 1333, frame: top, scale: 3),
                       "2000 x 1333 fills it")
        XCTAssertFalse(EventPage.tooSmall(aspect: 1.5, height: 1130, frame: top, scale: 3),
                       "1.09 times still fills")
        XCTAssertTrue(EventPage.tooSmall(aspect: 0.8, height: 1250, frame: top, scale: 3),
                      "a tall one 1000 px wide is stretched 1.21 times across")
    }

    /// A photo fills its frame around where the eye goes (photo-focus): a face near a tall photo's
    /// top moves the photo down as far as its edge allows; the centre, and a photo already the
    /// frame's shape, move nothing.
    func testAPhotoFillsItsFrameAroundItsFocus() {
        // A 1000 × 2000 photo fills the 393 × 303 hero at 0.393: 393 × 786, 241.5 pt spare above and below.
        let tall = CGSize(width: 1000, height: 2000), hero = CGSize(width: 393, height: 303)
        XCTAssertEqual(FeedCardURLPhoto.offset(image: tall, box: hero, focus: .center), .zero)
        XCTAssertEqual(FeedCardURLPhoto.offset(image: tall, box: hero, focus: UnitPoint(x: 0.5, y: 0.3)).height,
                       157.2, accuracy: 0.001)
        XCTAssertEqual(FeedCardURLPhoto.offset(image: tall, box: hero, focus: .top).height, 241.5, accuracy: 0.001,
                       "never past the photo's top edge")
        XCTAssertEqual(FeedCardURLPhoto.offset(image: tall, box: hero, focus: UnitPoint(x: 0.9, y: 0.5)).width, 0,
                       "no room sideways")
        XCTAssertEqual(FeedCardURLPhoto.offset(image: hero, box: hero, focus: .topLeading), .zero)
    }

    /// Faces keep their own room in the photo cache (codebase-health 18): 13 photos and 50 faces,
    /// oldest first, drop the oldest photo and the two oldest faces, and nothing else.
    func testFacesAndPhotosEachKeepTheirNewest() {
        let sizes = Array(repeating: 1260, count: 25) + Array(repeating: 96, count: 50)
        XCTAssertEqual(FeedCardImageLoader.overflow(sizes).sorted(), [0, 25, 26])
        XCTAssertEqual(FeedCardImageLoader.overflow(Array(repeating: 288, count: 48)), [], "a 96 pt profile photo is a face")
        XCTAssertEqual(FeedCardImageLoader.overflow(Array(repeating: 1260, count: 24) + [96]), [])
        // A smaller photo counts for its share of a full one (BP app tab-lag 03): 27 Around town tiles at 400 px
        // and 21 full photos all stay; a 22nd full photo drops the oldest.
        XCTAssertEqual(FeedCardImageLoader.overflow(Array(repeating: 400, count: 27) + Array(repeating: 1260, count: 21)), [])
        XCTAssertEqual(FeedCardImageLoader.overflow([1260] + Array(repeating: 400, count: 27) + Array(repeating: 1260, count: 21)), [0])
    }

    /// Leaving keeps the six newest photos, for what coming back draws, and every face.
    func testLeavingKeepsTheNewestPhotosAndEveryFace() {
        let sizes = [96] + Array(repeating: 1260, count: 8) + [96]
        XCTAssertEqual(FeedCardImageLoader.droppedOnLeaving(sizes).sorted(), [1, 2])
        XCTAssertEqual(FeedCardImageLoader.droppedOnLeaving(Array(repeating: 1260, count: 6)), [])
        XCTAssertEqual(FeedCardImageLoader.droppedOnLeaving(Array(repeating: 96, count: 50)), [])
    }

    /// A photo on screen stays findable whatever the cache let go of, one bitmap per view: a page's big
    /// copy leaving keeps the card's small one (place-photos 10).
    func testAPhotoOnScreenStaysFindable() throws {
        func bitmap(_ side: Int) throws -> CGImage {
            let context = try XCTUnwrap(CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                                  space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            return try XCTUnwrap(context.makeImage())
        }
        let loader = FeedCardImageLoader.shared
        let url = URL(string: "https://x.supabase.co/places/test-\(UUID().uuidString).webp")!
        let card = try bitmap(4), page = try bitmap(8)
        XCTAssertNil(loader.largest(for: url))
        loader.showing(url, card)
        loader.showing(url, page)
        XCTAssertTrue(loader.largest(for: url) === page)
        loader.gone(url, page)
        XCTAssertTrue(loader.largest(for: url) === card)
        loader.gone(url, card)
        XCTAssertNil(loader.largest(for: url))
    }

    func testCounterShowsOnlyForTwoOrMorePhotos() {
        let page = EventPage.self

        XCTAssertNil(page.counterText(page: 0, count: 0))
        XCTAssertNil(page.counterText(page: 0, count: 1), "one photo has nothing to count")
        XCTAssertEqual(page.counterText(page: 0, count: 2), "1/2")
        XCTAssertEqual(page.counterText(page: 1, count: 3), "2/3")
    }

    /// A found event links its page under About as the Business page links: Facebook and Instagram
    /// by name, a site by its own, and no row for a neighbour's event (Jesse, 2026-10-27).
    func testFoundPageLinkRow() {
        let page = EventPage.self
        let row = { (s: String) in page.sourceLink(URL(string: s)) }

        XCTAssertEqual(row("https://www.milkandhoneyciders.com/events")?.text, "milkandhoneyciders.com")
        XCTAssertEqual(row("https://www.milkandhoneyciders.com/events")?.url.absoluteString,
                       "https://www.milkandhoneyciders.com/events", "opens the page it was found on")
        XCTAssertEqual(row("https://www.facebook.com/Wanderingcowicecream/posts/1")?.text, "Facebook")
        XCTAssertEqual(row("https://www.instagram.com/p/De-oNqKjGq5/")?.glyph, "camera")
        XCTAssertNil(page.sourceLink(nil))
        XCTAssertNil(row("mailto:a@b.c"))
    }

    func testEmptyFieldsHideTheirRows() {
        let page = EventPage.self

        XCTAssertNil(page.aboutText(nil))
        XCTAssertNil(page.aboutText(" \n\t "), "whitespace is not an About")
        XCTAssertEqual(page.aboutText("  Bring a chair.\n"), "Bring a chair.")
        XCTAssertEqual(page.aboutText("A liver feed.", lineup: "Sal's Bar & Grill"),
                       "Part of Sal's Bar & Grill's lineup\n\nA liver feed.", "a lineup's Event says what it is part of")
        XCTAssertEqual(page.aboutText(nil, lineup: "Bad Habit Brewing"), "Part of Bad Habit Brewing's lineup",
                       "the line alone without a description")
        XCTAssertEqual(page.aboutText(nil, lineup: "St. Johns"), "Part of St. Johns' lineup")
        XCTAssertEqual(page.aboutText("Trivia.", lineup: " "), "Trivia.", "no host, no line")
        XCTAssertEqual(EventLook.blend(0x000000, 0xFF8040, 0.5), 0x804020, "the page's colour halfway through the swipe")
        XCTAssertEqual(EventLook.blend(0x102030, 0xFFFFFF, 0), 0x102030)
        XCTAssertEqual(EventLook.blend(0x102030, 0xFFFFFF, 2), 0xFFFFFF, "a rubber-band past the flyer stays its colour")

        XCTAssertNil(page.categoryText(nil))
        XCTAssertNil(page.categoryText(.other), "never an Other row")
        XCTAssertEqual(page.categoryText(.outdoors), "Outdoors")

        XCTAssertEqual(page.placeText(FeedCardItem(event(imageUrl: nil))), "Millstream Park")
        XCTAssertNil(page.placeText(FeedCardItem(event(imageUrl: nil, location: nil))), "no location, no pill")
        XCTAssertNil(page.placeText(FeedCardItem(event(imageUrl: nil, location: "  "))))
    }

    /// The price line (inside-cards 14): one line under the place when a source says what it costs, as words;
    /// nothing when unknown, never a placeholder.
    func testThePriceLineShowsOnlyWhenKnown() {
        let page = EventPage.self
        XCTAssertEqual(page.priceLine(ages: nil, price: "$22, $20 seniors, $15 students"), ["$22, $20 seniors, $15 students"])

        var priced = event(imageUrl: nil)
        priced.price = "$5 at the door"
        XCTAssertEqual(FeedCardItem(priced).price, "$5 at the door", "the card carries it to the page")
        XCTAssertNil(FeedCardItem(event(imageUrl: nil)).price)
    }

    /// Who it's for by age leads the price line, like a LEGO box's "18+" (inside-cards 30): "21+ | $15", the age
    /// alone with no price, the price alone with no age, nothing with neither. Never a placeholder.
    func testTheAgeLeadsThePriceLine() {
        let page = EventPage.self
        XCTAssertEqual(page.priceLine(ages: "21+", price: "$15 a packet, 11 games"), ["21+", "$15 a packet, 11 games"])
        XCTAssertEqual(page.priceLine(ages: "Ages 6–14", price: nil), ["Ages 6–14"])
        XCTAssertEqual(page.priceLine(ages: " ", price: " Free\n"), ["Free"], "blank is unknown")
        XCTAssertEqual(page.priceLine(ages: nil, price: nil), [])

        var aged = event(imageUrl: nil)
        aged.ages = "10+"
        XCTAssertEqual(FeedCardItem(aged).ages, "10+", "the card carries it to the page")
        XCTAssertNil(FeedCardItem(event(imageUrl: nil)).ages)
    }

    /// The card sends who it's for by age (`private.event_cards`, inside-cards 30); a card from before the field says none.
    func testTheCardCarriesTheAge() throws {
        let card = """
        {"id":"e1","title":"Better With Age Bash","event_date":"2027-04-09","start_time":"5:30 PM",
         "location":"River's Edge","image_url":null,"category":null,"club_name":null,"source_name":"Grey Face Rescue",
         "end_at":null,"all_day":false,"created_at":"2026-10-01T12:00:00+00:00","going_count":0,"going":false,
         "heart_count":0,"hearted":false,"cancelled":false,"place_picture":null,"host_picture":null,"description":null,
         "price":null,"ages":"21+","what":null,"source_url":null,"game":null,"friends_going":[],"live_kind":true,
         "recurrence":null}
        """
        XCTAssertEqual(try Supabase.decode(Data(card.utf8), as: UpcomingEvent.self).ages, "21+")
        let before = card.replacingOccurrences(of: #""ages":"21+","#, with: "")
        XCTAssertNil(try Supabase.decode(Data(before.utf8), as: UpcomingEvent.self).ages)
    }

    /// The card sends the price (`private.event_cards`, inside-cards 14); a card from before the field says none.
    func testTheCardCarriesThePrice() throws {
        let card = """
        {"id":"e1","title":"Christmas at Saint John's","event_date":"2026-12-04","start_time":"7:30 PM",
         "location":"Abbey Church","image_url":null,"category":"music_arts","club_name":null,
         "source_name":"CSB SJU Campus Events","end_at":null,"all_day":false,"created_at":"2026-10-01T12:00:00+00:00",
         "going_count":0,"going":false,"heart_count":0,"hearted":false,"cancelled":false,"place_picture":null,
         "host_picture":null,"description":"The colleges' holiday tradition.","price":"$22, $20 seniors, $15 students",
         "what":"Concert","source_url":null,"game":null,"friends_going":[],"live_kind":true,"recurrence":null}
        """
        XCTAssertEqual(try Supabase.decode(Data(card.utf8), as: UpcomingEvent.self).price, "$22, $20 seniors, $15 students")
        let before = card.replacingOccurrences(of: #""price":"$22, $20 seniors, $15 students","#, with: "")
        XCTAssertNil(try Supabase.decode(Data(before.utf8), as: UpcomingEvent.self).price)
    }

    /// The last day to sign up (watch-every-place 51): "Sign up by" its day through that day, then "Sign-up closed";
    /// its year past six months off; nothing when no source says.
    func testTheSignUpLineSaysTheLastDayThenClosed() {
        let page = EventPage.self
        let dec1 = Town.midnight("2026-12-01")!.addingTimeInterval(12 * 3600)
        XCTAssertEqual(page.signupLine("2026-12-03", now: dec1), "Sign up by Thu, Dec 3")
        XCTAssertEqual(page.signupLine("2026-12-03", now: Town.midnight("2026-12-03")!.addingTimeInterval(23 * 3600)),
                       "Sign up by Thu, Dec 3", "open all its last day")
        XCTAssertEqual(page.signupLine("2026-12-03", now: Town.midnight("2026-12-04")!), "Sign-up closed")
        XCTAssertEqual(page.signupLine("2027-08-02", now: dec1), "Sign up by Mon, Aug 2, 2027")
        XCTAssertNil(page.signupLine(nil, now: dec1))
        XCTAssertNil(page.signupLine("soon", now: dec1), "a date it can't read shows nothing")

        var bingo = event(imageUrl: nil)
        bingo.signupBy = "2026-12-03"
        XCTAssertEqual(FeedCardItem(bingo).signupBy, "2026-12-03", "the card carries it to the page")
    }

    /// A game's Tickets row (watch-every-place 51): the ticket site's words after "Tickets", "Free" alone, none when unknown.
    func testTheTicketsRowSaysThePrice() {
        let page = EventPage.self
        XCTAssertEqual(page.ticketLine("From $7"), "Tickets from $7")
        XCTAssertEqual(page.ticketLine("Free to $10"), "Tickets free to $10")
        XCTAssertEqual(page.ticketLine("$10"), "Tickets $10")
        XCTAssertEqual(page.ticketLine("Free"), "Free")
        XCTAssertNil(page.ticketLine(nil))
        XCTAssertNil(page.ticketLine(" "))
    }

    /// The card sends the last day to sign up (`private.event_cards`, watch-every-place 51); a card from before says none.
    func testTheCardCarriesTheSignUpDay() throws {
        let card = """
        {"id":"e1","title":"Seniors Christmas Bingo","event_date":"2026-12-10","start_time":"12 PM",
         "location":"Fire Hall","image_url":null,"category":null,"club_name":null,"source_name":"City of St. Joseph",
         "end_at":null,"all_day":false,"created_at":"2026-10-01T12:00:00+00:00","going_count":0,"going":false,
         "heart_count":0,"hearted":false,"cancelled":false,"place_picture":null,"host_picture":null,"description":null,
         "price":"$20","ages":"Older adults","signup_by":"2026-12-03","what":null,"source_url":null,"game":null,
         "friends_going":[],"live_kind":true,"recurrence":null}
        """
        XCTAssertEqual(try Supabase.decode(Data(card.utf8), as: UpcomingEvent.self).signupBy, "2026-12-03")
        let before = card.replacingOccurrences(of: #""signup_by":"2026-12-03","#, with: "")
        XCTAssertNil(try Supabase.decode(Data(before.utf8), as: UpcomingEvent.self).signupBy)
    }

    /// The day row (event-page-formats 06): the day in full over its hours, the end only when the
    /// Event gives one; its year only past six months; days it runs over, and words we can't read.
    func testTheDayRowSaysTheDayInFullOverItsHours() {
        let page = EventPage.self
        let now = Town.midnight("2026-10-30")!.addingTimeInterval(12 * 3600)
        let nov30 = Town.midnight("2026-11-30")!
        var item = FeedCardItem(event(imageUrl: nil))
        item.eventDate = "2026-11-30"
        let lines = { page.dayLines(item, now: now) }

        item.startTime = "4:30 PM"
        XCTAssertEqual(lines(), .init(first: "Monday, November 30", second: "4:30 PM"), "no end given, no end said")
        item.endAt = nov30.addingTimeInterval(18 * 3600)
        XCTAssertEqual(lines(), .init(first: "Monday, November 30", second: "4:30 – 6 PM"))
        XCTAssertEqual(lines()?.spoken, "Monday, November 30, 4:30 to 6 PM")
        item.startTime = "11 AM"
        item.endAt = nov30.addingTimeInterval(13 * 3600)
        XCTAssertEqual(lines()?.second, "11 AM – 1 PM")
        item.startTime = "9 PM"
        item.endAt = nov30.addingTimeInterval(25 * 3600)
        XCTAssertEqual(lines()?.second, "9 PM – 1 AM", "past midnight is still that night")
        item.startTime = "7 PM"
        item.endAt = nov30.addingTimeInterval((48 + 21) * 3600)
        XCTAssertEqual(lines()?.second, "7 PM until Wednesday, December 2")
        item.startTime = "10 AM"
        item.endAt = Town.midnight("2026-12-03")
        XCTAssertEqual(lines()?.second, "10 AM until Wednesday, December 2",
                       "an end before 6 AM is the night before, as the calendar's chip (data-audit 09)")
        item.startTime = "12 AM"
        item.endAt = Town.midnight("2026-12-01")
        XCTAssertEqual(lines()?.second, "Open 24 hours", "a lock-in from midnight to midnight is one day, never until itself")

        item.startTime = "after dark"
        item.endAt = nil
        XCTAssertEqual(lines(), .init(first: "Monday, November 30", second: "after dark"), "as written")
        item.startTime = nil
        item.allDay = true
        XCTAssertEqual(lines(), .init(first: "Monday, November 30"), "all day: the day alone")
        item.eventDate = "2026-11-16"
        item.endAt = Town.midnight("2026-11-26")
        XCTAssertEqual(lines(), .init(first: "Monday, November 16", second: "Until Wednesday, November 25"))

        item.eventDate = "2027-06-01"
        item.endAt = nil
        XCTAssertEqual(lines()?.first, "Tuesday, June 1, 2027")
    }

    /// The repeat left the card's small line for the day row, after the hours (BP app inside-cards 11).
    func testTheDayRowSaysHowItRepeatsAfterItsHours() {
        let now = Town.midnight("2026-11-01")!
        var repeating = event(imageUrl: nil)
        repeating.recurrence = "Every Sunday"
        var item = FeedCardItem(repeating)
        item.eventDate = "2026-11-08"
        item.startTime = "9 AM"
        XCTAssertEqual(EventPage.dayLines(item, now: now), .init(first: "Sunday, November 8", second: "9 AM · Every Sunday"))
        item.startTime = nil
        item.allDay = true
        XCTAssertEqual(EventPage.dayLines(item, now: now), .init(first: "Sunday, November 8", second: "Every Sunday"),
                       "no hours: the repeat alone")
    }

    /// The no-photo page's circle (inside-cards 37): the host's logo, else their photo, else none (just the date tile).
    func testTheNoPhotoPageShowsTheHostsLogoElseTheirPhotoElseNoCircle() {
        var withLogo = event(imageUrl: nil)
        withLogo.placePicture = PlacePicture(url: Self.url("sals"), kind: .logo, hue: 7)
        guard case .logo? = EventPage.face(FeedCardItem(withLogo)) else { return XCTFail("a logo goes in the circle") }

        var person = FeedCardItem(event(imageUrl: nil))
        person.hostAvatar = Self.url("ana")
        guard case .photo(let url)? = EventPage.face(person) else { return XCTFail("a host's photo goes in the circle") }
        XCTAssertEqual(url, Self.url("ana"))

        XCTAssertNil(EventPage.face(FeedCardItem(event(imageUrl: nil))), "a host with no picture: no circle")

        var both = FeedCardItem(withLogo)
        both.hostAvatar = Self.url("ana")
        guard case .photo? = EventPage.face(both) else { return XCTFail("the host's own picture before its place's logo") }
    }

    /// The no-photo page's circle is the host its card's mark shows and a tap opens (codebase-health-3 25), not the
    /// picture found by the card's source name.
    func testTheNoPhotoPagesCircleIsTheHostItOpens() {
        var item = FeedCardItem(event(imageUrl: nil))
        item.hostName = "Jindo Music Bingo"
        item.host = FollowRow(targetType: .place, targetId: "h", name: "Bad Habit Brewing", kind: nil,
                              picture: Self.url("bad-habit").absoluteString, pictureKind: "logo")
        guard case .logo(let logo)? = EventPage.face(item) else { return XCTFail("the host's logo goes in the circle") }
        XCTAssertEqual(logo.url, Self.url("bad-habit"))

        item.hostPicture = PlacePicture(url: Self.url("jindo"), kind: .logo)
        guard case .logo(let still)? = EventPage.face(item) else { return XCTFail("still a logo") }
        XCTAssertEqual(still.url, Self.url("bad-habit"), "the host it opens, not the one found by the source's name")
    }

    /// The no-photo page's ground (inside-cards 39): its picture's colour at Apple Music's darkness, a grey giving Apple's
    /// own #484848 over #616161; with no picture, the host's own of two colours, the same every time.
    func testTheNoPhotoPageTakesItsHostsColourAtAppleMusicsDarkness() {
        XCTAssertEqual(EventLook.musicGround(EventLook.grey), .init(top: 0x484848, low: 0x616161), "a grey is Apple Music's")
        XCTAssertEqual(EventLook.musicGround(0x618DBE), .init(top: 0x304760, low: 0x465F7C), "the blue, as the mock's school")
        let host = EventLook.fade(for: "Lake Wobegon Trailhead")
        XCTAssertTrue(EventLook.fades.contains(host))
        XCTAssertEqual(EventLook.fade(for: "Lake Wobegon Trailhead"), host, "the same host, the same colour")
        XCTAssertEqual(Set(["City Hall", "Lake Wobegon Trailhead", "Joetown", "Bad Habit", "Krewe"].map(EventLook.fade(for:))),
                       Set(EventLook.fades), "hosts get both colours")
    }

    /// The date on the no-photo page's tile (inside-cards 39), Apple Music's "Dec" over "16".
    func testTheDateTileIsTheMonthOverTheDay() {
        var item = FeedCardItem(event(imageUrl: nil))
        item.eventDate = "2026-12-04"
        XCTAssertEqual(EventPage.dateTile(item)?.month, "Dec")
        XCTAssertEqual(EventPage.dateTile(item)?.day, "4")
        item.eventDate = nil
        XCTAssertNil(EventPage.dateTile(item), "no day: no tile")
    }

    /// A Friends Event's date line ends with the Friends mark, as its Town card's time line, and VoiceOver says
    /// "Friends only" after the day and hours; a Public Event's is its words alone (BP app backlog 113).
    func testAFriendsEventsDateLineSaysFriends() {
        let line = "Thu, Nov 19 · 6 – 8 PM"
        XCTAssertEqual(WhenWords.words(line, friends: false), Text(line), "a Public Event shows nothing new")
        XCTAssertNotEqual(WhenWords.words(line, friends: true), Text(line))
        XCTAssertEqual(WhenWords.spoken("Thu, Nov 19, 6 to 8 PM", friends: true), "Thu, Nov 19, 6 to 8 PM, Friends only")
        XCTAssertEqual(WhenWords.spoken("Thu, Nov 19, 6 to 8 PM", friends: false), "Thu, Nov 19, 6 to 8 PM")
    }

    /// The Event page's one date line (inside-cards 17): the short day, its hours, then the repeat, as
    /// Apple Invites writes "Sat, 8 Feb, 6:00–8:00 PM".
    func testTheDateLineIsOneLine() {
        let now = Town.midnight("2026-11-01")!
        let nov19 = Town.midnight("2026-11-19")!
        var item = FeedCardItem(event(imageUrl: nil))
        item.eventDate = "2026-11-19"
        item.startTime = "6 PM"
        item.endAt = nov19.addingTimeInterval(20 * 3600)
        XCTAssertEqual(EventPage.dateLine(item, now: now)?.oneLine, "Thu, Nov 19 · 6 – 8 PM")
        XCTAssertEqual(EventPage.dateLine(item, now: now)?.spoken, "Thu, Nov 19, 6 to 8 PM")

        var repeating = event(imageUrl: nil)
        repeating.recurrence = "Every Sunday"
        var sunday = FeedCardItem(repeating)
        sunday.eventDate = "2026-11-08"
        sunday.startTime = "9 AM"
        XCTAssertEqual(EventPage.dateLine(sunday, now: now)?.oneLine, "Sun, Nov 8 · 9 AM · Every Sunday")
        sunday.startTime = nil
        sunday.allDay = true
        XCTAssertEqual(EventPage.dateLine(sunday, now: now)?.oneLine, "Sun, Nov 8 · Every Sunday", "no hours: the day, then the repeat")

        item.startTime = "after dark"
        item.endAt = nil
        XCTAssertEqual(EventPage.dateLine(item, now: now)?.oneLine, "Thu, Nov 19 · after dark", "as written")
        item.startTime = nil
        item.allDay = true
        XCTAssertEqual(EventPage.dateLine(item, now: now)?.oneLine, "Thu, Nov 19", "all day: the day alone")
        item.endAt = Town.midnight("2026-11-26")
        XCTAssertEqual(EventPage.dateLine(item, now: now)?.oneLine, "Thu, Nov 19, until Wednesday, November 25")
        item.eventDate = "2027-06-01"
        item.endAt = nil
        XCTAssertEqual(EventPage.dateLine(item, now: now)?.oneLine, "Tue, Jun 1, 2027", "the year past six months off")
    }

    /// The Attend bar's day over its time while nobody's going (inside-cards 18), as the approved mock's "Thu, Nov 19"
    /// over "6 – 8 PM": the date line's words with no repeat (the line above says it), every day short to fit.
    func testTheBarsDayIsOverItsTime() {
        let now = Town.midnight("2026-11-01")!
        let nov19 = Town.midnight("2026-11-19")!
        var repeating = event(imageUrl: nil)
        repeating.recurrence = "Every Thursday"
        var item = FeedCardItem(repeating)
        item.eventDate = "2026-11-19"
        item.startTime = "6 PM"
        item.endAt = nov19.addingTimeInterval(20 * 3600)
        XCTAssertEqual(EventPage.barDay(item, now: now), .init(first: "Thu, Nov 19", second: "6 – 8 PM"), "no repeat")
        item.endAt = nil
        XCTAssertEqual(EventPage.barDay(item, now: now), .init(first: "Thu, Nov 19", second: "6 PM"), "no end: the start")
        item.startTime = "after dark"
        XCTAssertEqual(EventPage.barDay(item, now: now), .init(first: "Thu, Nov 19", second: "after dark"), "as written")
        item.startTime = nil
        item.allDay = true
        XCTAssertEqual(EventPage.barDay(item, now: now), .init(first: "Thu, Nov 19"), "all day: the day alone")
        item.endAt = Town.midnight("2026-11-26")
        XCTAssertEqual(EventPage.barDay(item, now: now), .init(first: "Thu, Nov 19", second: "until Wed, Nov 25"),
                       "over days: its last day short too")
        item.eventDate = "2027-06-01"
        item.endAt = nil
        XCTAssertEqual(EventPage.barDay(item, now: now), .init(first: "Tue, Jun 1, 2027"), "the year past six months off")
    }

    /// The page's colour is its picture's most common colourful hue, weighted by saturation squared: greys,
    /// near-blacks, near-whites and see-through pixels don't count, and a picture with no colour is grey.
    func testThePageTakesItsPicturesMostCommonColourfulHue() {
        func pixels(_ colours: [(UInt32, Int, UInt8)]) -> [UInt8] {
            colours.flatMap { rgb, count, alpha in
                Array(repeating: [UInt8(rgb >> 16 & 0xFF), UInt8(rgb >> 8 & 0xFF), UInt8(rgb & 0xFF), alpha], count: count).flatMap { $0 }
            }
        }
        // Mostly a dull blue (saturation 0.43, so each pixel counts 0.18), with a seventh as many fully saturated
        // reds (each counts 1): the blue's count carries it. Greys never count, however many.
        let sky = EventLook.dominant(pixels: pixels([(0x4060A0, 700, 255), (0xFF2020, 100, 255), (0x808080, 2000, 255)]))
        XCTAssertEqual(sky >> 16 & 0xFF, 0x40)
        XCTAssertEqual(sky & 0xFF, 0xA0)
        // Saturated reds a quarter as many as a pale blue win: 0.9² against 0.3².
        let red = EventLook.dominant(pixels: pixels([(0x8090A0, 400, 255), (0xE02020, 150, 255)]))
        XCTAssertEqual(red >> 16 & 0xFF, 0xE0)
        XCTAssertEqual(EventLook.dominant(pixels: pixels([(0x808080, 100, 255), (0x101010, 100, 255), (0xF8F8F8, 100, 255)])),
                       EventLook.grey, "no colourful hue: grey")
        XCTAssertEqual(EventLook.dominant(pixels: pixels([(0xFF2020, 100, 20), (0x2020FF, 10, 255)])) & 0xFF, 0xFF,
                       "see-through pixels don't count")
        XCTAssertEqual(EventLook.dominant(pixels: []), EventLook.grey)

        XCTAssertGreaterThan(EventLook.brightness(pixels: pixels([(0xF0F0F0, 10, 255)])), EventLook.pale, "a pale picture")
        XCTAssertLessThan(EventLook.brightness(pixels: pixels([(0x203040, 10, 255), (0xFFFFFF, 10, 0)])), EventLook.pale,
                          "a dark one, its see-through pixels not counted")
    }

    /// White reads on the page's top colour at 5 to 1 or better for every hue (Apple's measures 2.7; Jesse
    /// agreed to darker), the colours go darker down the page, the lines' tint is light, and a grey stays grey.
    func testWhiteReadsOnEveryPageColour() {
        for hue in stride(from: 0.0, to: 360, by: 10) {
            let (r, g, b) = Hue.hslToRGB(hue, 100, 50)
            let rgb = UInt32(r * 255) << 16 | UInt32(g * 255) << 8 | UInt32(b * 255)
            let wash = EventLook.wash(rgb)
            XCTAssertGreaterThanOrEqual(EventLook.contrastWithWhite(wash.top), 5, "hue \(hue): \(String(wash.top, radix: 16))")
            XCTAssertGreaterThanOrEqual(EventLook.luminance(wash.top), EventLook.luminance(wash.mid) - 0.0001, "hue \(hue)")
            XCTAssertGreaterThan(EventLook.luminance(wash.mid), EventLook.luminance(wash.low), "hue \(hue)")
            XCTAssertGreaterThan(EventLook.luminance(wash.tint), 0.65, "hue \(hue): a light tint (pure blue's at 92% measures 0.70)")
        }
        let grey = EventLook.wash(EventLook.grey)
        XCTAssertEqual(grey.top >> 16 & 0xFF, grey.top & 0xFF, "a grey stays grey")
        XCTAssertEqual(grey.tint >> 16 & 0xFF, grey.tint & 0xFF)
        // Apple's own: #63818B under the lines, which the mock measured.
        XCTAssertGreaterThanOrEqual(EventLook.contrastWithWhite(EventLook.wash(0x63818B).top), 5)
    }

    /// The day row adds the Event to the phone's calendar only while it's still to come: not once
    /// it's called off or over (event-page-formats 05).
    func testTheDayRowAddsToTheCalendarOnlyWhileItsStillOn() {
        let page = EventPage.self
        let start = Town.midnight("2026-11-30")!.addingTimeInterval(16.5 * 3600)
        var item = FeedCardItem(event(imageUrl: nil, location: "Saint John's Abbey Arboretum, Collegeville"))
        item.eventDate = "2026-11-30"
        item.startTime = "4:30 PM"
        let now = Town.midnight("2026-10-30")!

        XCTAssertEqual(page.calendarEntry(item, now: now),
                       CalendarEntry(title: "Neighborhood walk", starts: start, ends: start.addingTimeInterval(2 * 3600),
                                     allDay: false, place: "Saint John's Abbey Arboretum, Collegeville"),
                       "two hours when it gives no end, as the app keeps it")
        item.endAt = start.addingTimeInterval(1.5 * 3600)
        XCTAssertEqual(page.calendarEntry(item, now: now)?.ends, item.endAt)
        XCTAssertNotNil(page.calendarEntry(item, now: start), "on now: still worth adding")
        XCTAssertNil(page.calendarEntry(item, now: item.endAt!), "over")
        item.cancelled = true
        XCTAssertNil(page.calendarEntry(item, now: now), "called off")
        item.cancelled = false
        item.startTime = nil
        item.allDay = true
        XCTAssertEqual(page.calendarEntry(item, now: now)?.allDay, true)
    }

    /// The place row: the name over the rest after its first comma; one line without one.
    func testThePlaceRowSplitsAtTheFirstComma() {
        let page = EventPage.self

        XCTAssertEqual(page.placeLines("Saint John's Abbey Arboretum, Collegeville"),
                       .init(first: "Saint John's Abbey Arboretum", second: "Collegeville"))
        XCTAssertEqual(page.placeLines("St. Joseph American Legion, St. Joseph, MN"),
                       .init(first: "St. Joseph American Legion", second: "St. Joseph, MN"))
        XCTAssertEqual(page.placeLines("St. Cloud Cathedral High School Holy Angels Performing Arts Center"),
                       .init(first: "St. Cloud Cathedral High School Holy Angels Performing Arts Center"))
        XCTAssertEqual(page.placeLines(", Collegeville"), .init(first: ", Collegeville"), "no name before it: as written")
    }

    /// Report photo opens the neighbour's own mail app with an email to Block Party naming the
    /// place and the exact photo, so the place-photos skill's retire step needs nothing else
    /// (BP app place-photos 06). A name with "&" in it stays in the subject.
    func testAReportedPhotoMailsUsThePlaceAndTheExactPhoto() throws {
        let photo = URL(string: "https://x.supabase.co/storage/v1/object/public/places/st-joseph/flour/photo-ab12.webp")!
        let mail = PhotoReport(place: "Flour & Flower", photo: photo).mail
        let parts = try XCTUnwrap(URLComponents(url: mail, resolvingAgainstBaseURL: false))
        let query = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })

        XCTAssertEqual(parts.scheme, "mailto")
        XCTAssertEqual(parts.path, "blockparty.mn.app@gmail.com")
        XCTAssertEqual(query["subject"], "Photo of Flour & Flower")
        XCTAssertEqual(query["body"], "Please take this photo off BlockParty:\n\(photo.absoluteString)")
        XCTAssertEqual(query.count, 2, "the & in the name doesn't split the subject")

        XCTAssertEqual(
            URLComponents(url: PhotoReport(place: nil, photo: photo).mail, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "subject" }?.value,
            "A photo on BlockParty", "no place name, still a subject")
    }

    /// Only a photo Block Party saved of a place can be reported here; the event's own photo,
    /// a logo and ink can't.
    func testOnlyASavedPlacePhotoCanBeReported() {
        let photo = Self.url("place")
        XCTAssertEqual(FeedCardImageSource.placePhoto(photo, credit: "krewemn.com").report(place: "Krewe"),
                       PhotoReport(place: "Krewe", photo: photo))
        XCTAssertNil(FeedCardImageSource.eventPhoto(photo).report(place: "Krewe"))
        XCTAssertNil(FeedCardImageSource.fallback.report(place: "Krewe"))
        XCTAssertNil(FeedCardImageSource.placeLogo(PlacePicture(url: photo, kind: .logo)).report(place: "Krewe"))
    }

    private static func url(_ name: String) -> URL {
        URL(string: "https://example.com/\(name).jpg")!
    }

    private func event(
        imageUrl: String?,
        rsvpd: Bool = true,
        location: String? = "Millstream Park",
        category: EventCategory = .outdoors
    ) -> UpcomingEvent {
        UpcomingEvent(
            id: "event-1",
            title: "Neighborhood walk",
            eventDate: "2033-05-18",
            startTime: "7:00 PM",
            location: location,
            goingCount: 12,
            createdAt: "2033-05-01T12:00:00Z",
            imageUrl: imageUrl,
            rsvpd: rsvpd,
            clubName: "Wobegon Walkers",
            category: category
        )
    }
}
