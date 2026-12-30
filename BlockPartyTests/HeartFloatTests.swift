//
//  HeartFloatTests.swift
//  Block Party — a like sends up the small hearts of the approved mock (BP app
//  references/heart-float, Jesse's yes on 2026-12-28: "Hearts, our pump"). Every expected number
//  is the mock's (`tracks.json` and `sample` in `mock.src.html`), so a drift in the port fails
//  here before anyone has to see it.
//

import XCTest
@testable import BlockParty

final class HeartFloatTests: XCTestCase {

    /// Four likes of 2, 3, 2 and 3 hearts; the first shows at 33 ms, a middle one at 83, the last
    /// at 167; every heart has 33 samples, 0.55 s.
    func testTheClipsFourLikes() {
        XCTAssertEqual(HeartFloat.likes.map(\.count), [2, 3, 2, 3])
        XCTAssertEqual(HeartFloat.likes.map { $0.map(\.startMs) }, [[33, 167], [33, 83, 167], [33, 167], [33, 83, 167]])
        for heart in HeartFloat.likes.joined() {
            XCTAssertEqual(heart.samples.count, 33)
            XCTAssertTrue(heart.samples.allSatisfy { $0.count == 4 })
        }
        // The last heart is gone 33 frames after it shows at 167 ms.
        XCTAssertEqual(HeartFloat.end(of: HeartFloat.likes[0]), 167 + 33 * HeartFloat.frameMs, accuracy: 0.0001)
    }

    /// A like plays the clip's likes by turns, and the hearts wait for the heart to turn red.
    func testLikesTakeTurns() {
        XCTAssertEqual(HeartFloat.like(after: 0).count, 2)
        XCTAssertEqual(HeartFloat.like(after: 1).count, 3)
        XCTAssertEqual(HeartFloat.like(after: 4).map(\.startMs), HeartFloat.likes[0].map(\.startMs))
        XCTAssertEqual(HeartFloat.waitMs, HeartPump.fillAt)
    }

    /// On a sample's frame the heart is that sample; between two it is the straight line between them.
    func testAHeartFollowsItsSamples() throws {
        let heart = HeartFloat.likes[0][0]
        XCTAssertEqual(HeartFloat.point(of: heart, at: 33), HeartFloat.Point(dx: 0, dy: -0.81, size: 0.35, tilt: -2))
        let third = try XCTUnwrap(HeartFloat.point(of: heart, at: 33 + 2 * HeartFloat.frameMs))
        XCTAssertEqual(third.dy, heart.samples[2][1], accuracy: 0.0001)
        let between = try XCTUnwrap(HeartFloat.point(of: heart, at: 33 + 2.5 * HeartFloat.frameMs))
        XCTAssertEqual(between.dy, (heart.samples[2][1] + heart.samples[3][1]) / 2, accuracy: 0.0001)
        XCTAssertEqual(between.size, (heart.samples[2][2] + heart.samples[3][2]) / 2, accuracy: 0.0001)
    }

    /// Nothing before the frame ahead of its first sample; it grows in over that frame, and is
    /// gone a frame after its last sample.
    func testAHeartGrowsInAndIsGone() throws {
        let heart = HeartFloat.likes[0][0]
        XCTAssertNil(HeartFloat.point(of: heart, at: 33 - HeartFloat.frameMs))
        let growing = try XCTUnwrap(HeartFloat.point(of: heart, at: 33 - HeartFloat.frameMs / 2))
        XCTAssertEqual(growing.size, 0.35 / 2, accuracy: 0.0001)
        let last = 33 + 32 * HeartFloat.frameMs
        let going = try XCTUnwrap(HeartFloat.point(of: heart, at: last + HeartFloat.frameMs / 2))
        XCTAssertEqual(going.size, heart.samples[32][2] / 2, accuracy: 0.0001)
        XCTAssertNil(HeartFloat.point(of: heart, at: last + HeartFloat.frameMs))
    }

    /// Every like's last heart is gone 787 ms after the tap: 70 ms of wait, 167 until it shows, 33 frames.
    func testTheLastHeartIsGone787msAfterTheTap() {
        for like in HeartFloat.likes {
            let flight = HeartFlight(hearts: like, start: .now)
            XCTAssertEqual(flight.end, 787, accuracy: 0.5)
        }
    }

    /// The clip's reach: the big hearts 1.36 of the button heart, the highest 4.17 widths above
    /// its middle, none more than 0.9 widths to a side.
    func testTheClipsReach() {
        let samples = HeartFloat.likes.joined().flatMap(\.samples)
        XCTAssertEqual(samples.map { $0[2] }.max(), 1.36)
        XCTAssertEqual(samples.map { $0[1] }.min(), -4.17)
        XCTAssertEqual(samples.map { abs($0[0]) }.max(), 0.9)
    }
}
