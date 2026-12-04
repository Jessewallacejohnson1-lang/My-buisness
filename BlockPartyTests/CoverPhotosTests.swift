//
//  CoverPhotosTests.swift
//  BlockPartyTests — a page's cover photos, the Place page's and the Group page's (BP app codebase-health-3 14):
//  a failed photo leaves and the pager stays on a real one, the counter and the spoken words, and the credit
//  following the photo on screen.
//

import XCTest
@testable import BlockParty

@MainActor
final class CoverPhotosTests: XCTestCase {
    private func photo(_ name: String, credit: String? = nil, site: String? = nil) -> PlacePicture {
        PlacePicture(url: URL(string: "https://x/\(name).jpg")!, kind: .photo, credit: credit,
                     site: site.flatMap { URL(string: $0) })
    }

    private lazy var all = [photo("a", site: "https://www.krewemn.com/about"),
                            photo("b", credit: "Tomruen · CC BY-SA 4.0"),
                            photo("c")]

    func testAFailedPhotoLeavesAndThePagerStaysOnARealOne() {
        var cover = CoverPhotos()
        cover.page = 2
        cover.fail(all[0].url, of: all)
        XCTAssertEqual(cover.photos(all).map(\.url), [all[1].url, all[2].url])
        XCTAssertEqual(cover.page, 1, "past the end, it steps back onto the last photo left")

        cover.fail(all[2].url, of: all)
        XCTAssertEqual(cover.page, 0)
        cover.fail(all[1].url, of: all)
        XCTAssertEqual(cover.photos(all), [])
        XCTAssertEqual(cover.page, 0, "none left: page 0, never -1")
    }

    func testAFailureBehindThePageKeepsItsNumber() {
        var cover = CoverPhotos()
        cover.page = 0
        cover.fail(all[2].url, of: all)
        XCTAssertEqual(cover.page, 0)
        XCTAssertEqual(cover.current(cover.photos(all)), all[0])
    }

    func testTheCounterAndTheSpokenWords() {
        var cover = CoverPhotos()
        cover.page = 1
        XCTAssertEqual(cover.counter(all), "2/3")
        XCTAssertEqual(cover.spoken(all), "Photo 2 of 3, by Tomruen · CC BY-SA 4.0")
        cover.page = 0
        XCTAssertEqual(cover.spoken(all), "Photo 1 of 3, by krewemn", "a site's photo is by the site")
        cover.page = 2
        XCTAssertEqual(cover.spoken(all), "Photo 3 of 3", "no credit, no by")
        cover.page = nil
        XCTAssertEqual(cover.counter(all), "1/3", "no page reads as the first")
    }

    func testOnePhotoShowsNoCounterAndItsCreditSaysItself() {
        var cover = CoverPhotos()
        let one = [all[1]]
        cover.shown = [one[0].url]
        XCTAssertNil(cover.counter(one))
        XCTAssertEqual(cover.credit(one)?.spoken, true)
        XCTAssertEqual(cover.spoken(one), "Photo 1 of 1, by Tomruen · CC BY-SA 4.0")
    }

    func testTheCreditFollowsThePhotoOnScreenOnceItIsDrawn() {
        var cover = CoverPhotos()
        cover.page = 1
        XCTAssertNil(cover.credit(all), "not drawn yet: the credit waits")
        cover.shown = [all[1].url]
        XCTAssertEqual(cover.credit(all),
                       CoverPhotos.Credit(line: "Tomruen · CC BY-SA 4.0", photo: all[1].url, spoken: false))
        cover.page = 2
        cover.shown.insert(all[2].url)
        XCTAssertNil(cover.credit(all), "a photo with no credit shows none")
        cover.page = 0
        cover.shown.insert(all[0].url)
        XCTAssertEqual(cover.credit(all)?.line, "krewemn")
        XCTAssertEqual(cover.credit(all)?.photo, all[0].url, "a tap reports the photo on screen")
    }
}
