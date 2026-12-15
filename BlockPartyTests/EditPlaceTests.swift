//
//  EditPlaceTests.swift
//  BlockPartyTests — Edit page (BP app docs/plans/business-accounts, ticket 17): Save only for a change, only what
//  changed goes to `edit_place`, hours go back in the shape `PlaceHours` reads, and the Hours row's words.
//

import XCTest
@testable import BlockParty

final class EditPlaceTests: XCTestCase {

    private let cover = URL(string: "https://x.test/a.webp")!
    private let second = URL(string: "https://x.test/b.webp")!

    private func draft() -> EditPlaceDraft {
        let hours = PlaceHours(days: [[13 * 60 ..< 19 * 60], [], [16 * 60 ..< 22 * 60], [16 * 60 ..< 22 * 60],
                                      [16 * 60 ..< 22 * 60], [14 * 60 ..< 22 * 60], [12 * 60 ..< 22 * 60]])
        return EditPlaceDraft(photos: [cover, second], kind: "Brewery", about: "Craft beer.", hours: hours,
                              phone: "(320) 271-3108",
                              links: [PlaceLink(kind: "website", url: "https://www.badhabitbeer.com/"),
                                      PlaceLink(kind: "facebook", url: "https://facebook.com/badhabitbeer")])
    }

    func testSaveOnlyForAChange() {
        let start = draft()
        var d = start
        XCTAssertFalse(d.canSave(from: start))
        XCTAssertTrue(d.changes(from: start).isEmpty)
        d.about = "Craft beer."
        XCTAssertFalse(d.canSave(from: start))
        d.about = " Craft beer. "
        XCTAssertTrue(d.changes(from: start).isEmpty, "spaces alone change nothing the page shows")
    }

    func testOnlyWhatChangedIsSent() throws {
        let start = draft()
        var d = start
        d.days[4] = [16 * 60 ..< 23 * 60]
        d.instagram = "instagram.com/badhabit"
        let sent = d.changes(from: start)
        XCTAssertEqual(Set(sent.keys), ["hours", "links"])
        let hours = try XCTUnwrap(sent["hours"] as? [String: Any])
        XCTAssertEqual(hours["thu"] as? [[String]], [["16:00", "23:00"]])
        XCTAssertEqual(hours["mon"] as? [[String]], [])
        let links = try XCTUnwrap(sent["links"] as? [[String: String]])
        XCTAssertEqual(links.map { $0["kind"] }, ["website", "facebook", "instagram"])
        XCTAssertEqual(links.last?["url"], "https://instagram.com/badhabit")
    }

    func testANewCoverGoesFirstOnceSent() throws {
        let start = draft()
        var d = start
        d.photos.insert(.init(id: "new"), at: 0)
        d.photos.removeLast()
        let url = URL(string: "https://x.test/new.jpg")!
        XCTAssertEqual(d.changes(from: start, uploaded: ["new": url])["photos"] as? [String],
                       [url.absoluteString, cover.absoluteString])
    }

    func testHoursGoBackAsTheyWereRead() throws {
        let read = try JSONDecoder().decode(PlaceHours.self, from: Data("""
        {"fri": [["16:00", "01:00"]], "sat": [["00:00", "24:00"]], "season": ["05-08", "10-16"]}
        """.utf8))
        let json = read.json()
        XCTAssertEqual(json["fri"] as? [[String]], [["16:00", "01:00"]], "past midnight")
        XCTAssertEqual(json["sat"] as? [[String]], [["00:00", "24:00"]])
        XCTAssertEqual(json["season"] as? [String], ["05-08", "10-16"])
        let again = try JSONDecoder().decode(PlaceHours.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(again, read)
    }

    func testASeasonalPlaceKeepsItsSeasonWhenItsHoursChange() throws {
        let read = try JSONDecoder().decode(PlaceHours.self, from: Data("""
        {"sat": [["10:00", "16:00"]], "season": ["05-08", "10-16"]}
        """.utf8))
        let start = EditPlaceDraft(photos: [], kind: nil, about: nil, hours: read, phone: nil, links: [])
        var d = start
        d.days[6] = [9 * 60 ..< 16 * 60]
        let hours = try XCTUnwrap(d.changes(from: start)["hours"] as? [String: Any])
        XCTAssertEqual(hours["season"] as? [String], ["05-08", "10-16"])
    }

    func testLinksShowWithoutTheirStart() {
        XCTAssertEqual(draft().website, "badhabitbeer.com")
        XCTAssertEqual(draft().facebook, "facebook.com/badhabitbeer")
        XCTAssertEqual(EditPlaceDraft.saved("badhabitbeer.com"), "https://badhabitbeer.com")
        XCTAssertEqual(EditPlaceDraft.saved("  "), "")
    }

    func testTheHoursRowSaysTheClosedDays() {
        XCTAssertEqual(EditPlaceDraft.summary(draft().days), "Closed Mon")
        XCTAssertEqual(EditPlaceDraft.summary(Array(repeating: [], count: 7)), "Add")
    }
}
