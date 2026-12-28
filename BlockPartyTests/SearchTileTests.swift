//
//  SearchTileTests.swift
//  BlockPartyTests — which photo a Search tile wears (`SearchTile`, BP app backlog 89): one a day, the same all
//  day, the next at the town's midnight, coming round to the first.
//

import XCTest
@testable import BlockParty

@MainActor
final class SearchTileTests: XCTestCase {

    /// A moment in the town's own time.
    private func town(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Town.gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testThePhotoHoldsThroughTheDayAndStepsAtTheTownsMidnight() {
        let morning = SearchTile.photo(.businesses, on: town(2026, 12, 20, 0, 1))
        XCTAssertEqual(morning, SearchTile.photo(.businesses, on: town(2026, 12, 20, 23, 59)))
        XCTAssertNotEqual(morning, SearchTile.photo(.businesses, on: town(2026, 12, 21, 0, 0)))
        XCTAssertEqual(SearchTile.day(town(2026, 12, 21, 0, 0)), SearchTile.day(town(2026, 12, 20, 23, 59)) + 1)
    }

    func testEveryTileComesRoundToItsFirstPhoto() {
        let start = town(2026, 12, 20, 12)
        for chip in SearchChip.allCases where chip != .all {
            let photos = SearchTile.photos(chip)
            var seen: [SearchTile.Photo] = []
            for step in 0..<photos.count {
                seen.append(SearchTile.photo(chip, on: Town.gregorian.date(byAdding: .day, value: step, to: start)!)!)
            }
            XCTAssertEqual(Set(seen.map(\.name)), Set(photos.map(\.name)), "\(chip) shows each photo once a round")
            XCTAssertEqual(SearchTile.photo(chip, on: Town.gregorian.date(byAdding: .day, value: photos.count, to: start)!),
                           seen.first, "\(chip) comes round")
        }
    }

    /// The day the clocks go back is one day, not two.
    func testTheDayTheClocksGoBackIsOneDay() {
        XCTAssertEqual(SearchTile.day(town(2026, 11, 1, 0, 30)), SearchTile.day(town(2026, 11, 1, 23, 30)))
        XCTAssertEqual(SearchTile.day(town(2026, 11, 2, 0, 0)), SearchTile.day(town(2026, 11, 1, 0, 30)) + 1)
    }

    /// A phone whose clock reads a day before the count began still gets a photo.
    func testADayBeforeTheCountStillHasAPhoto() {
        XCTAssertNotNil(SearchTile.photo(.events, on: town(2025, 6, 1, 12)))
    }

    /// Every photo fills its tile at 3 pixels a point on a 402 pt phone, two tiles across, so none is drawn enlarged
    /// (Jesse, 2026-12-20: "make sure all the photos are high resolution").
    func testEveryPhotoIsBigEnoughForItsTile() throws {
        let width = (402 - 2 * SearchMetric.side - SearchMetric.tileGap) / 2
        // The three rows' room there with nothing waiting over the map (BP app backlog 148): the tallest they stand.
        let tile = SearchMetric.tile(in: 428)
        XCTAssertEqual(tile, 136)
        for chip in SearchChip.allCases {
            for photo in SearchTile.photos(chip) {
                let image = try XCTUnwrap(UIImage(named: "search-tile-\(photo.name).jpg")?.cgImage, photo.name)
                XCTAssertGreaterThanOrEqual(CGFloat(image.width), width * 3, photo.name)
                XCTAssertGreaterThanOrEqual(CGFloat(image.height),
                                            (chip == .calendar ? SearchMetric.tallTile(tile) : tile) * 3, photo.name)
            }
        }
    }

    /// The three rows and their gaps fill the room exactly; with too little they keep their least and the page scrolls.
    func testTheTilesFillTheirRoom() {
        for room: CGFloat in [300, 428, 510] {
            let tile = SearchMetric.tile(in: room)
            XCTAssertEqual(SearchMetric.tallTile(tile) + SearchMetric.tileGap + tile, room, accuracy: 0.01)
        }
        XCTAssertEqual(SearchMetric.tile(in: 100), SearchMetric.tileLeast)
    }

    /// Every photo is in the app, and has its foot colour.
    func testEveryPhotoIsBundledWithItsColour() {
        for chip in SearchChip.allCases {
            for photo in SearchTile.photos(chip) {
                XCTAssertNotNil(UIImage(named: "search-tile-\(photo.name).jpg"), photo.name)
                XCTAssertNotNil(Hue.searchTileFoot[photo.name], photo.name)
            }
        }
    }
}
