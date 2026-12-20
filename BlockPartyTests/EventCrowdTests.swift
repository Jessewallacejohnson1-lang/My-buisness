//
//  EventCrowdTests.swift
//  "Your Event drew N" (BP app business-accounts 28): which deck an Event's line comes from, the decks' shuffle, the
//  pill's width, the bell's words, and the logo's confetti colours.
//

import UIKit
import XCTest
@testable import BlockParty

@MainActor
final class EventCrowdTests: XCTestCase {
    private func phone(_ name: String) -> UserDefaults {
        let phone = UserDefaults(suiteName: name)!
        phone.removePersistentDomain(forName: name)
        return phone
    }

    private func crowd(_ record: HelloItem.Crowd.Record?, confetti: [UInt32]? = nil) -> HelloItem.Crowd {
        HelloItem.Crowd(eventId: "e1", title: "Trivia Night", going: 64, record: record, kind: "place",
                        target: "bad-habit-brewing", name: "Bad Habit Brewing", picture: URL(string: "https://x/p.jpg"),
                        photo: true, ended: Date(), line: "64 neighbours were Going to Trivia Night", confetti: confetti)
    }

    func testARecordTakesItsOwnDeckAndAPlainEventItsKinds() {
        let p = phone("crowd.decks")
        let town = CrowdLines.pick(record: .town, what: "Trivia night", title: "Rocktoberfest", going: 212, place: "Bad Habit",
                                   phone: p, fits: { _ in true })
        XCTAssertTrue(CrowdLines.lines(.town).map { fill($0, 212, "Rocktoberfest", "Bad Habit") }.contains(town))
        let place = CrowdLines.pick(record: .place, what: nil, title: "Fish Fry", going: 148, place: "Bad Habit",
                                    phone: p, fits: { _ in true })
        XCTAssertTrue(CrowdLines.lines(.place).map { fill($0, 148, "Fish Fry", "Bad Habit") }.contains(place))
        let trivia = CrowdLines.pick(record: nil, what: "Trivia night", title: "Trivia Night", going: 64, place: "Bad Habit",
                                     phone: p, fits: { _ in true })
        XCTAssertTrue(["64 Going to Trivia Night. Who won?", "64 brains Going to Trivia Night"].contains(trivia))
        let plain = CrowdLines.pick(record: nil, what: "Open house", title: "Holiday Open House", going: 30, place: "Bad Habit",
                                    phone: p, fits: { _ in true })
        XCTAssertTrue(CrowdLines.lines(.plain).map { fill($0, 30, "Holiday Open House", "Bad Habit") }.contains(plain))
        XCTAssertFalse(plain.contains("{"))
    }

    private func fill(_ line: String, _ n: Int, _ event: String, _ place: String) -> String {
        line.replacingOccurrences(of: "{n}", with: "\(n)").replacingOccurrences(of: "{event}", with: event)
            .replacingOccurrences(of: "{place}", with: place).replacingOccurrences(of: "{town}", with: Town.townPage)
    }

    func testTheKinds() {
        XCTAssertEqual(CrowdLines.deck(what: "Concert", title: "Harp Ensemble"), .music)
        XCTAssertEqual(CrowdLines.deck(what: "Basketball game", title: "Bulldogs v Tigers"), .game)
        XCTAssertEqual(CrowdLines.deck(what: "Mass", title: "Christmas Eve"), .church)
        XCTAssertEqual(CrowdLines.deck(what: nil, title: "Lenten Fish Fry"), .food)
        XCTAssertEqual(CrowdLines.deck(what: nil, title: "Shop Small Market"), .market)
        XCTAssertEqual(CrowdLines.deck(what: nil, title: "Rocktoberfest"), .festival)
        XCTAssertEqual(CrowdLines.deck(what: nil, title: "Jingle Bell 5K"), .race)
        XCTAssertEqual(CrowdLines.deck(what: "Lecture", title: "Celebrated American Poet"), .learn)
        XCTAssertEqual(CrowdLines.deck(what: nil, title: "Family Storytime"), .kids)
        XCTAssertEqual(CrowdLines.deck(what: nil, title: "Backpack Fundraiser"), .fundraiser)
        // "Meeting" is not a meet, nor "gamer" a game.
        XCTAssertNil(CrowdLines.deck(what: "Board meeting", title: "City Council"))
    }

    func testADeckUsesEveryLineBeforeOneRepeatsAndNeverTheSameTwiceInARow() {
        let p = phone("crowd.shuffle")
        var said: [String] = []
        for _ in 0..<60 {
            said.append(CrowdLines.pick(record: .place, what: nil, title: "Fish Fry", going: 148, place: "Bad Habit",
                                        phone: p, fits: { _ in true }))
        }
        XCTAssertEqual(Set(said.prefix(6)).count, 6)
        for (a, b) in zip(said, said.dropFirst()) { XCTAssertNotEqual(a, b) }
    }

