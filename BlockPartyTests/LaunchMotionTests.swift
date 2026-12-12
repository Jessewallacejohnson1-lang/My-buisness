//
//  LaunchMotionTests.swift
//  Block Party — the launch is Robinhood's opening, as on the mock Jesse approved (BP app
//  references/robinhood-opening, 2026-12-01: "try 275", "yes today and keep made by jesse"):
//  BlockParty. standing still where Robinhood's feather stands, held; then (2026-12-02: "copy the
//  cashapp opening ref pretty closly", BP app references/robinhood-opening/cashapp) the yellow
//  draws in to a circle that carries it, clicked into a +, down into the Post button, where the
//  circle becomes the button (five-tabs 17: "the splash screen yellow goes into and creates the plus
//  sign on the bottom right"); or, with nowhere to go, the word shoots out at you or the yellow fades.
//

import XCTest
import SwiftUI
@testable import BlockParty

final class LaunchMotionTests: XCTestCase {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()      // BlockPartyTests
        .deletingLastPathComponent()      // repo root

    private static let phone = CGSize(width: 402, height: 874)
    /// The Post button on an iPhone 16 Pro, where `PostButtonMetric.centre` puts it.
    private static let button = CGRect(x: 321, y: 793, width: 60, height: 60)
    private let close = LaunchMotion(screen: phone, ending: .button(button))
    private let fade = LaunchMotion(screen: phone, ending: .fade)
    private let shoot = LaunchMotion(screen: phone, ending: .zoom)
    private let under = LaunchMotion(screen: phone, ending: .under)

    /// How far the circle has shrunk toward its end, the button, `e` seconds into the close, 0 to 1.
    private func shrunk(_ e: Double) throws -> CGFloat {
        let start = try XCTUnwrap(close.frame(at: LaunchMotion.hold + 0.0001).disc).radius
        let end = Self.button.width / 2
        return (start - (try XCTUnwrap(close.frame(at: LaunchMotion.hold + e).disc).radius)) / (start - end)
    }

    /// Its middle 260 pt down an iPhone 16 Pro, as the feather's on Jesse's screenshot.
    func testTheNameSitsWhereRobinhoodsFeatherDoes() {
        let middle = LaunchMotion.nameCentre(in: Self.phone)
        XCTAssertEqual(middle.x, 201, accuracy: 0.01)
        XCTAssertEqual(middle.y, 260, accuracy: 0.1)
        // On a bigger phone it keeps its share of the way down.
        XCTAssertEqual(LaunchMotion.nameCentre(in: CGSize(width: 440, height: 956)).y, 284.4, accuracy: 0.1)
    }

