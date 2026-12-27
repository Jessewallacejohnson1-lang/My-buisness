//
//  EventNowRuleTests.swift
//  BlockPartyTests — one "on now" and one "over" for an Event on every screen (BP app codebase-health-3 09, from
//  deep-modules 12). A finished game, a called-off Event inside its hours, an exhibit whose live talk is on, an
//  all-day Event with a time and a sale that began yesterday, through every small list, Search, the map, a Profile,
//  Chat and the hello. Written first to the app as it was (7e0f3ffc); each line that flipped says which of Jesse's
//  yeses it is (2026-12-01): 1 a finished game is over, 2 a live part is Now, 3 a sale says "Until".
//

import XCTest
@testable import BlockParty

@MainActor
final class EventNowRuleTests: XCTestCase {
    /// A Town wall-clock moment on Sunday, Nov 15, 2026: `at(19, 30)` is 7:30 PM in St. Joseph.
    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> Date {
        var parts = DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)
        parts.timeZone = Town.timeZone
        return Town.gregorian.date(from: parts)!
    }

    private var now: Date { at(19, 30) }

    private func card(_ title: String, date: String = "2026-11-15", time: String? = "7 PM",
                      liveKind: Bool = true) -> FeedCardItem {
        var item = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "",
                                image: .eventPhoto(URL(string: "https://x/\(title.count).webp")!), recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                                eventDate: date, startTime: time)
        item.liveKind = liveKind
        return item
    }

    /// Apollo 21, Sartell 14 at 7 PM, its final in by 7:30; the hello's team is Apollo's.
    private var finishedGame: FeedCardItem {
        var item = card("Apollo vs Sartell")
        let json = """
        {"sport": "Football", "occasion": null, "final": [21, 14],
         "live": {"score": [21, 14], "period": "4th", "complete": true},
         "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Sartell", "short": "Sartell"}]}
        """
        item.game = try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
        item.followed = "Apollo Eagles"
        return item
    }

    private var calledOff: FeedCardItem {
        var item = card("Music in Millstream Park")
        item.cancelled = true
        return item
    }

    /// Drawings at the gallery from 10 AM (no real happening), its Artist talk on from 7 to 8 PM.
    private var exhibitWithTalk: FeedCardItem {
        var item = card("Drawings exhibition", time: "10 AM", liveKind: false)
        item.endAt = at(21)
        item.part = EventPart(title: "Artist talk", start: at(19), end: at(20))
        return item
    }

    /// A Fare for All listed all day, its source's "7 PM" kept on the card.
    private var allDayWithTime: FeedCardItem {
        var item = card("Fare for All")
        item.allDay = true
        return item
    }

    /// A sale from Saturday 9 AM to next Saturday 5 PM: open, not a real happening.
    private var sale: FeedCardItem {
        var item = card("Holiday sale", date: "2026-11-14", time: "9 AM", liveKind: false)
        item.endAt = at(17, day: 21)
        return item
    }

    private func event(_ item: FeedCardItem) -> DailyEvent { YouCalendar.event(from: item)! }

    private func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

    // MARK: The small lists: the Event calendar, a place page, the Agenda

    func testTheSmallListsTime() {
        XCTAssertEqual(plain(event(finishedGame).startTime(now: now)), "7 PM", "flip 1: a finished game isn't Now")
        XCTAssertEqual(plain(event(calledOff).startTime(now: now)), "7 PM", "flip: a called-off Event isn't Now")
        XCTAssertEqual(plain(event(exhibitWithTalk).startTime(now: now)), "Now", "flip 2: the talk on is Now")
        XCTAssertEqual(plain(event(allDayWithTime).startTime(now: now)), "7 PM", "flip: all day, as its Town card")
        XCTAssertEqual(event(card("Music")).startSpoken(now: now), "Happening now", "flip: VoiceOver as the Town card")
    }

    func testTheAgenda() {
        XCTAssertEqual(plain(AgendaCards.when(event(finishedGame), now: now, withDay: false, pill: nil).text), "7 PM",
                       "flip 1")
        XCTAssertEqual(AgendaCards.when(event(card("Music")), now: now, withDay: false, pill: nil).spoken,
                       "Happening now", "flip: VoiceOver as the Town card")
    }

    func testAProfilesGoingRows() {
        XCTAssertEqual(plain(ProfileFace.goingLine(event(finishedGame), now: now)), "Sun, Nov 15 · 7 PM", "flip 1")
        XCTAssertEqual(ProfileFace.nextPlans([event(finishedGame)], now: now).count, 0, "flip 1: a finished game is over")
    }

    // MARK: What's still to come

    func testAPlacePagesList() {
        XCTAssertEqual(PlaceEvents.rows([event(finishedGame), event(calledOff)], now: now).count, 0,
                       "flip 1: a place page leaves a finished game and one called off")
    }

    func testLikedAndChat() {
        XCTAssertEqual(YouCalendar.liked(read: [event(finishedGame)], tapped: [], isLiked: { _ in true },
                                         now: now).count, 0, "flip 1: Liked leaves it")
        XCTAssertEqual(ChatLook.eventsToSend(going: [event(finishedGame)], liked: [], town: [], now: now).count, 0,
                       "flip 1: Chat's + doesn't offer it")
    }

    func testTheHello() {
        XCTAssertFalse(HelloDrop.gameDay(now: now, town: [event(finishedGame)]), "flip 1: no Happy game day after the final")
    }

    // MARK: Search

    func testSearch() {
        XCTAssertTrue(SearchModel.events(from: [finishedGame], now: now).isEmpty, "flip 1: Search's Events leave it")
        XCTAssertEqual(SearchItem.when(sale, now: now), "Until Sat", "flip 3: a sale that began yesterday, as the map")
        XCTAssertEqual(SearchItem.when(exhibitWithTalk, now: now), "Now", "the talk on, as its Town card")
    }

    // MARK: The map

    func testTheMapBubble() {
        XCTAssertEqual(TodayBubbleRules.phase(finishedGame, now: now), .ended)
        XCTAssertEqual(TodayBubbleRules.phase(calledOff, now: now), .ended)
        XCTAssertEqual(TodayBubbleRules.phase(exhibitWithTalk, now: now), .live, "flip 2: the talk on is live, as its card")
    }

    // MARK: The Town card, the one rule's source, unchanged

    func testTheTownCard() {
        XCTAssertFalse(finishedGame.isNow(at: now))
        XCTAssertFalse(calledOff.isNow(at: now))
        XCTAssertTrue(exhibitWithTalk.isNow(at: now))
        XCTAssertFalse(allDayWithTime.isNow(at: now))
        XCTAssertFalse(sale.isNow(at: now))
    }

    // MARK: The row form, every list's one answer (BP app codebase-health-4 08)

    /// Apollo vs Sartell at 7 PM with no final yet: on at 7:30.
    private var gameOn: FeedCardItem {
        var item = finishedGame
        item.game = try! JSONDecoder().decode(Game.self, from: Data("""
        {"sport": "Football", "occasion": null, "final": null,
         "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Sartell", "short": "Sartell"}]}
        """.utf8))
        return item
    }

    func testTheRowForm() {
        XCTAssertEqual(gameOn.row(at: now), .on(game: true, until: nil), "a game on now says Now")
        XCTAssertEqual(card("Music").row(at: now), .on(game: false, until: nil), "an Event on now says HAPPENING NOW")
        XCTAssertEqual(exhibitWithTalk.row(at: now), .on(game: false, until: nil), "its talk on makes it on")
        XCTAssertEqual(sale.row(at: now), .stillOn(until: "Sat"), "Still on from before")
        XCTAssertEqual(sale.row(at: now)?.words?.text, "Until Sat")
        XCTAssertEqual(card("Music").row(at: now)?.words, FeedWhenLine.now)
        XCTAssertEqual(card("Trivia", time: "9 PM").row(at: now)?.until, nil)
        if case .soon(let soon) = card("Trivia", time: "8 PM").row(at: now) {
            XCTAssertEqual(soon.text, "In 30 min")
        } else { XCTFail("half an hour before a real happening counts down") }
        XCTAssertEqual(card("Trivia", time: "11 PM").row(at: now), card("Trivia", time: "11 PM").when.map { .later($0) },
                       "later today")
        let tomorrow = card("Pancakes", date: "2026-11-16", time: "8 AM")
        XCTAssertEqual(tomorrow.row(at: now), tomorrow.when.map { .later($0) })
        XCTAssertEqual(event(tomorrow).dayLine(now: now).map(plain), "Tomorrow · 8 AM", "tomorrow, as every list says it")
        XCTAssertNil(card("No date", date: "").row(at: now))
    }

    /// A Place page lists the sale under Today as Still on, and the Event page's More this week says so without
    /// reading its own words back.
    func testStillOnOnAPlacePage() {
        XCTAssertTrue(PlaceEvents.time(event(sale), now: now).still)
        XCTAssertEqual(PlaceEvents.time(event(sale), now: now).text, "Still on")
        XCTAssertFalse(PlaceEvents.time(event(card("Trivia", time: "9 PM")), now: now).still)
    }

    /// One year rule: a date more than half a year away shows its year, on a list and on the Event page.
    func testAYearAway() {
        let nextYear = card("Polar Plunge", date: "2027-11-20", time: "1 PM")
        let start = nextYear.when!.start
        XCTAssertEqual(EventWhen.date(start, now: now), "Sat, Nov 20, 2027")
        XCTAssertEqual(EventWhen.date(start, now: now, long: true), "Saturday, November 20, 2027")
        XCTAssertEqual(EventWhen.date(at(12, day: 20), now: now), "Fri, Nov 20", "this week: no year")
        XCTAssertEqual(plain(nextYear.whenLine?.text), "Sat, Nov 20, 2027 · 1 PM", "the Town card's line")
        XCTAssertEqual(EventPage.dateLine(nextYear, now: now)?.first, "Sat, Nov 20, 2027", "the Event page")
    }

    /// One with no date (a sample) is never over; Event of the day's list keeps its own leave time.
    func testOverEdges() {
        XCTAssertFalse(card("No date", date: "").isOver(at: now))
        var pick = event(finishedGame)
        pick.item.game = nil
        pick.ends = at(23)
        XCTAssertEqual(DailyEvent.showing([pick], now: at(22), limit: 3).count, 1, "on the feed until it leaves")
    }
}
