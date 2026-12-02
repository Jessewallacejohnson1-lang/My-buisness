//
//  LaunchMotionTests.swift
//  Block Party — the launch is Robinhood's opening, as on the mock Jesse approved (BP app
//  references/robinhood-opening, 2026-12-01: "try 275", "yes today and keep made by jesse"):
//  BlockParty. standing still where Robinhood's feather stands, held; then (2026-12-02, the drop
//  mock: "it just clicks together mid-air and then drops down") Bp! drops into the tab bar's and
//  the yellow opens from there, or, with nowhere to land, the yellow fades.
//

import XCTest
import SwiftUI
@testable import BlockParty

final class LaunchMotionTests: XCTestCase {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()      // BlockPartyTests
        .deletingLastPathComponent()      // repo root

    private static let phone = CGSize(width: 402, height: 874)
    /// The tab bar's Bp! on an iPhone 16 Pro, about where the bar puts it.
    private static let tab = CGRect(x: 110, y: 815, width: 39.15, height: 22)
    private let drop = LaunchMotion(screen: phone, ending: .tab(tab))
    private let fade = LaunchMotion(screen: phone, ending: .fade)
    private var top: Double { LaunchMotion.hold + LaunchMotion.crouch + LaunchMotion.hop }

    /// Its middle 260 pt down an iPhone 16 Pro, as the feather's on Jesse's screenshot.
    func testTheNameSitsWhereRobinhoodsFeatherDoes() {
        let middle = LaunchMotion.nameCentre(in: Self.phone)
        XCTAssertEqual(middle.x, 201, accuracy: 0.01)
        XCTAssertEqual(middle.y, 260, accuracy: 0.1)
        // On a bigger phone it keeps its share of the way down.
        XCTAssertEqual(LaunchMotion.nameCentre(in: CGSize(width: 440, height: 956)).y, 284.4, accuracy: 0.1)
    }