    /// The iPhone's launch picture and the app's first frame are one still: the launch screen draws
    /// `LaunchWord` at the same share of the way down, at the picture's own size (the 275 pt word,
    /// drawn by BP app references/robinhood-opening/make_still.py), and the first frame draws the
    /// whole word there, on the whole yellow.
    func testTheLaunchScreenIsTheSameStill() throws {
        let board = try String(contentsOf: Self.root.appendingPathComponent("BlockParty/LaunchScreen.storyboard"), encoding: .utf8)
        XCTAssertTrue(board.contains(#"image="LaunchWord""#))
        let centre = try XCTUnwrap(board.components(separatedBy: "\n").first { $0.contains(#"id="launch-still-y""#) })
        let digits = try XCTUnwrap(centre.range(of: #"(?<=multiplier=")[0-9.]+"#, options: .regularExpression))
        let multiplier = try XCTUnwrap(Double(centre[digits]))
        XCTAssertEqual(multiplier / 2, Double(LaunchMotion.nameDown), accuracy: 0.0001)
        let picture = try XCTUnwrap(UIImage(named: "LaunchWord"))
        XCTAssertEqual(picture.size, CGSize(width: 305, height: 90))
        for motion in [close, fade] {
            let still = motion.frame(at: 0)
            XCTAssertEqual(still.centre.x, 201, accuracy: 0.01)
            XCTAssertEqual(still.centre.y, 260, accuracy: 0.1)
            XCTAssertEqual(still.width, LaunchMotion.nameInk.width, accuracy: 0.01)
            XCTAssertNil(still.disc)
            XCTAssertFalse(still.plus)
            XCTAssertEqual(motion.frame(at: LaunchMotion.hold), still, "it holds")
        }
    }

    /// Reduce Motion: nothing moves; the yellow is whole through the hold, then fades in 0.30 s and
    /// is done.
    func testWithReduceMotionTheStillFades() {
        let half = fade.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade / 2)
        XCTAssertGreaterThan(half.yellow, 0)
        XCTAssertLessThan(half.yellow, 0.5, "the mock's ease-out is past halfway by half time")
        XCTAssertEqual(half.centre, fade.frame(at: 0).centre)
        let end = fade.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade)
        XCTAssertEqual(end.yellow, 0)
        XCTAssertTrue(end.done)
        XCTAssertNil(end.disc)
    }

    /// With no tab bar to go to (signed out, on the Welcome), the word shoots out at you as the
    /// 2026-11-14 launch's did (Jesse, 2026-12-02: "the one that shoots at you", "only ... when
    /// someones logged out"): 6x, gone in under 0.1 s, the yellow gone in 0.18 s, the app settling
    /// from 105%.
    func testSignedOutTheWordShootsOutAtYou() {
        let still = shoot.frame(at: 0)
        XCTAssertEqual(still.backScale, 1.05, accuracy: 0.0001, "the app waits at 105% under the yellow")
        XCTAssertEqual(shoot.frame(at: LaunchMotion.hold), still, "it holds")
        var last = still
        for ms in stride(from: 355, through: 900, by: 5) {
            let now = shoot.frame(at: Double(ms) / 1000)
            XCTAssertGreaterThanOrEqual(now.zoom, last.zoom - 0.001, "it only comes at you, at \(ms) ms")
            XCTAssertLessThanOrEqual(now.markOpacity, last.markOpacity + 0.001, "at \(ms) ms")
            XCTAssertLessThanOrEqual(now.backScale, last.backScale + 0.0001, "at \(ms) ms")
            XCTAssertEqual(now.centre, still.centre, "in place, at \(ms) ms")
            XCTAssertNil(now.disc)
            last = now
        }
        XCTAssertEqual(shoot.frame(at: LaunchMotion.hold + 0.1).markOpacity, 0, accuracy: 0.01, "gone in under 0.1 s")
        XCTAssertGreaterThan(shoot.frame(at: LaunchMotion.hold + 0.1).zoom, 3)
        let faded = shoot.frame(at: LaunchMotion.hold + 0.18)
        XCTAssertEqual(faded.yellow, 0)
        XCTAssertTrue(faded.done)
        XCTAssertFalse(shoot.frame(at: LaunchMotion.hold + 0.1).done)
        XCTAssertEqual(close.frame(at: 0).backScale, 1, "onto the tabs the app holds still")
    }

    /// With the Welcome under it (BP app onboarding 64), the still stays whole, word in its place, while the
    /// Welcome slides up over it, and the launch ends once the slide has: Ellie's opening.
    func testUnderTheWelcomeTheStillStaysWhileItSlidesUp() {
        let still = under.frame(at: 0)
        XCTAssertEqual(still.backScale, 1, "the Welcome is not scaled")
        for ms in stride(from: 0, through: 840, by: 5) {
            let now = under.frame(at: Double(ms) / 1000)
            XCTAssertEqual(now.yellow, 1, "at \(ms) ms")
            XCTAssertEqual(now.centre, still.centre, "at \(ms) ms")
            XCTAssertEqual(now.zoom, 1, "at \(ms) ms")
            XCTAssertEqual(now.markOpacity, 1, "at \(ms) ms")
            XCTAssertFalse(now.done, "at \(ms) ms")
        }
        XCTAssertTrue(under.frame(at: LaunchMotion.hold + LaunchMotion.welcomeSlide).done)
        XCTAssertEqual(LaunchMotion.slideCurve.value(at: 0.5), 0.95, accuracy: 0.04, "most of the way by half time, as Ellie's")
    }

    /// The yellow draws in to a circle around the word that covers the screen as it starts, and
    /// shrinks and travels as Cash App's does, measured off Jesse's recording: 16% of the way to
    /// its end 0.08 s in, 55% at 0.18 s, 92% at 0.28 s; its middle 65% of the way down at 0.18 s.
    func testTheYellowClosesLikeCashApps() throws {
        let start = close.frame(at: LaunchMotion.hold + 0.0001)
        let disc = try XCTUnwrap(start.disc)
        XCTAssertEqual(disc.centre.x, 201, accuracy: 0.1)
        XCTAssertEqual(disc.centre.y, 260, accuracy: 0.1)
        XCTAssertGreaterThan(disc.radius, hypot(201, 874 - 260), "it covers the screen as it starts")
        XCTAssertEqual(try shrunk(0.08), 0.157, accuracy: 0.02)
        XCTAssertEqual(try shrunk(0.18), 0.553, accuracy: 0.02)
        XCTAssertEqual(try shrunk(0.28), 0.917, accuracy: 0.02)
        XCTAssertEqual(start.dressing, 1, accuracy: 0.01, "the still's glass edge and signature")
        XCTAssertEqual(close.frame(at: LaunchMotion.hold + 0.1).dressing, 0, "gone once the circle shows")
        let mid = close.frame(at: LaunchMotion.hold + 0.18)
        XCTAssertEqual((mid.centre.y - 260) / (Self.button.midY - 260), 0.65, accuracy: 0.03)
        XCTAssertEqual(mid.centre, try XCTUnwrap(mid.disc).centre, "the word rides in the circle's middle")
    }

    /// On the way the word clicks together into a +, faster and faster, the word's width becoming the +'s, where the +
    /// takes over; and the circle arrives as the Post button, its + the button's own, as the rest of the yellow goes.
    func testTheWordClicksIntoThePlusAndTheCircleBecomesThePostButton() throws {
        let clickAt = LaunchMotion.hold + LaunchMotion.clickAt
        XCTAssertEqual(close.frame(at: clickAt).squeeze, 0, accuracy: 0.001)
        XCTAssertLessThan(close.frame(at: clickAt + LaunchMotion.click / 2).squeeze, 0.25, "slow, then snapping shut")
        let clicked = close.frame(at: clickAt + LaunchMotion.click + 0.0001)
        XCTAssertTrue(clicked.plus)
        XCTAssertEqual(clicked.width, clicked.height, accuracy: 0.01, "the + is as wide as it is tall")
        XCTAssertEqual(close.frame(at: clickAt + LaunchMotion.click - 0.0001).width, clicked.width, accuracy: 1.5,
                       "the word is the +'s width when the + takes over")

        let button = Self.button
        XCTAssertFalse(close.frame(at: LaunchMotion.landsAt - 0.001).landed)
        let landed = close.frame(at: LaunchMotion.landsAt + 0.0001)
        XCTAssertTrue(landed.landed)
        XCTAssertTrue(landed.done)
        XCTAssertEqual(landed.centre.x, button.midX, accuracy: 0.01)
        XCTAssertEqual(landed.centre.y, button.midY, accuracy: 0.01)
        XCTAssertEqual(landed.height, PostButtonMetric.glyph, accuracy: 0.01, "the button's own +")
        XCTAssertEqual(landed.width, PostButtonMetric.glyph, accuracy: 0.05)
        XCTAssertEqual(try XCTUnwrap(landed.disc).radius, PostButtonMetric.size / 2, accuracy: 0.01,
                       "the circle stops at the button, as Cash App's at its $")
        XCTAssertLessThan(landed.yellow, 0.01, "only the button's yellow is left")
        XCTAssertLessThan(LaunchMotion.landsAt, 0.75, "it plays in under 0.75 s")
    }

    /// No jumps, no bounce: from the still to the button the circle only shrinks and the word only
    /// moves a little each frame, never back up.
    func testNothingJumpsOrBounces() {
        var last = close.frame(at: LaunchMotion.hold + 0.0001)
        for ms in stride(from: 351, through: 800, by: 1) {
            let now = close.frame(at: Double(ms) / 1000)
            XCTAssertLessThan(hypot(now.centre.x - last.centre.x, now.centre.y - last.centre.y), 8, "at \(ms) ms")
            XCTAssertGreaterThanOrEqual(now.centre.y, last.centre.y - 0.001, "it never goes back up, at \(ms) ms")
            XCTAssertLessThanOrEqual(now.disc?.radius ?? 0, (last.disc?.radius ?? 0) + 0.001, "at \(ms) ms")
            XCTAssertLessThan(abs(now.height - last.height), 1, "at \(ms) ms")
            XCTAssertLessThan(abs(now.width - last.width), 12, "at \(ms) ms")
            last = now
        }
    }

    /// A tap is the launch's while the yellow is up and reaches the app once it's mostly gone
    /// (Jesse, 2026-11-02); `LaunchBallTests` taps at 300 and 1500 ms.
    func testATapReachesTheAppOnceTheYellowIsMostlyGone() {
        for motion in [close, fade, shoot] { XCTAssertTrue(motion.frame(at: 0.3).takesTaps) }
        let fading = fade.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade / 2)
        XCTAssertFalse(fading.takesTaps)
        XCTAssertFalse(fading.done)
        XCTAssertTrue(close.frame(at: LaunchMotion.hold + 0.08).takesTaps, "the circle has only begun")
        let closing = close.frame(at: LaunchMotion.hold + 0.28)
        XCTAssertFalse(closing.takesTaps)
        XCTAssertFalse(closing.done)
        XCTAssertFalse(close.frame(at: 1.5).takesTaps)
        XCTAssertTrue(close.frame(at: 1.5).done)
        XCTAssertTrue(fade.frame(at: 1.5).done)
    }

    /// The yellow only ever goes one way.
    func testTheYellowNeverComesBack() {
        for motion in [close, fade, shoot] {
            var last = 1.0
            for ms in stride(from: 0, through: 1600, by: 5) {
                let yellow = motion.frame(at: Double(ms) / 1000).yellow
                XCTAssertLessThanOrEqual(yellow, last, "at \(ms) ms")
                last = yellow
            }
        }
    }
}
