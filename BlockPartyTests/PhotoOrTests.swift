//
//  PhotoOrTests.swift
//  Block Party — a picture that can't load shows what "no picture" shows (BP app codebase-health-5 04).
//

import SwiftUI
import XCTest
@testable import BlockParty

/// `PhotoOr` on screen, through the real loader: a link with nothing behind it is a dead link, and a bundled town
/// photo a good one.
@MainActor
final class PhotoOrTests: XCTestCase {

    private var window: UIWindow?

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
    }

    /// On screen, so the photo starts its read.
    private func show(_ view: some View) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view.frame(width: 80, height: 80))
        window.isHidden = false
        self.window = window
    }

    private func shows(_ name: String, inverted: Bool = false) -> XCTestExpectation {
        let expectation = expectation(description: name)
        expectation.isInverted = inverted
        // A view can come on screen twice.
        expectation.assertForOverFulfill = false
        return expectation
    }

    func testADeadLinkShowsTheFallback() async throws {
        let fallback = shows("the fallback")
        let dead = FileManager.default.temporaryDirectory.appendingPathComponent("no-photo-\(UUID().uuidString).jpg")
        try show(PhotoOr(dead, loadingFill: Hue.fill) { Color.clear.onAppear { fallback.fulfill() } })
        await fulfillment(of: [fallback], timeout: 10)
    }

    /// A photo the screen dresses itself hands the failure on the same way (a logo on its disc, Search's saved photo).
    func testADressedDeadLinkShowsTheFallback() async throws {
        let fallback = shows("the fallback")
        let dead = FileManager.default.temporaryDirectory.appendingPathComponent("no-photo-\(UUID().uuidString).jpg")
        try show(PhotoOr(dead) { url, failed in
            FeedCardURLPhoto(url: url, onFailure: failed).padding(8)
        } fallback: {
            Color.clear.onAppear { fallback.fulfill() }
        })
        await fulfillment(of: [fallback], timeout: 10)
    }

    func testNoLinkShowsTheFallback() async throws {
        let fallback = shows("the fallback")
        try show(PhotoOr(nil, loadingFill: Hue.fill) { Color.clear.onAppear { fallback.fulfill() } })
        await fulfillment(of: [fallback], timeout: 10)
    }

    func testAGoodLinkNeverShowsTheFallback() async throws {
        let good = try XCTUnwrap(Bundle.main.url(forResource: "downtown", withExtension: "jpg"))
        let photo = shows("the photo"), fallback = shows("the fallback", inverted: true)
        try show(PhotoOr(good, onReady: { photo.fulfill() }, loadingFill: Hue.fill) {
            Color.clear.onAppear { fallback.fulfill() }
        })
        await fulfillment(of: [photo], timeout: 30)
        await fulfillment(of: [fallback], timeout: 1)
    }
}
