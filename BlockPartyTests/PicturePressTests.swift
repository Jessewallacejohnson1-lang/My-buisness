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
        let window = try show(host, size)
        defer { window.isHidden = true }

        let shot = try await dimmed(window, x: 5, y: 5)
        XCTAssertEqual(light(shot, x: 5, y: 5), 204, accuracy: 6, "the screen dims by a fifth")
        XCTAssertGreaterThan(light(shot, x: 196, y: Int(top) + 40), 250, "the photo stays lit")
        XCTAssertLessThan(light(shot, x: Int(m.side) + 1, y: Int(top) + 1), 210, "the photo's corner is round")
        XCTAssertLessThan(light(shot, x: 360, y: Int(top + m.photo + m.nameTop) + 8), 210, "no box beside the name")
    }

    /// A bar over a pressed picture dims whole, and a ground fading out over it dims less and less (backlog 159, B): it
    /// used to keep a bright slot the size of the picture.
    func testABarOverAPressedPictureDimsWithTheScreen() async throws {
        let host = UIHostingController(rootView: ZStack(alignment: .top) {
            Color.white
            Color.white.frame(width: 300, height: 300).press(.picture(corner: 0), down: true).padding(.top, 50)
            Color.white.frame(width: 393, height: 40).dimsOverPicture(in: TopBarShape()).padding(.top, 50)
            Color.clear.frame(width: 393, height: 100).dimsOverPicture(fadingFrom: 0, to: 1).padding(.top, 250)
        }
        .picturePressDim())
        host.safeAreaRegions = []
        let window = try show(host, CGSize(width: 393, height: 400))
        defer { window.isHidden = true }

        let shot = try await dimmed(window, x: 5, y: 380)
        XCTAssertLessThan(light(shot, x: 196, y: 70), 210, "the bar dims over the picture")
        XCTAssertGreaterThan(light(shot, x: 196, y: 180), 250, "the picture stays lit under it")
        XCTAssertGreaterThan(light(shot, x: 196, y: 255), 245, "the fade starts lit")
        XCTAssertLessThan(light(shot, x: 196, y: 347), 216, "and ends as dark as the rest")
    }

    func testACardWithNoPhotoSquishes() {
        var group = TownGroup(id: "g", name: "Book club")
        XCTAssertEqual(GroupsTabCard.press(group), .squish)
        group.imageUrl = URL(string: "https://example.com/g.jpg")!
        XCTAssertEqual(GroupsTabCard.press(group), .pictureInside)
    }

    /// A window with no scene draws nothing, and its black shot would pass for a dim.
    private func show(_ host: UIViewController, _ size: CGSize) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        return window
    }

    /// The window once its dim is all in. The dim waits `FeedMotion.dimAfter`, then comes in: poll until the page at x, y
    /// is grey and as grey as a tenth of a second before. Its first grey under 210 was once the bar's 210 on GitHub.
    private func dimmed(_ window: UIWindow, x: Int, y: Int) async throws -> CGImage? {
        var shot = draw(window), before = 255
        for _ in 0..<50 {
            let now = light(shot, x: x, y: y)
            if now <= 210, now == before { break }
            before = now
            try await Task.sleep(for: .milliseconds(100))
            shot = draw(window)
        }
        return shot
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

/// framed-card 04: what counts as a photo of a Group's.
@MainActor
final class GroupPhotoTests: XCTestCase {
    /// Its photo, its own or its meeting Place's, is a photo; its logo, or its initials when it has neither, keeps the
    /// squish.
    func testOnlyAGroupsPhotoIsAPhoto() {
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
