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

    /// A place's cover never fills the square: the host's logo does, as on its Event page; the host's logo goes before
    /// the place's; a place host's photo is its cover too (town-feed 100, Mission Nutrition at Holdingford High School).
    func testTheSquareNeverShowsAPlacesCover() {
        let coverURL = URL(string: "https://example.com/pressbox.webp")!
        let cover = FeedCardImageSource.placePhoto(coverURL, credit: nil)
        let hostLogo = URL(string: "https://example.com/mission.png")!
        var item = card("hydration", cover)
        item.place = cover
        item.placeCover = true
        item.host = FollowRow(targetType: .place, targetId: "m", name: "Mission Nutrition", kind: nil,
                              picture: hostLogo.absoluteString, pictureKind: "logo")
        XCTAssertNil(item.smallSquare.photo)
        XCTAssertEqual(item.smallSquare.logo, hostLogo)

        // A place host with only its photo: no picture, the first letter.
        item.host = FollowRow(targetType: .place, targetId: "h", name: "Holdingford High School", kind: nil,
                              picture: coverURL.absoluteString, pictureKind: "photo")
        XCTAssertNil(item.smallSquare.photo)
        XCTAssertNil(item.smallSquare.logo)

        // A Group with no picture of its own falls to its place's photo: that is a cover too.
        item.host = FollowRow(targetType: .club, targetId: "g", name: "Huskers Boosters", kind: nil,
                              picture: nil, pictureKind: nil)
        item.hostPicture = PlacePicture(url: coverURL, kind: .photo)
        XCTAssertNil(item.smallSquare.photo)

        // A neighbour's own photo still shows.
        let face = URL(string: "https://example.com/sam.jpg")!
        item.host = FollowRow(targetType: .profile, targetId: "s", name: "Sam", kind: nil,
                              picture: face.absoluteString, pictureKind: "photo")
        XCTAssertEqual(item.smallSquare.photo, face)

        // The place has only a logo: the host's logo still comes first.
        let schoolLogo = PlacePicture(url: URL(string: "https://example.com/huskers.png")!, kind: .logo)
        var logoOnly = card("logo", .placeLogo(schoolLogo))
        logoOnly.place = .placeLogo(schoolLogo)
        XCTAssertEqual(logoOnly.smallSquare.logo, schoolLogo.url)
        logoOnly.host = FollowRow(targetType: .place, targetId: "m", name: "Mission Nutrition", kind: nil,
                                  picture: hostLogo.absoluteString, pictureKind: "logo")
        XCTAssertEqual(logoOnly.smallSquare.logo, hostLogo)

        // Its own photo, a scene of its kind and its place's photo that is no cover still show.
        let own = card("own", .eventPhoto(URL(string: "https://example.com/own.jpg")!))
        XCTAssertEqual(own.smallSquare.photo, URL(string: "https://example.com/own.jpg"))
        var scene = card("scene", cover)
        scene.place = cover
        scene.scene = true
        XCTAssertEqual(scene.smallSquare.photo, coverURL)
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
