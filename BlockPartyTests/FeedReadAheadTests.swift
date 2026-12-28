//
//  FeedReadAheadTests.swift
//  BlockPartyTests — the Town feed asks for the pictures of the cards two screens below before they scroll on
//  (BP app tab-lag 03): how many cards that is, what each card asks for, and when a bitmap read ahead serves.
//

import XCTest
@testable import BlockParty

@MainActor
final class FeedReadAheadTests: XCTestCase {
    /// Two screens of a 402 pt column (iPhone 16 Pro): six 300 pt photo cards, or thirteen short white ones; one
    /// screen with Low Data Mode; near the list's end, what's left.
    func testTwoScreensBelow() {
        func ahead(_ count: Int, after index: Int, screens: CGFloat = 2, height: CGFloat = 300) -> Range<Int> {
            // A photo card holds one photo; a short white one none.
            FeedReadAhead.ahead(count: count, after: index, width: 402, screens: screens) { _ in (height, height > 200 ? 1 : 0) }
        }
        XCTAssertEqual(ahead(20, after: 0), 1..<7)
        XCTAssertEqual(ahead(20, after: 0, height: 140), 1..<14)
        XCTAssertEqual(ahead(20, after: 0, screens: 1), 1..<4)
        XCTAssertEqual(ahead(5, after: 3), 4..<5)
        XCTAssertEqual(ahead(5, after: 4), 5..<5)
        // Before the column is measured the first cards ask from the top.
        XCTAssertEqual(ahead(20, after: -1), 0..<6)
        // Only the cards it reads ahead for are looked at.
        var looked: [Int] = []
        _ = FeedReadAhead.ahead(count: 100, after: 10, width: 402, screens: 2) { looked.append($0); return (300, 1) }
        XCTAssertEqual(looked, Array(11..<17))
    }

    /// A window stops at about 12 photos (Jesse's pick): Search's Around town fills two screens with seven blocks of
    /// five, but reads three. Rows with no photo (faces, logos) stop only at two screens.
    func testAWindowHoldsAboutTwelvePhotos() {
        XCTAssertEqual(FeedReadAhead.ahead(count: 20, after: 0, width: 402, screens: 2) { _ in (268, 5) }, 1..<4)
        XCTAssertEqual(FeedReadAhead.ahead(count: 40, after: 0, width: 402, screens: 2) { _ in (76, 0) }, 1..<24)
    }

    /// A bitmap serves a frame it fills at its own size or larger (2% stretch at most); a flyer shown whole only has
    /// to fill one side.
    func testABitmapServesAFrameItFills() {
        XCTAssertTrue(FeedCardImageLoader.serves(width: 1110, height: 740, for: (1110, 740), fit: false))
        XCTAssertTrue(FeedCardImageLoader.serves(width: 1110, height: 740, for: (900, 600), fit: false))
        XCTAssertTrue(FeedCardImageLoader.serves(width: 1110, height: 740, for: (1120, 745), fit: false))
        XCTAssertFalse(FeedCardImageLoader.serves(width: 1110, height: 740, for: (1260, 840), fit: false))
        XCTAssertTrue(FeedCardImageLoader.serves(width: 600, height: 900, for: (1110, 900), fit: true))
        XCTAssertFalse(FeedCardImageLoader.serves(width: 600, height: 900, for: (1200, 1000), fit: true))
    }

