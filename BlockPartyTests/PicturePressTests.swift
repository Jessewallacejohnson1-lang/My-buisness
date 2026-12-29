//
//  PicturePressTests.swift
//  The Picture press (BP app framed-card 01): the picture's grow and the dim around the card.
//

import XCTest
@testable import BlockParty

@MainActor
final class PicturePressTests: XCTestCase {

    /// Jesse: "grow 105. 20 percent dim"; under Reduce Motion the picture holds still and the dim alone says it.
    func testThePictureGrowsFivePercentAndTheRestDimsTwenty() {
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: true, reduceMotion: false), 1.05)
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: false, reduceMotion: false), 1)
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: true, reduceMotion: true), 1)
        XCTAssertEqual(FeedMotion.pressDim, 0.20)
    }
}

/// framed-card 04: a Search row whose picture is a photo takes the Picture press; a face, a logo or a row whose
/// photo failed keeps the row's shade (Jesse at Check-in 1: logos and faces keep their press).
@MainActor
final class PicturePressRowTests: XCTestCase {
    private let photo = SearchItem.Photo.bundled("downtown")

    func testAPhotoRowTakesThePicturePress() {
        let place = SearchItem(id: "p", kind: .business, name: "Downtown", photo: photo)
        XCTAssertEqual(ItemRow.press(place, photoFailed: false), .picture(corner: 0))
    }

    func testAFaceALogoOrAFailedPhotoKeepsTheRowShade() {
        let person = SearchItem(id: "u", kind: .person, name: "Sam", photo: photo)
        XCTAssertEqual(ItemRow.press(person, photoFailed: false), .row)
        let place = SearchItem(id: "p", kind: .business, name: "Downtown", photo: photo)
        XCTAssertEqual(ItemRow.press(place, photoFailed: true), .row)
        XCTAssertEqual(ItemRow.press(SearchItem(id: "q", kind: .business, name: "Birdie's"), photoFailed: false), .row)
    }
    /// Only a Group's photo, its own or its meeting Place's, takes the Picture press; its logo, or its initials when it
    /// has neither, keeps the squish.
    func testOnlyAGroupPhotoTakesThePicturePress() {
        let url = URL(string: "https://example.com/g.jpg")!
        var group = TownGroup(id: "g", name: "Book club")
        XCTAssertFalse(YouGroupPicture.isPhoto(group))
        XCTAssertFalse(YouGroupPicture.isPhoto(nil))
        XCTAssertFalse(YouGroupPicture.draws(group), "initials: no wash, no dark fade")
        group.photos = [PlacePicture(url: url, kind: .photo)]
        XCTAssertTrue(YouGroupPicture.isPhoto(group), "the same photo on every screen, Messages too")
        XCTAssertTrue(YouGroupPicture.draws(group))
        group.photos = []
        group.imageUrl = url
        XCTAssertTrue(YouGroupPicture.isPhoto(group))
        group.logo = PlacePicture(url: url, kind: .logo, hue: 7)
        XCTAssertFalse(YouGroupPicture.isPhoto(group))
    }
}