    /// The iPhone's launch picture and the app's first frame are one still: the launch screen draws
    /// `LaunchName` at the same share of the way down, at the picture's own size (the 275 pt word,
    /// drawn by BP app references/robinhood-opening/make_still.py), and the first frame draws the
    /// whole word there.
    func testTheLaunchScreenIsTheSameStill() throws {
        let board = try String(contentsOf: Self.root.appendingPathComponent("BlockParty/LaunchScreen.storyboard"), encoding: .utf8)
        XCTAssertTrue(board.contains(#"image="LaunchName""#))
        let centre = try XCTUnwrap(board.components(separatedBy: "\n").first { $0.contains(#"id="launch-still-y""#) })
        let digits = try XCTUnwrap(centre.range(of: #"(?<=multiplier=")[0-9.]+"#, options: .regularExpression))
        let multiplier = try XCTUnwrap(Double(centre[digits]))
        XCTAssertEqual(multiplier / 2, Double(LaunchMotion.nameDown), accuracy: 0.0001)
        let picture = try XCTUnwrap(UIImage(named: "LaunchName"))
        XCTAssertEqual(picture.size, CGSize(width: 305, height: 90))
        for motion in [drop, fade] {
            let still = motion.frame(at: 0)
            XCTAssertEqual(still.foot.y - still.height / 2, 260, accuracy: 0.1)
            XCTAssertEqual(still.width, LaunchMotion.nameInk.width, accuracy: 0.01)
            XCTAssertEqual(still.squash, CGSize(width: 1, height: 1))
            XCTAssertFalse(still.bp)
            XCTAssertEqual(motion.frame(at: LaunchMotion.hold), still, "it holds")
        }
    }

    /// With nowhere to land, nothing moves: the yellow is whole through the hold, then fades in
    /// 0.30 s and is done.
    func testWithNoTabTheStillFades() {
        let half = fade.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade / 2)
        XCTAssertGreaterThan(half.yellow, 0)
        XCTAssertLessThan(half.yellow, 0.5, "the mock's ease-out is past halfway by half time")
        XCTAssertEqual(half.foot, fade.frame(at: 0).foot)
        let end = fade.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade)
        XCTAssertEqual(end.yellow, 0)
        XCTAssertTrue(end.done)
        XCTAssertNil(end.hole)
    }

    /// The word hops up, and at the top it clicks together into Bp! (Jesse, 2026-12-02): faster
    /// and faster, the word's width becoming Bp!'s, where Bp! takes over.
    func testTheWordHopsThenClicksIntoBpAtTheTop() {
        let still = drop.frame(at: 0), atTop = drop.frame(at: top)
        XCTAssertLessThan(atTop.foot.y, still.foot.y - 20, "it hops up")
        XCTAssertEqual(atTop.squeeze, 0, accuracy: 0.001)
        let mid = drop.frame(at: top + LaunchMotion.click / 2)
        XCTAssertEqual(mid.foot.x, atTop.foot.x, accuracy: 0.01, "it clicks in the air, not moving")
        XCTAssertEqual(mid.foot.y, atTop.foot.y, accuracy: 0.01, "it clicks in the air, not moving")
        XCTAssertLessThan(mid.squeeze, 0.25, "slow, then snapping shut")
        // A tenth of a millisecond either side of the click's end (times add up a hair off).
        let clicked = drop.frame(at: top + LaunchMotion.click + 0.0001)
        XCTAssertTrue(clicked.bp)
        XCTAssertEqual(clicked.width, clicked.height * LaunchMotion.markAspect, accuracy: 0.01)
        XCTAssertEqual(drop.frame(at: top + LaunchMotion.click - 0.0001).width, clicked.width, accuracy: 1.5,
                       "the word is Bp!'s width when Bp! takes over")
    }

    /// Bp! lands on the tab bar's own Bp!, its size, and the circle opens from it; the tab bar
    /// dips to catch it; the launch is done once the squash has died down.
    func testBpLandsOnTheTabsBpAndTheCircleOpensFromIt() throws {
        let tab = Self.tab
        let landed = drop.frame(at: LaunchMotion.landsAt + 0.0001)
        XCTAssertTrue(landed.landed)
        XCTAssertEqual(landed.foot.x, tab.midX, accuracy: 0.01)
        XCTAssertEqual(landed.foot.y, tab.maxY, accuracy: 0.05)
        XCTAssertEqual(landed.height, tab.height, accuracy: 0.01)
        XCTAssertEqual(landed.width, tab.width, accuracy: 0.05)
        let hole = try XCTUnwrap(landed.hole)
        XCTAssertEqual(hole.centre, CGPoint(x: tab.midX, y: tab.midY))
        XCTAssertEqual(hole.radius, 0, accuracy: 0.01)
        XCTAssertFalse(drop.frame(at: LaunchMotion.landsAt - 0.001).landed)

        let dip = drop.frame(at: LaunchMotion.landsAt + 0.08).tabDip
        XCTAssertGreaterThan(dip, 1)
        XCTAssertLessThanOrEqual(dip, 2.21)

        let open = drop.frame(at: LaunchMotion.landsAt + LaunchMotion.holeTime)
        let farCorner = hypot(tab.midX, tab.midY)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(open.hole).radius, farCorner)
        XCTAssertEqual(open.yellow, 0)
        let settles = LaunchMotion.landsAt + max(LaunchMotion.holeTime, LaunchMotion.landSettles)
        XCTAssertFalse(drop.frame(at: settles - 0.01).done)
        XCTAssertTrue(drop.frame(at: settles + 0.01).done)
        XCTAssertLessThan(settles, 2, "it plays in under 2 s")
    }

    /// No jumps: from the still to the tab, Bp! and the word move a little each frame, and the
    /// size carries through each beat.
    func testNothingJumps() {
        var last = drop.frame(at: 0)
        for ms in stride(from: 1, through: 1600, by: 1) {
            let now = drop.frame(at: Double(ms) / 1000)
            // Bp! falls faster and faster: about 10 pt a millisecond as it reaches the tab.
            XCTAssertLessThan(hypot(now.foot.x - last.foot.x, now.foot.y - last.foot.y), 12, "at \(ms) ms")
            XCTAssertLessThan(abs(now.height - last.height), 1, "at \(ms) ms")
            XCTAssertLessThan(abs(now.width - last.width), 12, "at \(ms) ms")
            last = now
        }
    }

    /// A tap is the launch's while the yellow is up and reaches the app once it's mostly gone
    /// (Jesse, 2026-11-02); `LaunchBallTests` taps at 300 and 1500 ms.
    func testATapReachesTheAppOnceTheYellowIsMostlyGone() {
        for motion in [drop, fade] { XCTAssertTrue(motion.frame(at: 0.3).takesTaps) }
        let fading = fade.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade / 2)
        XCTAssertFalse(fading.takesTaps)
        XCTAssertFalse(fading.done)
        let opening = drop.frame(at: LaunchMotion.landsAt + LaunchMotion.holeTime * 0.95)
        XCTAssertFalse(opening.takesTaps)
        XCTAssertFalse(opening.done)
        XCTAssertTrue(drop.frame(at: LaunchMotion.landsAt + 0.1).takesTaps, "the circle has only begun")
        XCTAssertFalse(drop.frame(at: 1.5).takesTaps)
        XCTAssertTrue(fade.frame(at: 1.5).done)
    }

    /// The yellow only ever goes one way.
    func testTheYellowNeverComesBack() {
        for motion in [drop, fade] {
            var last = 1.0
            for ms in stride(from: 0, through: 1600, by: 5) {
                let yellow = motion.frame(at: Double(ms) / 1000).yellow
                XCTAssertLessThanOrEqual(yellow, last, "at \(ms) ms")
                last = yellow
            }
        }
    }
}