    /// An Event card asks for its photo at the card's own shape, its host's logo and the faces going; with no photo,
    /// its place's logo.
    func testAnEventCardsPictures() {
        let photo = URL(string: "https://x/photo.jpg")!, logo = URL(string: "https://x/logo.png")!
        let face = URL(string: "https://x/face.jpg")!
        func card(_ image: FeedCardImageSource) -> FeedCardItem {
            FeedCardItem(id: "a", title: "a", dateChip: "", metaLine: "", image: image, recurrence: nil,
                         goingCount: 1, goingAvatars: [face], likeCount: 0, isLiked: false, isJoined: false)
        }
        var item = card(.placePhoto(photo, credit: nil, aspect: 1.5))
        item.hostPicture = PlacePicture(url: logo, kind: .logo)
        let pictures = FeedPictures.of(item, width: 370)
        XCTAssertEqual(pictures.photos, [.init(url: photo, box: CGSize(width: 370, height: 370 / 1.5))])
        XCTAssertEqual(pictures.logos, [logo])
        XCTAssertEqual(pictures.faces, [face])
        let white = FeedPictures.of(card(.placeLogo(PlacePicture(url: logo, kind: .logo))), width: 370)
        XCTAssertEqual(white.photos, [])
        XCTAssertEqual(white.logos, [logo])
        // A place's cover never shows on a small card, so its place's logo is read instead (town-feed 102).
        var covered = card(.placePhoto(photo, credit: nil, aspect: 1.5))
        covered.place = covered.image
        covered.placeCover = true
        covered.placeLogo = logo
        XCTAssertEqual(FeedPictures.of(covered, width: 370).photos, [])
        XCTAssertEqual(FeedPictures.of(covered, width: 370).logos, [logo])
        let hostLogo = URL(string: "https://x/host.png")!
        item.host = FollowRow(targetType: .place, targetId: "h", name: "Host", kind: nil,
                              picture: hostLogo.absoluteString, pictureKind: "logo")
        XCTAssertEqual(FeedPictures.of(item, width: 370).logos, [hostLogo], "the mark it draws: the host a tap opens")
    }

    /// The Splash screen waits for the photos of the cards on the first screen, small rows at their square, and for none
    /// below it (BP app backlog 138).
    func testTheFirstScreensPicturesStopAtTheScreensFoot() {
        func url(_ id: String) -> URL { URL(string: "https://x/\(id).jpg")! }
        func card(_ id: String) -> FeedCardItem {
            FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: .placePhoto(url(id), credit: nil, aspect: 1),
                         recurrence: nil, goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        }
        let items: [TownFeedItem] = [.event(card("big")), .today([card("t1"), card("t2")])]
            + (0..<20).map { .event(card("s\($0)")) }
        let first = FeedPictures.firstScreen(items, big: [items[0].id], size: CGSize(width: 402, height: 874))
        XCTAssertEqual(first.photos.prefix(3).map(\.url), ["big", "t1", "t2"].map(url))
        XCTAssertEqual(first.photos[1].box, CGSize(width: SmallCardMetric.picture, height: SmallCardMetric.picture))
        XCTAssertGreaterThan(first.photos[0].box.width, 300)
        XCTAssertLessThan(first.photos.count, 10, "nothing below the screen")
    }

    /// A regular game counts as the small row it draws, its two logos waited for, so the cards under it are too; and a
    /// host with a photo of its own is a face.
    func testTheFirstScreenCountsASmallGameAsARow() throws {
        func url(_ id: String) -> URL { URL(string: "https://x/\(id).jpg")! }
        let game = try JSONDecoder().decode(Game.self, from: Data("""
        {"sport": "Boys Basketball", "occasion": null,
         "teams": [{"name": "Albany", "short": "Albany", "logo": "https://x/a.png"},
                   {"name": "ROCORI", "short": "ROCORI", "logo": "https://x/r.png", "local": true}]}
        """.utf8))
        func card(_ id: String, game: Game? = nil) -> FeedCardItem {
            var item = FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: .placePhoto(url(id), credit: nil, aspect: 1),
                                    recurrence: nil, goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
            item.game = game
            return item
        }
        var hosted = card("h")
        hosted.hostPicture = PlacePicture(url: url("host"), kind: .photo)
        let items: [TownFeedItem] = (0..<4).map { .event(card("g\($0)", game: game)) } + [.event(hosted)]
        let first = FeedPictures.firstScreen(items, big: [], size: CGSize(width: 402, height: 874))
        XCTAssertEqual(first.photos.map(\.url), [url("h")])
        XCTAssertEqual(first.logos.count, 8)
        XCTAssertEqual(first.faces, [url("host")])
    }
}
