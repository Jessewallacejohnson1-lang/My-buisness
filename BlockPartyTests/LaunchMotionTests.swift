//
//  LaunchMotionTests.swift
//  Block Party — the launch, as on the mocks Jesse approved (BP app references/robinhood-opening,
//  references/splash-house, 2026-12-19: "yes perfect", and references/splash-centre, 2026-12-24: Duolingo's
//  sizing, "yes to both"): the yellow house on black standing still where Duolingo's owl stands, BlockParty. at
//  the bottom, held; then (2026-12-02: "copy the cashapp opening ref pretty closly", BP app
//  references/robinhood-opening/cashapp) the black draws in to a circle that carries the house down into
//  the Post button, where in three beats the house swells into the yellow button, a dot pops in its
//  middle and stretches into the +; or, with nowhere to go, the house shoots out at you or the black fades.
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

    /// Its middle 424.3 pt down an iPhone 16 Pro, as the owl's on Jesse's Duolingo screenshot.
    func testTheHouseSitsWhereDuolingosOwlDoes() {
        let middle = LaunchMotion.nameCentre(in: Self.phone)
        XCTAssertEqual(middle.x, 201, accuracy: 0.01)
        XCTAssertEqual(middle.y, 424.3, accuracy: 0.1)
        // On a bigger phone it keeps its share of the way down.
        XCTAssertEqual(LaunchMotion.nameCentre(in: CGSize(width: 440, height: 956)).y, 464.1, accuracy: 0.1)
    }

    /// The iPhone's launch picture and the app's first frame are one still: the launch screen draws
    /// `LaunchHouseMiddle` on black at the same share of the way down, at the picture's own size (the 165 pt
    /// house, drawn by BP app references/splash-centre/make_pictures.py), over `LaunchNameWhite`, BlockParty. 179 pt
    /// wide and 65 pt above the bottom; the first frame draws the whole house there, 165 x 161, on the whole black.
    func testTheLaunchScreenIsTheSameStill() throws {
        let board = try String(contentsOf: Self.root.appendingPathComponent("BlockParty/LaunchScreen.storyboard"), encoding: .utf8)
        XCTAssertTrue(board.contains(#"image="LaunchHouseMiddle""#))
        // The built app's launch screen, read back (the simulator never draws it: BP app device-errors.md): its ground
        // is `Hue.launchGround` itself, #1B190C, the app icon's black (Jesse, 2026-12-24), so a change to one alone
        // fails here.
        let ground = try XCTUnwrap(UIStoryboard(name: "LaunchScreen", bundle: .main).instantiateInitialViewController()?.view.backgroundColor)
        XCTAssertEqual(Color(ground).hexString, Hue.launchGround.hexString)
        XCTAssertEqual(Hue.launchGround.hexString, "#1B190C")
        let centre = try XCTUnwrap(board.components(separatedBy: "\n").first { $0.contains(#"id="launch-still-y""#) })
        let digits = try XCTUnwrap(centre.range(of: #"(?<=multiplier=")[0-9.]+"#, options: .regularExpression))
        let multiplier = try XCTUnwrap(Double(centre[digits]))
        XCTAssertEqual(multiplier / 2, Double(LaunchMotion.nameDown), accuracy: 0.0001)
        let picture = try XCTUnwrap(UIImage(named: "LaunchHouseMiddle"))
        XCTAssertEqual(picture.size, CGSize(width: 180, height: 180))
        XCTAssertEqual(LaunchMotion.nameInk.width, 165)
        XCTAssertEqual(LaunchMotion.nameInk.height, 161.49, accuracy: 0.01, "the house's own 564:552")
        // BlockParty. at the bottom: the same picture, as wide as Duolingo's word, the same way up in both.
        XCTAssertTrue(board.contains(#"image="LaunchNameWhite""#))
        XCTAssertEqual(try XCTUnwrap(UIImage(named: "LaunchNameWhite")).size, CGSize(width: 179, height: 36))
        XCTAssertTrue(board.contains(#"constant="\#(Int(LaunchMotion.nameLift))" id="launch-footer-b""#), "the launch screen's lift is `nameLift`")
        for motion in [close, fade] {
            let still = motion.frame(at: 0)
            XCTAssertEqual(still.centre.x, 201, accuracy: 0.01)
            XCTAssertEqual(still.centre.y, 424.3, accuracy: 0.1)
            XCTAssertEqual(still.width, LaunchMotion.nameInk.width, accuracy: 0.01)
            XCTAssertNil(still.disc)
            XCTAssertTrue(still.house)
            XCTAssertNil(still.yellowButton)
            XCTAssertEqual(motion.frame(at: LaunchMotion.hold), still, "it holds")
        }
    }

    /// The clock at each 1/60 s for `seconds`, Town ready from `ready` on; when it first passes the hold.
    private func holdEnds(readyAt ready: Double?, over seconds: Double = 3) -> Double? {
        let clock = LaunchClock(), start = Date(timeIntervalSinceReferenceDate: 0)
        for frame in 0...Int(seconds * 60) {
            let at = Double(frame) / 60
            let t = clock.time(at: start.addingTimeInterval(at), waits: ready.map { at < $0 } ?? true)
            if t >= LaunchMotion.hold { return at }
        }
        return nil
    }

    /// The still holds until Town is ready, 0.35 s at least and 2 s at most (Jesse, 2026-12-26; BP app backlog 138).
    func testTheStillWaitsForTownTwoSecondsAtMost() throws {
        XCTAssertEqual(try XCTUnwrap(holdEnds(readyAt: 0)), LaunchMotion.hold, accuracy: 0.034, "ready at once: as before")
        XCTAssertEqual(try XCTUnwrap(holdEnds(readyAt: 0.9)), 0.9, accuracy: 0.034)
        XCTAssertEqual(try XCTUnwrap(holdEnds(readyAt: nil)), LaunchMotion.longestHold, accuracy: 0.034)
        XCTAssertEqual(LaunchMotion.longestHold, 2)
    }

    /// A stalled start can't stretch the 2 s: they are counted in real time.
    func testAStallDoesNotStretchTheLongestHold() {
        let clock = LaunchClock(), start = Date(timeIntervalSinceReferenceDate: 0)
        for second in [0.0, 0.7, 1.4, 1.9] {
            XCTAssertLessThan(clock.time(at: start.addingTimeInterval(second), waits: true), LaunchMotion.hold)
        }
        var at = 2.0
        while clock.time(at: start.addingTimeInterval(at), waits: true) < LaunchMotion.hold, at < 3 { at += 1.0 / 60 }
        XCTAssertLessThan(at, 2.4)
    }

    /// The two touches slow into their ends and never pass them (taste 2026-11-04), and are over soon after the launch.
    func testTheTouchesNeverPassTheirFullSize() {
        var last = 0.0
        for step in 0...100 {
            let x = Double(step) / 100, y = LaunchTouch.curve.value(at: x)
            XCTAssertEqual(y, 1 - pow(1 - x, 3), accuracy: 0.01)
            XCTAssertLessThanOrEqual(y, 1.0001)
            XCTAssertGreaterThanOrEqual(y, last - 0.0001)
            last = y
        }
        XCTAssertLessThan(LaunchTouch.starts(0), LaunchTouch.starts(1))
        XCTAssertLessThanOrEqual(LaunchMotion.hold + LaunchTouch.photoAfter + LaunchTouch.photoTakes, LaunchMotion.endsAt + 0.5)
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
        XCTAssertEqual(disc.centre.y, 424.3, accuracy: 0.1)
        XCTAssertGreaterThan(disc.radius, hypot(201, 874 - 424.3), "it covers the screen as it starts")
        XCTAssertEqual(try shrunk(0.08), 0.157, accuracy: 0.02)
        XCTAssertEqual(try shrunk(0.18), 0.553, accuracy: 0.02)
        XCTAssertEqual(try shrunk(0.28), 0.917, accuracy: 0.02)
        XCTAssertEqual(start.dressing, 1, accuracy: 0.01, "BlockParty. at the bottom")
        XCTAssertEqual(close.frame(at: LaunchMotion.hold + 0.1).dressing, 0, "gone once the circle shows")
        let mid = close.frame(at: LaunchMotion.hold + 0.18)
        XCTAssertEqual((mid.centre.y - 424.3) / (Self.button.midY - 424.3), 0.65, accuracy: 0.03)
        XCTAssertEqual(mid.centre, try XCTUnwrap(mid.disc).centre, "the word rides in the circle's middle")
    }

    /// The house rides the black circle down as a house, 161 to 30 pt tall, and lands as the circle reaches the button.
    func testTheHouseRidesTheCircleDownAsAHouse() throws {
        for ms in stride(from: 351, through: Int(LaunchMotion.landsAt * 1000), by: 5) {
            let now = close.frame(at: Double(ms) / 1000)
            XCTAssertTrue(now.house, "at \(ms) ms")
            XCTAssertNil(now.yellowButton, "no yellow on the way, at \(ms) ms")
            XCTAssertEqual(now.dot, 0)
            XCTAssertEqual(now.width / now.height, 564.0 / 552, accuracy: 0.001, "a house all the way, at \(ms) ms")
        }
        let button = Self.button
        XCTAssertFalse(close.frame(at: LaunchMotion.landsAt - 0.001).landed)
        let landed = close.frame(at: LaunchMotion.landsAt + 0.0001)
        XCTAssertTrue(landed.landed)
        XCTAssertFalse(landed.done, "the beats are still to come")
        XCTAssertEqual(landed.centre.x, button.midX, accuracy: 0.01)
        XCTAssertEqual(landed.centre.y, button.midY, accuracy: 0.01)
        XCTAssertEqual(landed.height, 30, accuracy: 0.05, "half the button")
        XCTAssertEqual(try XCTUnwrap(landed.disc).radius, PostButtonMetric.size / 2, accuracy: 0.01,
                       "the circle stops at the button, as Cash App's at its $")
        XCTAssertLessThan(landed.yellow, 0.01, "only the button's circle of black is left")
        XCTAssertLessThan(LaunchMotion.landsAt, 0.75, "it lands in under 0.75 s")
    }

    /// The colour turn, in three beats 0.18 s apart, each popping a little past its end (Jesse, 2026-12-19: "create a
    /// rythm feel and that that + comes from a . in the middle"): the house swells 1.5x as the yellow swells out from
    /// 12.6 pt over the button; a 4.2 pt dot pops in; the dot stretches into the button's own +. Then the launch ends.
    func testThreeBeatsTurnTheHouseIntoTheYellowPostButton() throws {
        let land = LaunchMotion.landsAt, mid = CGPoint(x: Self.button.midX, y: Self.button.midY)
        // Beat 1.
        let swelling = close.frame(at: land + 0.00001)
        XCTAssertEqual(try XCTUnwrap(swelling.yellowButton).radius, 12.6, accuracy: 0.3)
        XCTAssertEqual(try XCTUnwrap(swelling.yellowButton).centre, mid)
        XCTAssertTrue(swelling.house, "the house shows over the yellow as it starts")
        let overshoot = (1..<160).compactMap { close.frame(at: land + Double($0) / 1000).yellowButton?.radius }.max() ?? 0
        XCTAssertGreaterThan(overshoot, 30.3, "a small pop past the button")
        XCTAssertLessThan(overshoot, 33, "small")
        let swelled = close.frame(at: land + LaunchMotion.swell + 0.0001)
        XCTAssertEqual(try XCTUnwrap(swelled.yellowButton).radius, 30, accuracy: 0.01, "the yellow Post button")
        XCTAssertFalse(swelled.house, "covered, gone")
        XCTAssertEqual(swelled.height, 45, accuracy: 0.05, "1.5x")
        XCTAssertEqual(swelled.dot, 0)
        // Beat 2.
        XCTAssertEqual(close.frame(at: land + LaunchMotion.beat - 0.001).dot, 0)
        XCTAssertEqual(close.frame(at: land + LaunchMotion.beat + LaunchMotion.dot + 0.0001).dot, 4.2, accuracy: 0.01)
        XCTAssertEqual(close.frame(at: land + 2 * LaunchMotion.beat - 0.001).plus, 0)
        // Beat 3.
        let stretching = close.frame(at: land + 2 * LaunchMotion.beat + LaunchMotion.arms / 2)
        XCTAssertEqual(stretching.dot, PostButtonMetric.line, "the +'s line")
        XCTAssertGreaterThan(stretching.plus, 10)
        let end = close.frame(at: LaunchMotion.endsAt - 0.0001)
        XCTAssertEqual(end.plus, PostButtonMetric.glyph, accuracy: 0.1, "the button's own +")
        XCTAssertFalse(end.done)
        XCTAssertTrue(close.frame(at: LaunchMotion.endsAt + 0.0001).done)
        XCTAssertEqual(LaunchMotion.endsAt, 1.206, accuracy: 0.001, "1.2 s from opening")
        // A smaller button (the bar shrunk) gets the same beats at its size.
        let small = LaunchMotion(screen: Self.phone, ending: .button(CGRect(x: 330, y: 800, width: 48, height: 48)))
        XCTAssertEqual(try XCTUnwrap(small.frame(at: land + LaunchMotion.swell + 0.0001).yellowButton).radius, 24, accuracy: 0.01)
        XCTAssertEqual(small.frame(at: LaunchMotion.endsAt - 0.0001).plus, PostButtonMetric.glyph * 0.8, accuracy: 0.1)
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

    /// While the still holds, System asks for no scheme, so iOS inks the clock white over the black; Light and
    /// Dark keep their own, and once the close sets off the root asks as before (Jesse, 2026-12-25, BP app backlog 131).
    func testTheClockIsWhiteWhileTheStillHolds() {
        XCTAssertNil(RootView.scheme(launchHolds: true, choice: nil, requested: .light))
        XCTAssertEqual(RootView.scheme(launchHolds: false, choice: nil, requested: .light), .light)
        XCTAssertEqual(RootView.scheme(launchHolds: true, choice: .light, requested: .light), .light)
        XCTAssertEqual(RootView.scheme(launchHolds: true, choice: .dark, requested: .dark), .dark)
    }

    /// Back after an hour the whole launch is due again, waits for Town, and is over as the first one was (BP app
    /// backlog 138); one still playing is left alone.
    @MainActor func testTheLaunchPlaysAgain() {
        let stage = LaunchStage.shared
        stage.finish()
        let run = stage.run
        stage.replay()
        XCTAssertEqual(stage.run, run + 1)
        XCTAssertTrue(stage.plays && stage.holding && stage.waits)
        XCTAssertFalse(stage.finished)
        XCTAssertEqual(stage.awake, stage.reduceMotion)
        stage.replay()
        XCTAssertEqual(stage.run, run + 1, "one at a time")
        stage.townReady = true
        XCTAssertFalse(stage.waits)
        stage.setOff(.fade)
        XCTAssertTrue(stage.awake && stage.landed)
        stage.finish()
        XCTAssertTrue(stage.finished)
        XCTAssertFalse(stage.holding)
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
