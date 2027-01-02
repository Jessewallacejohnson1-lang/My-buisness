//
//  AttendedLinesTests.swift
//  The week's first Event you went to (BP app backlog 83): the week, which Event is first, the decks' shuffle, a kind
//  with no lines, words with no count or streak, and one pill a week with no row on the bell.
//

import XCTest
@testable import BlockParty

@MainActor
final class AttendedLinesTests: XCTestCase {
    private func town(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Town.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    private func phone(_ name: String = #function) -> UserDefaults {
        let phone = UserDefaults(suiteName: "AttendedLinesTests.\(name)")!
        phone.removePersistentDomain(forName: "AttendedLinesTests.\(name)")
        return phone
    }

    private func event(_ id: String, _ day: String, _ time: String, what: String? = nil,
                       cancelled: Bool = false) -> DailyEvent {
        var card = FeedCardItem(UpcomingEvent(id: id, title: id, eventDate: day, startTime: time, location: nil,
                                              goingCount: 1, createdAt: "", imageUrl: "https://x/\(id.replacingOccurrences(of: " ", with: "-")).jpg", rsvpd: true))
        card.what = what
        card.cancelled = cancelled
        return YouCalendar.event(from: card)!
    }

    func testTheWeekRunsMondayToSunday() {
        XCTAssertEqual(AttendedLines.monday(of: town("2026-12-27 22:00")), town("2026-12-21 00:00"))
        XCTAssertEqual(AttendedLines.monday(of: town("2026-12-21 00:30")), town("2026-12-21 00:00"))
        XCTAssertEqual(AttendedLines.monday(of: town("2026-12-20 23:30")), town("2026-12-14 00:00"))
    }

    func testTheFirstIsTheOneOverFirstOfThisWeek() {
        let now = town("2026-12-23 21:00")
        let going = [
            event("last-week", "2026-12-20", "10:00"),
            event("called-off", "2026-12-21", "09:00", cancelled: true),
            event("tonight", "2026-12-23", "19:00"),
            event("tuesday", "2026-12-22", "18:00"),
            event("later", "2026-12-23", "20:30"),
        ]
        let week = AttendedLines.monday(of: now)
        XCTAssertEqual(AttendedLines.first(going, week: week, now: now)?.id, "tuesday")
        XCTAssertNil(AttendedLines.first([event("later", "2026-12-23", "20:30")], week: week, now: now))
    }

    /// Sunday's Event, opened on Monday, is still last week's first; one days old is not said.
    func testLastWeeksFirstOnlyTheDayAfter() {
        let monday = town("2026-12-28 08:00")
        let last = town("2026-12-21 00:00")
        let sunday = [event("Fish Fry", "2026-12-27", "17:00")]
        XCTAssertEqual(AttendedLines.first(sunday, week: last, now: monday)?.id, "Fish Fry")
        XCTAssertNil(AttendedLines.first([event("Mass", "2026-12-24", "16:00")], week: last, now: monday))
        XCTAssertEqual(AttendedLines.open(now: monday, said: ["2026-12-21"]), [town("2026-12-28 00:00")])
    }

    func testEveryLineBeforeOneComesBackAndNeverTheSameTwiceInARow() {
        let p = phone()
        let all = AttendedLines.lines(.music)
        var said: [String] = []
        for _ in 0..<(all.count * 6) { said.append(AttendedLines.pick(.music, phone: p)) }
        XCTAssertEqual(Set(said.prefix(all.count)), Set(all))
        for (a, b) in zip(said, said.dropFirst()) { XCTAssertNotEqual(a, b) }
        // Across kinds too: the plain deck never opens on the line just said.
        let last = AttendedLines.pick(.plain, phone: p)
        XCTAssertNotEqual(AttendedLines.pick(.plain, phone: p), last)
    }

    func testAKindWithNoLinesUsesThePlainDeck() {
        let open = event("Holiday Open House", "2026-12-22", "18:00", what: "Open house")
        XCTAssertEqual(AttendedLines.deck(open.item), .plain)
        XCTAssertTrue(AttendedLines.lines(.plain).contains(AttendedLines.pick(.plain, phone: phone())))
        // A record's deck is no kind of Event: plain lines.
        XCTAssertTrue(AttendedLines.lines(.plain).contains(AttendedLines.pick(.town, phone: phone("town"))))
        XCTAssertEqual(AttendedLines.deck(event("Jazz Night", "2026-12-22", "18:00", what: "Concert").item), .music)
        // A game or a race only from its kind, never its title.
        XCTAssertEqual(AttendedLines.deck(event("Meet Santa", "2026-12-22", "18:00").item), .plain)
        XCTAssertEqual(AttendedLines.deck(event("Turkey Trot", "2026-12-22", "08:00", what: "5K run").item), .race)
        XCTAssertEqual(AttendedLines.deck(event("Bulldogs v Tigers", "2026-12-22", "19:00",
                                                what: "Basketball game").item), .game)
    }

    func testNoLineSaysACountOrAStreak() {
        for deck in CrowdLines.Deck.allCases {
            for line in AttendedLines.lines(deck) {
                XCTAssertNil(line.rangeOfCharacter(from: .decimalDigits), line)
                for word in ["in a row", "streak", "week", "first", "badge"] {
                    XCTAssertFalse(line.lowercased().contains(word), line)
                }
                XCTAssertLessThanOrEqual(CrowdLines.width(line), CrowdLines.widest, line)
            }
        }
    }

    // MARK: The pill

    private final class Fakes {
        var now: Date
        var going: [DailyEvent]? = []
        var reads: [(String, String)] = []
        init(now: Date) { self.now = now }
    }

    private func pill(_ fakes: Fakes, phone: UserDefaults) -> (HelloPill, HelloInbox) {
        let inbox = HelloInbox(keep: phone, now: fakes.now)
        let reads = HelloPill.Reads(
            prepare: {}, ready: { true }, day: { HelloPill.Day() }, feedIn: { false }, name: { "Jesse" },
            finals: { _ in [] }, joined: { _ in [] }, accepted: { [] }, follows: { [] }, load: { _ in },
            loaded: { _ in true },
            going: { from, to in
                fakes.reads.append((from, to))
                return fakes.going
            })
        return (HelloPill(reads: reads, inbox: inbox, phone: phone, now: { fakes.now }, pause: { _ in }), inbox)
    }

    func testOnePillAWeekAndNoRowOnTheBell() async {
        let fakes = Fakes(now: town("2026-12-23 21:00"))
        let (pill, inbox) = pill(fakes, phone: phone())
        fakes.going = [event("Jazz Night", "2026-12-22", "18:00", what: "Concert")]
        await pill.readAttended()
        // From last week's Monday: its first, if it was over in the last day, is still to say.
        XCTAssertEqual(fakes.reads.last?.0, "2026-12-14")
        XCTAssertEqual(fakes.reads.last?.1, "2026-12-23")
        XCTAssertEqual(inbox.items.map(\.id), ["attended:2026-12-21"])
        guard case .attended(let found) = inbox.items.first?.what else { return XCTFail("no item") }
        XCTAssertTrue(AttendedLines.lines(.music).contains(found.line))
        let message = inbox.items[0].message(town: [], now: fakes.now)
        XCTAssertEqual(message?.logo, URL(string: "https://x/Jazz-Night.jpg"))
        XCTAssertEqual(message?.photo, true)
        guard case .event(let card)? = message?.target else { return XCTFail("not the Event's page") }
        XCTAssertEqual(card.id, "Jazz Night")
        XCTAssertTrue(inbox.recent(now: fakes.now).isEmpty)
        XCTAssertFalse(inbox.items[0].yours)

        // A visit to the bell, where it never shows, leaves it to be said.
        inbox.toldAll()
        XCTAssertFalse(inbox.items[0].told)
        XCTAssertNotNil(inbox.next)
        XCTAssertFalse(inbox.unseen(now: fakes.now), "no dot for what the bell never lists")

        // Another Event the same week: no second pill.
        fakes.now = town("2026-12-26 22:00")
        fakes.going?.append(event("Fish Fry", "2026-12-26", "17:00"))
        await pill.readAttended()
        XCTAssertEqual(inbox.items.count, 1)

        // Next week's first: its own pill.
        fakes.now = town("2026-12-29 21:00")
        fakes.going = [event("Rec Hockey", "2026-12-29", "19:00", what: "Hockey game")]
        await pill.readAttended()
        // Last week's is past its 7 days by now and gone: this week's is the one.
        XCTAssertEqual(inbox.items.map(\.id), ["attended:2026-12-28"])
        guard case .attended(let next) = inbox.items.last?.what else { return XCTFail("no item") }
        XCTAssertTrue(AttendedLines.lines(.game).contains(next.line))
    }

    func testAFailedReadTriesAgainOnTheNextOpen() async {
        let fakes = Fakes(now: town("2026-12-23 21:00"))
        let (pill, inbox) = pill(fakes, phone: phone())
        fakes.going = nil
        await pill.readAttended()
        XCTAssertTrue(inbox.items.isEmpty)
        fakes.going = [event("Jazz Night", "2026-12-22", "18:00")]
        await pill.readAttended()
        XCTAssertEqual(inbox.items.count, 1)
    }

    /// Its page opens with its own card, read as the pill comes down: its Going count and faces.
    func testItsCardIsReadForItsPage() async {
        let fakes = Fakes(now: town("2026-12-23 21:00"))
        let (pill, inbox) = pill(fakes, phone: phone())
        fakes.going = [event("Jazz Night", "2026-12-22", "18:00")]
        await pill.readAttended()
        var asked: [String] = []
        await inbox.freshen(status: { _ in [:] }, read: { id in
            asked.append(id)
            return FeedCardItem(UpcomingEvent(id: id, title: "Jazz Night", eventDate: "2026-12-22", startTime: "18:00",
                                              location: nil, goingCount: 42, createdAt: "", rsvpd: true))
        })
        XCTAssertEqual(asked, ["Jazz Night"])
        guard case .attended(let found) = inbox.items[0].what else { return XCTFail("no item") }
        XCTAssertEqual(inbox.card(found.eventId, feed: [], or: found.card).goingCount, 42)
        XCTAssertTrue(found.card.isJoined)
    }
}
