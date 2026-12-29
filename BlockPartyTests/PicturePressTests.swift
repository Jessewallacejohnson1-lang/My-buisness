//
//  PicturePressTests.swift
//  The Picture press (BP app framed-card 01): the picture's grow and the dim around the card.
//

import SwiftUI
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

/// The Groups tab's card under a finger: only its photo stays lit. The dim used to be cut to the whole button, a square
/// white box round the photo and its words (Jesse, 2026-12-29: "that square ... doesn't look good").
@MainActor
final class GroupCardPressTests: XCTestCase {

    func testOnlyThePhotoStaysLitUnderAFinger() async throws {
        let m = GroupsTabCardMetric.self
        let size = CGSize(width: 393, height: 400), top: CGFloat = 60
        let host = UIHostingController(rootView: ZStack(alignment: .top) {
            Color.white
            MeetupCard(label: nil, name: "Book club", lines: ["Private"]) { Color.white } corner: { EmptyView() }
                .press(.pictureInside, down: true)
                .padding(.horizontal, m.side)
                .padding(.top, top)
        }
        .picturePressDim())
        host.safeAreaRegions = []
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }

        // The dim waits `FeedMotion.dimAfter`, then comes in: poll until the page beside the card has gone grey.
        var shot = draw(window)
        for _ in 0..<50 where light(shot, x: 5, y: 5) > 210 {
            try await Task.sleep(for: .milliseconds(100))
            shot = draw(window)
        }
        XCTAssertLessThan(light(shot, x: 5, y: 5), 210, "the screen dims")
        XCTAssertGreaterThan(light(shot, x: 196, y: Int(top) + 40), 250, "the photo stays lit")
        XCTAssertLessThan(light(shot, x: Int(m.side) + 1, y: Int(top) + 1), 210, "the photo's corner is round")
        XCTAssertLessThan(light(shot, x: 360, y: Int(top + m.photo + m.nameTop) + 8), 210, "no box beside the name")
    }

    func testACardWithNoPhotoSquishes() {
        var group = TownGroup(id: "g", name: "Book club")
        XCTAssertEqual(GroupsTabCard.press(group), .squish)
        group.imageUrl = URL(string: "https://example.com/g.jpg")!
        XCTAssertEqual(GroupsTabCard.press(group), .pictureInside)
    }

    private func draw(_ window: UIWindow) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }.cgImage
    }

    /// How light the pixel at x, y from the top left is, 0 to 255.
    private func light(_ image: CGImage?, x: Int, y: Int) -> Int {
        guard let image else { return -1 }
        var rgba = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &rgba, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: -x, y: y + 1 - image.height, width: image.width, height: image.height))
        return Int(rgba[0])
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
    /// Only a Group's own photo takes the Picture press; its logo, or the glyph when it has neither, keeps the squish.
    func testOnlyAGroupPhotoTakesThePicturePress() {
        let url = URL(string: "https://example.com/g.jpg")!
        var group = TownGroup(id: "g", name: "Book club")
        XCTAssertFalse(YouGroupPicture.isPhoto(group))
        XCTAssertFalse(YouGroupPicture.isPhoto(nil))
        group.imageUrl = url
        XCTAssertTrue(YouGroupPicture.isPhoto(group))
        group.logo = PlacePicture(url: url, kind: .logo, hue: 7)
        XCTAssertFalse(YouGroupPicture.isPhoto(group))
    }
}
