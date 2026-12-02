//
//  FramedCardTests.swift
//  The Framed card and the Picture press (BP app framed-card 01): which logo a card with no photo shows, the yellow
//  card's title as large as fits without breaking a word, the logo's pale tint, and the press's grow and dim.
//

import XCTest
@testable import BlockParty

@MainActor
final class FramedCardTests: XCTestCase {

    /// A Town card row with no photo of the Event, `extra` added to its card.
    private func card(_ extra: String) throws -> FeedCardItem {
        let json = """
        [{"id":"e1","recurrence":null,"leaves_at":"2026-12-04T17:00:00+00:00",
          "card":{"id":"e1","title":"500 Card Game","event_date":"2026-12-03","start_time":"1:30 PM",
          "location":"American Legion","image_url":null,"category":null,"club_name":null,"source_name":"American Legion",
          "end_at":null,"all_day":false,"created_at":"2026-11-30T16:08:20+00:00","going_count":0,"going":false\(extra)}}]
        """
        return try XCTUnwrap(CommunityAPI.townFeedRows(from: Data(json.utf8)).map { TownFeed.card($0) }.first)
    }

    func testTheFramedCardShowsThePlacesLogoElseTheHostsElseTheYellow() throws {
        let place = try card(##","place_picture":{"url":"https://x/legion.webp","kind":"logo","hue":214},"host_picture":{"url":"https://x/host.webp","kind":"logo","hue":20}"##)
        XCTAssertTrue(place.isPhotoless)
        XCTAssertEqual(place.framedLogo?.url, URL(string: "https://x/legion.webp"), "its place's logo first")
        XCTAssertEqual(place.framedLogo?.hue, 214, "with the logo's hue for its tint")

        let host = try card(##","host_picture":{"url":"https://x/host.webp","kind":"logo","hue":20}"##)
        XCTAssertEqual(host.framedLogo?.url, URL(string: "https://x/host.webp"), "else its host's")

        let person = try card(##","host_picture":{"url":"https://x/face.jpg","kind":"photo"}"##)
        XCTAssertNil(person.framedLogo, "a host's photo is no logo: the yellow card")
        XCTAssertNil(try card("").framedLogo, "nothing: the yellow card")
    }

    /// The mock's "Luminary Walk": 58 pt breaks "Luminary" in a narrow room, so it shrinks until the word fits whole.
    func testTheYellowTitleShrinksRatherThanBreakAWord() throws {
        let font = try XCTUnwrap(UIFont(name: Face.eventHeadline, size: 58), "the event face is in the app")
        let word = ("Luminary" as NSString).size(withAttributes: [.font: font]).width
        let room = CGSize(width: word - 20, height: 400)
        let size = FramedTitleFit.size("Luminary Walk", in: room)

        XCTAssertLessThan(size, FramedTitleFit.largest)
        XCTAssertTrue(FramedTitleFit.fits("Luminary Walk", size: size, in: room))
        XCTAssertFalse(FramedTitleFit.fits("Luminary Walk", size: size + 1, in: room), "the largest that fits, no smaller")
        let shrunk = try XCTUnwrap(UIFont(name: Face.eventHeadline, size: size))
        XCTAssertLessThanOrEqual(("Luminary" as NSString).size(withAttributes: [.font: shrunk]).width, room.width)
    }

    func testAShortTitleKeepsTheLargestSizeAndALongOneFitsItsHeight() {
        let room = CGSize(width: 314, height: 250)
        XCTAssertEqual(FramedTitleFit.size("Bingo", in: room), FramedTitleFit.largest)

        let long = "Christmas Cookie Decorating Workshop for Kids and Their Grown-Ups at the Library"
        let size = FramedTitleFit.size(long, in: room)
        XCTAssertLessThan(size, FramedTitleFit.largest, "too many lines at 58 for its room")
        XCTAssertTrue(FramedTitleFit.fits(long, size: size, in: room))
    }

    /// The logo's tint is the share card's pale look, from the logo's backdrop hue in degrees.
    func testTheLogosTintIsTheSharePaleLookOfItsHue() {
        XCTAssertEqual(ShareLook.pale(degrees: nil), .paleGrey, "a grey logo: the pale warm grey")
        let legion = ShareLook.pale(degrees: 214)
        XCTAssertEqual(legion.top, ShareLook.hsv(214.0 / 360, 0.05, 0.97))
        XCTAssertEqual(legion.foot, ShareLook.hsv(214.0 / 360, 0.11, 0.92))
        XCTAssertFalse(legion.dark, "ink words on it")
        XCTAssertEqual(ShareLook.pale(degrees: 0), ShareLook.pale(degrees: 360), "all the way round is the same red")
    }

    /// Jesse: "grow 105. 20 percent dim"; under Reduce Motion the picture holds still and the dim alone says it.
    func testThePictureGrowsFivePercentAndTheRestDimsTwenty() {
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: true, reduceMotion: false), 1.05)
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: false, reduceMotion: false), 1)
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: true, reduceMotion: true), 1)
        XCTAssertEqual(FeedMotion.pressDim, 0.20)
    }
}
