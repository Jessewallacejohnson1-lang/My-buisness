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
        XCTAssertEqual(AttendedLines.first(going, now: now)?.id, "tuesday")
        XCTAssertNil(AttendedLines.first([event("later", "2026-12-23", "20:30")], now: now))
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
        XCTAssertEqual(fakes.reads.last?.0, "2026-12-21")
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

        // Another Event the same week: no second pill, and no read at all.
        fakes.now = town("2026-12-26 22:00")
        fakes.going?.append(event("Fish Fry", "2026-12-26", "17:00"))
        let readsBefore = fakes.reads.count
        await pill.readAttended()
        XCTAssertEqual(inbox.items.count, 1)
        XCTAssertEqual(fakes.reads.count, readsBefore)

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
}
