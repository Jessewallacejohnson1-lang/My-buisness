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