    func testALineTooWideIsSkippedForOneWithoutTheEventsName() {
        let p = phone("crowd.wide")
        let long = String(repeating: "Very Long Name ", count: 6)
        for _ in 0..<12 {
            let line = CrowdLines.pick(record: .town, what: nil, title: long, going: 212, place: "Bad Habit", phone: p)
            XCTAssertFalse(line.contains(long), line)
            XCTAssertLessThanOrEqual(CrowdLines.width(line), CrowdLines.widest, line)
        }
        // Nothing fits at all: the deck's first without the name.
        XCTAssertEqual(CrowdLines.pick(record: .town, what: nil, title: long, going: 212, place: "", phone: p,
                                       fits: { _ in false }), "Most Going ever in \(Town.townPage): 212")
        // The mock's lines fit the smallest phone.
        XCTAssertLessThanOrEqual(CrowdLines.width("64 neighbours were Going to Trivia Night"), CrowdLines.widest)
    }

    func testThePillAndTheBell() {
        let thanks = crowd(nil)
        let plain = HelloItem(what: .crowd(thanks), at: Date())
        XCTAssertEqual(plain.id, "crowd:e1")
        XCTAssertEqual(plain.lead, "64 neighbours were Going to")
        XCTAssertEqual(plain.row(town: []).name, "Trivia Night")
        XCTAssertEqual(plain.row(town: []).words, ".")
        let said = plain.message(town: [])
        XCTAssertEqual(said?.text, "64 neighbours were Going to Trivia Night")
        XCTAssertNil(said?.confetti)
        XCTAssertEqual(said?.target, .insights(thanks))
        XCTAssertFalse(plain.yours)
        let town = HelloItem(what: .crowd(crowd(.town, confetti: [0xD03645, 0x111111])), at: Date())
        XCTAssertNil(town.lead)
        XCTAssertEqual(town.row(town: []).words, "set the \(Town.townPage) record: 64 Going.")
        XCTAssertEqual(town.message(town: [])?.confetti, [0xD03645, 0x111111])
        XCTAssertEqual(HelloItem(what: .crowd(crowd(.place)), at: Date()).row(town: []).words,
                       "was your biggest Event yet: 64 Going.")
        // Kept on the phone and read back.
        let data = try? JSONEncoder().encode([town])
        XCTAssertEqual(data.flatMap { try? JSONDecoder().decode([HelloItem].self, from: $0) }, [town])
    }

    private func image(_ parts: [(UIColor, CGFloat)]) -> CGImage {
        let size = CGSize(width: 100, height: 100)
        return UIGraphicsImageRenderer(size: size).image { context in
            var y: CGFloat = 0
            for (color, share) in parts {
                color.setFill()
                context.fill(CGRect(x: 0, y: y, width: 100, height: 100 * share))
                y += 100 * share
            }
        }.cgImage!
    }

    func testTheLogosColours() {
        let red = UIColor(red: 0xD0 / 255, green: 0x36 / 255, blue: 0x45 / 255, alpha: 1)
        // A red logo on white: red alone; with its own black, red then black.
        let one = LogoConfetti.colors(image([(.white, 0.6), (red, 0.4)]))
        XCTAssertEqual(one.count, 1)
        XCTAssertEqual(one.first.map { $0 >> 16 & 0xFF }, 0xD0)
        XCTAssertEqual(LogoConfetti.colors(image([(.white, 0.5), (red, 0.3), (.black, 0.2)])).last, 0x111111)
        // Black and white, or grey: none, so Block Party's yellow and black.
        XCTAssertEqual(LogoConfetti.colors(image([(.white, 0.5), (.black, 0.5)])), [])
        XCTAssertEqual(LogoConfetti.colors(image([(.gray, 1)])), [])
    }

    func testHlsIsPythons() {
        // colorsys.rgb_to_hls(0.2, 0.4, 0.6) == (0.5833…, 0.4, 0.5)
        let (h, l, s) = LogoConfetti.hls(0.2, 0.4, 0.6)
        XCTAssertEqual(h, 0.58333, accuracy: 0.0001)
        XCTAssertEqual(l, 0.4, accuracy: 0.0001)
        XCTAssertEqual(s, 0.5, accuracy: 0.0001)
        // A red with blue in it: hue wraps to just under 1.
        XCTAssertEqual(LogoConfetti.hls(0.8, 0.2, 0.3).h, 0.97222, accuracy: 0.0001)
    }
}
