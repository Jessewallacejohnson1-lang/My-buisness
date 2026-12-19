//
//  NeighbourPostCardTests.swift
//  BlockPartyTests — which card a neighbour's post gets (BP app post-card 04): with a photo, the post card a business's
//  News has; with none, Facebook's post as before. Read from the Town feed's sample rows, as `get_town_feed` sends them.
//

import XCTest
@testable import BlockParty

final class NeighbourPostCardTests: XCTestCase {

    private func posts() -> [TownPost] {
        TownFixtures.postSamples(now: Date()).compactMap {
            if case .post(let post) = $0.item { return post }
            return nil
        }
    }

    func testAPostWithPhotosIsThePostCard() throws {
        let post = try XCTUnwrap(posts().first { $0.id == "sample-post-1" })
        XCTAssertEqual(post.photos.count, 4)
        XCTAssertTrue(post.drawsAsPostCard)
    }

    func testAPostWithNoPhotoKeepsTodaysCard() throws {
        let post = try XCTUnwrap(posts().first { $0.id == "sample-post-2" })
        XCTAssertNil(post.photo)
        XCTAssertFalse(post.drawsAsPostCard)
    }
}
