//
//  EventNowRuleTests.swift
//  BlockPartyTests — one "on now" and one "over" for an Event on every screen (BP app codebase-health-3 09, from
//  deep-modules 12). A finished game, a called-off Event inside its hours, an exhibit whose live talk is on, an
//  all-day Event with a time and a sale that began yesterday, through every small list, Search, the map, a Profile,
//  Chat and the hello. Written first to the app as it was; each line Jesse said yes to flipping says so.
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

    // MARK: The small lists: the Block Party tab, the Event calendar, a place page, the Agenda

    func testTheSmallListsTime() {
        XCTAssertEqual(plain(event(finishedGame).startTime(now: now)), "Now", "today: a finished game is Now")
        XCTAssertEqual(plain(event(calledOff).startTime(now: now)), "Now", "today: a called-off Event is Now")
        XCTAssertEqual(plain(event(exhibitWithTalk).startTime(now: now)), "10 AM", "today: the talk on isn't Now")
        XCTAssertEqual(plain(event(allDayWithTime).startTime(now: now)), "Now", "today: an all-day Event is timed")
        XCTAssertEqual(event(card("Music")).startSpoken(now: now), "Now", "today: VoiceOver says Now")
    }

    func testTheAgenda() {
        XCTAssertEqual(AgendaCards.when(event(finishedGame), now: now, withDay: false, pill: nil).text, "Now")
    }

    func testAProfilesGoingRows() {
        XCTAssertEqual(plain(ProfileFace.goingLine(event(finishedGame), now: now)), "Sun, Nov 15 · Now")
        XCTAssertEqual(ProfileFace.nextPlans([event(finishedGame)], now: now).count, 1, "today: a finished game is next")
    }

    // MARK: What's still to come

    func testTheBlockPartyTabsLists() {
        let day = "2026-11-15"
        XCTAssertEqual(DailyEvent.suggestions(from: [finishedGame], day: day, interests: [], now: now, without: [],
                                              left: { _ in true }).count, 1, "today: For you keeps a finished game")
        let following = DailyFollowing.today(from: [finishedGame], day: day, now: now)
        XCTAssertEqual(DailyFollowing.showing(following, now: now, limit: 5).count, 1, "today: Following keeps it")
    }

    func testLikedAndChat() {
        XCTAssertEqual(YouCalendar.liked(read: [event(finishedGame)], tapped: [], isLiked: { _ in true },
                                         now: now).count, 1, "today: Liked keeps a finished game")
        XCTAssertEqual(ChatLook.eventsToSend(going: [event(finishedGame)], liked: [], town: [], now: now).count, 1,
                       "today: Chat's + offers it")
    }

    func testTheHello() {
        XCTAssertTrue(HelloDrop.gameDay(now: now, town: [event(finishedGame)]), "today: Happy game day after the final")
    }

    // MARK: Search

    func testSearch() {
        XCTAssertEqual(SearchModel.events(from: [finishedGame], now: now).first?.sub, "Now",
                       "today: Search's Events list a finished game as Now")
        XCTAssertEqual(SearchModel.when(sale, now: now), "Now", "today: a sale that began yesterday is Now")
        XCTAssertEqual(SearchModel.when(exhibitWithTalk, now: now), "Now", "the talk on, as its Town card")
    }

    // MARK: The map

    func testTheMapBubble() {
        XCTAssertEqual(TodayBubbleRules.phase(finishedGame, now: now), .ended)
        XCTAssertEqual(TodayBubbleRules.phase(calledOff, now: now), .ended)
        XCTAssertEqual(TodayBubbleRules.phase(exhibitWithTalk, now: now), .untimed, "today: the talk on isn't live")
    }

    // MARK: The Town card, the one rule's source, unchanged

    func testTheTownCard() {
        XCTAssertFalse(finishedGame.isNow(at: now))
        XCTAssertFalse(calledOff.isNow(at: now))
        XCTAssertTrue(exhibitWithTalk.isNow(at: now))
        XCTAssertFalse(allDayWithTime.isNow(at: now))
        XCTAssertFalse(sale.isNow(at: now))
    }
}
