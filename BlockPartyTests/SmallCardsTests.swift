//
//  SmallCardsTests.swift
//  BlockPartyTests — the Town feed's small cards and Going section (BP app town-feed 87).
//

import XCTest
@testable import BlockParty

final class SmallCardsTests: XCTestCase {
    private func card(_ id: String, _ image: FeedCardImageSource = .fallback) -> FeedCardItem {
        FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: image, recurrence: nil,
                     goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
    }

    private func own(_ id: String) -> FeedCardItem {
        card(id, .eventPhoto(URL(string: "https://example.com/\(id).jpg")!))
    }

    private func big(_ cards: [FeedCardItem]) -> [String] {
        let ids = SmallCards.big(cards.map { ($0.id, $0) })
        return cards.map(\.id).filter(ids.contains)
    }

    /// The first with its own photo is big, then none for the next five Events; one with no photo never is.
    func testOneBigInEverySix() {
        let cards = [card("a"), own("b"), own("c"), own("d"), own("e"), own("f"), own("g"), own("h"), card("i")]
        XCTAssertEqual(big(cards), ["b", "h"])
        XCTAssertEqual(big([card("a"), card("b")]), [])
    }

    /// Its place's cover or a scene of its kind is not its own photo; games are not counted.
    func testOnlyItsOwnPhotoOrFlyerIsBig() {
        let place = FeedCardImageSource.placePhoto(URL(string: "https://example.com/p.jpg")!, credit: nil)
        var cover = card("cover", place)
        cover.place = place
        cover.placeCover = true
        var scene = card("scene", place)
        scene.scene = true
        var flyer = card("flyer", place)
        flyer.whole = true
        XCTAssertEqual(big([cover, scene, flyer]), ["flyer"])

        var game = own("game")
        game.game = try? JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Football", "teams": [{"name": "SJU", "short": "SJU"}, {"name": "Gustavus", "short": "Gustavus"}]}
            """.utf8))
        XCTAssertNotNil(game.game)
        // A game is neither big here nor one of the six: "b", five Events after "a", is big again.
        let cards = [own("a"), card("1"), card("2"), game, card("3"), card("4"), card("5"), own("b")]
        XCTAssertEqual(big(cards), ["a", "b"])
    }

    /// Going sits under the poster, and an Event shown there leaves the list below.
    func testGoingSitsUnderThePosterAndLeavesTheListBelow() {
        let entries = [card("a"), card("b"), card("c")].map { TownFeedEntry(card: $0, leavesAt: .distantFuture) }
        XCTAssertEqual(TownFeedItem.town(entries, eventOfTheDay: nil, going: [card("b")]).map(\.id),
                       ["going", "event:a", "event:c"])
        XCTAssertEqual(TownFeedItem.town(entries, eventOfTheDay: nil, going: []).map(\.id),
                       ["event:a", "event:b", "event:c"])
    }
}
