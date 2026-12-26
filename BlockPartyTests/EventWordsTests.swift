//
//  EventWordsTests.swift
//  BlockPartyTests — an Event's when in words, from the event-time module's named forms (BP app codebase-health-3
//  09): every screen that shows the same form says the same words for the same Event at the same minute. Takes over
//  SmallListsCountdownTests (happening-now 07): the Agenda and Liked, the Event
//  calendar, Search's tiles and part of the day row, a Profile's Going rows and the Town card count down alike.
//

import XCTest
@testable import BlockParty

@MainActor
final class EventWordsTests: XCTestCase {
    /// A Town wall-clock moment on Nov 15, 2026: `at(18, 40)` is 6:40 PM in St. Joseph.
    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        var parts = DateComponents(year: 2026, month: 11, day: 15, hour: hour, minute: minute)
        parts.timeZone = Town.timeZone
        return Town.gregorian.date(from: parts)!
    }

    /// Music in Millstream Park at 7 PM: a real happening unless `liveKind` says otherwise.
    private func card(_ title: String = "Music in Millstream Park", time: String = "7 PM", liveKind: Bool = true,
                      part: EventPart? = nil) -> FeedCardItem {
        var item = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "",
                                image: .eventPhoto(URL(string: "https://x/\(title.count).webp")!), recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                                eventDate: "2026-11-15", startTime: time)
        item.liveKind = liveKind
        item.part = part
        return item
    }

    private func event(_ item: FeedCardItem) -> DailyEvent { YouCalendar.event(from: item)! }

    private func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

    private func search() -> SearchModel {
        let defaults = UserDefaults(suiteName: "EventWordsTests")!
        defaults.removePersistentDomain(forName: "EventWordsTests")
        return SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send), defaults: defaults)
    }

    /// The agreement: at each minute from an hour out to on, every screen with the countdown form says one thing.
    func testEveryScreenSaysTheSameWhen() {
        let item = card(), music = event(item)
        let model = search()
        model.show(events: [item], now: at(12))
        let row = model.row(.event).first
        for (moment, words) in [(at(17, 59), "7 PM"), (at(18), "In 60 min"), (at(18, 40), "In 20 min"),
                                (at(18, 59), "In 1 min"), (at(19), "Now"), (at(19, 30), "Now")] {
            let said: [String: String?] = [
                "Event calendar, place page": music.startTime(now: moment),
                "Agenda": AgendaCards.when(music, now: moment, withDay: false, pill: nil).text,
                "Search tile": SearchModel.events(from: [item], now: moment).first?.sub,
                "Search row loaded at noon": row?.line(moment),
                "Profile Going row": ProfileFace.goingLine(music, now: moment).components(separatedBy: " · ").last,
                "Town card": item.isNow(at: moment) ? FeedWhenLine.now.text : item.whenLine(at: moment)?.text
                    .components(separatedBy: " · ").last,
            ]
            for (screen, text) in said {
                XCTAssertEqual(plain(text), words, "\(screen) at \(Town.clock(moment))")
            }
        }
        XCTAssertEqual(music.startSpoken(now: at(18, 40)), "Starts in 20 minutes")
        XCTAssertEqual(AgendaCards.when(music, now: at(18, 40), withDay: false, pill: nil).spoken, "Starts in 20 minutes")
        XCTAssertEqual(music.startSpoken(now: at(19)), FeedWhenLine.now.spoken, "VoiceOver as the Town card")
        XCTAssertNil(music.dayLine(now: at(18, 40)), "today's card says the countdown, not a day")
    }

    /// A sale, an open house or a meeting keeps its time, as on the Town card; so does an untimed Event.
    func testOnlyARealHappeningCountsDown() {
        XCTAssertEqual(plain(event(card(liveKind: false)).startTime(now: at(18, 40))), "7 PM")
        XCTAssertEqual(event(card(time: "after dark")).startTime(now: at(18, 40)), "after dark")
    }

    /// A long Event's part counts down on its Town card ("Artist talk in 20 min"), never on a small list
    /// (Jesse at happening-now 07's Check-in 1): the exhibit keeps its own time there until the talk is on.
    func testAPartNeverCountsDownOnASmallList() {
        let talk = EventPart(title: "Artist talk", start: at(19), end: at(20))
        let exhibit = card("Drawings exhibition", time: "10 AM", liveKind: false, part: talk)
        XCTAssertEqual(exhibit.countdown(at: at(18, 40))?.text, "Artist talk in 20 min", "the Town card's")
        XCTAssertEqual(plain(event(exhibit).startTime(now: at(18, 40))), "10 AM")
    }

    /// Liked says the countdown in place of "Tonight · 7 PM" too, but never beside the next plan's pill.
    func testTheAgendaWithItsDay() {
        let music = event(card())
        XCTAssertEqual(AgendaCards.when(music, now: at(18, 40), withDay: true, pill: nil).text, "In 20 min", "Liked")
        XCTAssertEqual(AgendaCards.when(music, now: at(19), withDay: true, pill: nil).text, "Now")
        XCTAssertEqual(plain(AgendaCards.when(music, now: at(12), withDay: true, pill: nil).text), "Tonight · 7 PM")
        XCTAssertNotEqual(AgendaCards.when(music, now: at(18, 40), withDay: true, pill: "Soon").text, "In 20 min",
                          "beside the next plan's pill, which already says how far off")
    }

    /// The list form (BP app break-it 43, Jesse's pick A): a dot between the day and the time, and "Tomorrow" for
    /// tomorrow, on every list; a day a week or more away as each list's room allows.
    func testTheListFormIsOne() {
        let now = at(10)   // Sun Nov 15, 10 AM
        func when(_ day: String, _ time: String?) -> EventWhen { EventWhen(date: day, time: time, endAt: nil)! }
        let table: [(day: String, time: String?, date: String, dateAlone: String, weekday: String)] = [
            ("2026-11-15", "11 AM", "Today · 11 AM", "Today · 11 AM", "Today · 11 AM"),
            ("2026-11-15", "7 PM", "Tonight · 7 PM", "Tonight · 7 PM", "Tonight · 7 PM"),
            ("2026-11-16", "7 PM", "Tomorrow · 7 PM", "Tomorrow · 7 PM", "Tomorrow · 7 PM"),
            ("2026-11-18", "6:30 PM", "Wed · 6:30 PM", "Wed · 6:30 PM", "Wed · 6:30 PM"),
            ("2026-11-21", "4 PM", "Sat · 4 PM", "Sat · 4 PM", "Sat · 4 PM"),
            ("2026-11-22", "4 PM", "Nov 22 · 4 PM", "Nov 22", "Sun · 4 PM"),
            ("2026-11-16", nil, "Tomorrow", "Tomorrow", "Tomorrow"),
            ("2026-11-18", nil, "Wed", "Wed", "Wed"),
            ("2026-12-15", nil, "Dec 15", "Dec 15", "Tue"),
        ]
        for row in table {
            let w = when(row.day, row.time)
            XCTAssertEqual(plain(w.listLine(now)), row.date, "\(row.day) \(row.time ?? "untimed")")
            XCTAssertEqual(plain(w.listLine(now, far: .dateAlone)), row.dateAlone, "\(row.day) \(row.time ?? "untimed")")
            XCTAssertEqual(plain(w.listLine(now, far: .weekday)), row.weekday, "\(row.day) \(row.time ?? "untimed")")
        }
        XCTAssertEqual(when("2026-11-18", nil).listLine(now, far: .weekday, wholeDay: true), "Wednesday",
                       "Daily's poster writes an untimed day in full")
        XCTAssertEqual(when("2026-11-16", nil).listLine(now, far: .weekday, wholeDay: true), "Tomorrow")
        XCTAssertEqual(plain(when("2026-11-14", "7 PM").listLine(now)), "Today · 7 PM",
                       "an earlier day reads as today; each list says Now or Until first")

        // Every list that shows it reads the form: Search's rows and tiles, the Plan bubble, Friends' cards, Daily's
        // poster and the hello drop's rows.
        var item = card(time: "7 PM")
        item.eventDate = "2026-11-16"
        let e = event(item), form = e.ownWhen
        XCTAssertEqual(SearchItem.when(item, now: now), form.listLine(now))
        XCTAssertEqual(SearchModel.eventLine(now: now)(e), form.listLine(now))
        XCTAssertEqual(SearchModel.eventLine(now: now, dates: false)(e), form.listLine(now, far: .weekday))
        XCTAssertEqual(FriendsChatWords.when(e, now: now), form.listLine(now, far: .dateAlone))
        XCTAssertEqual(e.dayLine(now: now), form.listLine(now, far: .weekday, wholeDay: true))
        XCTAssertEqual(plain(form.listLine(now)), "Tomorrow · 7 PM")
    }

    /// The dated form: a City board's next meeting and a Group's get-together say a day alike.
    func testTheDatedFormIsOne() {
        XCTAssertEqual(plain(EventWhen.dated(date: "2026-10-28", time: "6 PM")), "Wed, Oct 28 · 6 PM")
        XCTAssertEqual(EventWhen.dated(date: "2026-10-28", time: "after dark"), "Wed, Oct 28", "a time it can't read")
        let meeting = TownGroup.Meeting(what: "Get-together", day: "2026-10-28", time: "6 PM", place: "Bad Habit")
        XCTAssertEqual(GroupPage.meetingLine(meeting), EventWhen.dated(date: "2026-10-28", time: "6 PM") + " · Bad Habit")
        XCTAssertEqual(GroupPage.meetingLine(TownGroup.Meeting(what: "", day: "2026-10-28")), "Wed, Oct 28")
    }

    /// A game on now says "Now" on every list, from its one row answer (BP app codebase-health-4 08; Jesse: "unless
    /// it's a sports game"): no list passes the game flag by hand.
    func testAGameOnNowSaysNowOnEveryList() {
        var item = card("SJU vs Gustavus")
        item.game = try! JSONDecoder().decode(Game.self, from: Data("""
        {"sport": "Football", "occasion": null, "final": null,
         "teams": [{"name": "SJU", "short": "SJU"}, {"name": "Gustavus", "short": "Gustavus"}]}
        """.utf8))
        let game = event(item), moment = at(19, 30)
        XCTAssertEqual(game.row(moment), .on(game: true, until: nil))
        for (list, text) in [("Event calendar, place page", game.startTime(now: moment)),
                             ("Agenda", AgendaCards.when(game, now: moment, withDay: false, pill: nil).text),
                             ("Search row", SearchItem.when(item, now: moment)),
                             ("Friends chat card", FriendsChatWords.when(game, now: moment)),
                             ("Search tile", SearchModel.events(from: [item], now: moment).first?.sub)] {
            XCTAssertEqual(text, "Now", list)
        }
        XCTAssertEqual(event(card()).row(moment), .on(game: false, until: nil), "an Event that isn't a game")
        var late = card("Late show", time: "12:15 AM")
        late.eventDate = "2026-11-16"
        XCTAssertEqual(plain(FriendsChatWords.when(event(late), now: at(23, 30))), "Tomorrow · 12:15 AM",
                       "a chat card never counts down past midnight")
    }

    /// "N going": the Town card, the Event page, Chat and the map say it alike.
    func testGoingIsOne() {
        XCTAssertEqual(GoingMetric.count(6), "6 going")
        XCTAssertEqual(RSVPWords.make(isGoing: false, count: 6, friends: [], cancelled: false).top, GoingMetric.count(6))
    }
}
