//
//  PostLinesTests.swift
//  What the pill says once your post is up (BP app backlog 72): which kind wins, each kind's shuffled deck, the
//  names, the holidays and the weather.
//

import XCTest
@testable import BlockParty

@MainActor
final class PostLinesTests: XCTestCase {
    private func phone(_ name: String) -> UserDefaults {
        let phone = UserDefaults(suiteName: name)!
        phone.removePersistentDomain(forName: name)
        return phone
    }

    private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 14) -> Date {
        Town.gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func own(_ count: Int, photo: Bool = false, from start: Date) -> [PostLines.Own] {
        (0..<count).map { PostLines.Own(created: start.addingTimeInterval(Double($0) * 3600), photo: photo, place: nil) }
    }

    /// A first beats a holiday, and a holiday beats the weekend: Christmas 2026 is a Friday, posted at 6 PM.
    func testAFirstBeatsAHolidayAndAHolidayBeatsTheWeekend() {
        let phone = phone(#function)
        let christmas = at(2026, 12, 25, 18)
        var c = PostLines.Context(now: christmas, name: "Sam", own: [])
        XCTAssertEqual(PostLines.pick(c, phone: phone), "Exciting first post, Sam!")
        c.own = own(1, from: christmas.addingTimeInterval(-60))
        XCTAssertEqual(PostLines.pick(c, phone: phone), "Merry Christmas, Sam!")
        c.own = own(2, from: christmas.addingTimeInterval(-60))
        let friday = PostLines.lines(.friday).map { PostLines.fill($0, name: "Sam") }
        XCTAssertTrue(friday.contains(PostLines.pick(c, phone: phone)),
                      "Christmas's one line just said: the next kind that matches, Friday evening")
    }

    /// The post's own kind (BP app backlog 74): sad news and a lost pet win over everything, a first and Christmas too;
    /// help and life news come after firsts and before holidays; a photo's kind before several photos; none, or a name
    /// the app doesn't take, is backlog 72's order.
    func testTheCheckedKindTakesItsPlaceInTheOrder() {
        let christmas = at(2026, 12, 25, 18)
        func kinds(_ read: String?, own: [PostLines.Own] = [], photos: Int = 0) -> [PostLines.Kind] {
            PostLines.kinds(.init(now: christmas, photos: photos, own: own, read: PostLines.Kind(read: read))).map(\.kind)
        }
        XCTAssertEqual(kinds("sadNews"), [.sadNews])
        XCTAssertEqual(kinds("lostPet", photos: 2), [.lostPet])
        XCTAssertEqual(kinds("birthday"), [.firstPost, .birthday, .christmas, .friday, .plain])
        XCTAssertEqual(kinds("selling"), [.firstPost, .selling, .christmas, .friday, .plain])
        XCTAssertEqual(kinds("pet", photos: 2), [.firstPost, .christmas, .pet, .severalPhotos, .friday, .plain])
        XCTAssertEqual(kinds(nil), [.firstPost, .christmas, .friday, .plain])
        XCTAssertEqual(kinds("pet"), kinds(nil), "a photo's kind needs a photo")
        XCTAssertEqual(kinds("plain"), kinds(nil), "only the kinds the check may name")
        XCTAssertEqual(kinds("dragon"), kinds(nil))
    }

    /// A poll says a poll's line (BP app backlog 158): after a first, before the check's "question", a holiday and the
    /// weekend; sad news still wins.
    func testAPollSaysAPollsLine() {
        let phone = phone(#function)
        let friday = at(2026, 12, 25, 18)
        XCTAssertEqual(PostLines.kinds(.init(now: friday, poll: true, own: [], read: .question)).map(\.kind),
                       [.firstPost, .poll, .question, .christmas, .friday, .plain])
        XCTAssertEqual(PostLines.kinds(.init(now: friday, poll: true, read: .sadNews)).map(\.kind), [.sadNews])
        let said = PostLines.pick(.init(now: friday, poll: true, name: "Sam"), phone: phone)
        XCTAssertTrue(PostLines.lines(.poll).map { PostLines.fill($0, name: "Sam") }.contains(said), said)
    }

    /// No post hears about a game or a town day it says nothing about (Jesse, 2026-12-29: "it was a poll, nothing about
    /// game day"): no line says either.
    func testNoLineIsAboutAGameOrATownDay() {
        for kind in PostLines.Kind.allCases {
            for line in PostLines.lines(kind) {
                let line = line.lowercased()
                XCTAssertFalse(["game", "homecoming", "town day", "day in {town}"].contains { line.contains($0) }, line)
            }
        }
    }

    /// A checked kind says its own deck's lines, with the town and the name in.
    func testACheckedKindPicksItsDeck() {
        let phone = phone(#function)
        let tuesday = at(2026, 12, 15)
        let sad = PostLines.pick(.init(now: tuesday, name: "Sam", own: own(3, from: tuesday), read: .sadNews), phone: phone)
        XCTAssertTrue(["Your post is up, Sam", "Thinking of you, Sam."].contains(sad), sad)
        XCTAssertEqual(PostLines.pick(.init(now: tuesday, name: "Sam", read: .movedHere), phone: phone),
                       "Welcome to \(Town.townPage), Sam!")
    }

    /// The first post ever is said once ever on a phone, even when the account reads as new again.
    func testTheFirstPostIsSaidOnce() {
        let phone = phone(#function)
        let c = PostLines.Context(now: at(2026, 12, 15), name: "Sam", own: [])
        XCTAssertEqual(PostLines.pick(c, phone: phone), "Exciting first post, Sam!")
        XCTAssertNotEqual(PostLines.pick(c, phone: phone), "Exciting first post, Sam!")
    }

    /// A kind's deck uses every line before one comes back, and never says the same line twice in a row, across
    /// decks included.
    func testADeckUsesEveryLineBeforeOneRepeatsAndNeverTheSameTwiceInARow() {
        let phone = phone(#function)
        let tuesday = PostLines.Context(now: at(2026, 12, 15), name: "Sam")
        let plain = PostLines.lines(.plain).map { PostLines.fill($0, name: "Sam") }
        let said = (0..<(plain.count * 25)).map { _ in PostLines.pick(tuesday, phone: phone) }
        for deck in stride(from: 0, to: said.count, by: plain.count) {
            XCTAssertEqual(Set(said[deck..<deck + plain.count]), Set(plain), "deck \(deck / plain.count) uses every line")
        }
        for (a, b) in zip(said, said.dropFirst()) { XCTAssertNotEqual(a, b, "never twice in a row") }
    }

    /// The kinds the clock knows: early morning on a weekday, late night, Friday evening, Saturday, Sunday, else plain.
    func testTheClockKinds() {
        func kinds(_ date: Date) -> [PostLines.Kind] { PostLines.kinds(.init(now: date)).map(\.kind) }
        XCTAssertEqual(kinds(at(2026, 12, 15, 7)), [.earlyMorning, .plain])
        XCTAssertEqual(kinds(at(2026, 12, 19, 7)), [.saturday, .plain], "early morning is Monday to Friday")
        XCTAssertEqual(kinds(at(2026, 12, 18, 23)), [.lateNight, .friday, .plain])
        XCTAssertEqual(kinds(at(2026, 12, 20, 2)), [.lateNight, .sunday, .plain])
        XCTAssertEqual(kinds(at(2026, 12, 15)), [.plain])
    }

    /// Several photos, and milestones: the 10th post, and a year to the day after the first.
    func testPhotosAndMilestones() {
        let now = at(2026, 12, 15)
        let first = at(2025, 12, 15, 9)
        var c = PostLines.Context(now: now, photos: 3, own: own(9, photo: true, from: first))
        XCTAssertEqual(PostLines.kinds(c).map(\.kind), [.tenth, .year, .severalPhotos, .plain])
        c.photos = 1
        c.own = own(4, from: now.addingTimeInterval(-86_400))
        XCTAssertEqual(PostLines.kinds(c).map(\.kind), [.firstPhoto, .plain], "the first post with a photo")
    }

    /// Posting as a Place: its own first, the Place's name in the lines, your name after it in the first's.
    func testPostingAsAPlace() {
        let phone = phone(#function)
        let c = PostLines.Context(now: at(2026, 12, 15), place: ("bad-habit", "Bad Habit Brewing"), name: "Sam",
                                  own: own(3, from: at(2026, 1, 1)))
        let first = PostLines.pick(c, phone: phone)
        XCTAssertTrue(["Bad Habit Brewing is up, Sam!", "Bad Habit Brewing posted, Sam!"].contains(first), first)
        XCTAssertTrue(PostLines.pick(c, phone: phone).hasSuffix(", Bad Habit Brewing!"))
    }

    /// No name: the line without it.
    func testNoName() {
        XCTAssertEqual(PostLines.fill("Early bird, {n}!", name: nil), "Early bird!")
        XCTAssertEqual(PostLines.fill("{n}, a year on BlockParty.", name: nil), "A year on BlockParty.")
        XCTAssertEqual(PostLines.fill("Night owl {n}, it's up!", name: nil), "Night owl, it's up!")
        XCTAssertEqual(PostLines.fill("Big snow day, {n}. Posted!", name: nil), "Big snow day. Posted!")
        XCTAssertEqual(PostLines.fill("Welcome to {town}, {n}!", name: "Sam"), "Welcome to Joetown, Sam!")
    }

    /// The holidays that move: Easter, Mother's, Memorial, Father's Day, the first day of school, Thanksgiving.
    func testHolidays() {
        XCTAssertEqual(PostLines.holiday(at(2027, 3, 28)), .easter)
        XCTAssertEqual(PostLines.holiday(at(2026, 4, 5)), .easter)
        XCTAssertEqual(PostLines.holiday(at(2027, 5, 9)), .mothersDay)
        XCTAssertEqual(PostLines.holiday(at(2027, 5, 31)), .memorialDay)
        XCTAssertEqual(PostLines.holiday(at(2027, 5, 24)), nil)
        XCTAssertEqual(PostLines.holiday(at(2027, 6, 20)), .fathersDay)
        XCTAssertEqual(PostLines.holiday(at(2027, 9, 7)), .school, "the Tuesday after Labor Day, Sept 6")
        XCTAssertEqual(PostLines.holiday(at(2026, 11, 26)), .thanksgiving)
        XCTAssertEqual(PostLines.holiday(at(2026, 12, 31)), .newYearsEve)
    }

    /// The first snow since July 1 and the first warm day since January 1; a big snow and a deep cold after.
    func testWeather() {
        func day(_ d: String, snow: Double = 0, low: Double = 20, high: Double = 30) -> PostLines.WeatherDay {
            .init(day: d, snow: snow, low: low, high: high, storm: false, rain: false)
        }
        let now = at(2026, 12, 15)
        XCTAssertEqual(PostLines.weather([day("2026-06-30", snow: 1), day("2026-12-15", snow: 7, low: -4)], now: now),
                       [.firstSnow, .bigSnow, .belowZero], "June's snow is last season's")
        XCTAssertEqual(PostLines.weather([day("2026-11-02", snow: 1), day("2026-12-15", snow: 2)], now: now), [])
        let april = at(2026, 4, 2)
        XCTAssertEqual(PostLines.weather([day("2025-10-01", high: 70), day("2026-04-02", high: 62)], now: april),
                       [.firstWarm])
        XCTAssertEqual(PostLines.weatherFrom(april), at(2025, 7, 1, 0))
        XCTAssertEqual(PostLines.weatherFrom(now), at(2026, 1, 1, 0))
    }
}
