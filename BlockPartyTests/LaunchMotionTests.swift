//
//  LaunchMotionTests.swift
//  Block Party — the launch is Robinhood's opening, as on the mock Jesse approved (BP app
//  references/robinhood-opening, 2026-12-01: "try 275", "yes today and keep made by jesse"):
//  BlockParty. standing still where Robinhood's feather stands, held, then the yellow fading.
//

import XCTest
import SwiftUI
@testable import BlockParty

final class LaunchMotionTests: XCTestCase {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()      // BlockPartyTests
        .deletingLastPathComponent()      // repo root

    /// 275 pt wide, its middle 260 pt down an iPhone 16 Pro, as the feather's on Jesse's screenshot.
    func testTheNameSitsWhereRobinhoodsFeatherDoes() {
        XCTAssertEqual(LaunchMotion.nameWidth, 275)
        let middle = LaunchMotion.nameCentre(in: CGSize(width: 402, height: 874))
        XCTAssertEqual(middle.x, 201, accuracy: 0.01)
        XCTAssertEqual(middle.y, 260, accuracy: 0.1)
        // On a bigger phone it keeps its share of the way down.
        XCTAssertEqual(LaunchMotion.nameCentre(in: CGSize(width: 440, height: 956)).y, 284.4, accuracy: 0.1)
    }

    /// The iPhone's launch picture and the app's first frame are one still: the launch screen draws
    /// `LaunchName` at the same share of the way down, and the picture holds the 275 pt word.
    func testTheLaunchScreenIsTheSameStill() throws {
        let board = try String(contentsOf: Self.root.appendingPathComponent("BlockParty/LaunchScreen.storyboard"), encoding: .utf8)
        XCTAssertTrue(board.contains(#"image="LaunchName""#))
        let centre = try XCTUnwrap(board.components(separatedBy: "\n").first { $0.contains(#"id="launch-still-y""#) })
        let digits = try XCTUnwrap(centre.range(of: #"(?<=multiplier=")[0-9.]+"#, options: .regularExpression))
        let multiplier = try XCTUnwrap(Double(centre[digits]))
        XCTAssertEqual(multiplier / 2, Double(LaunchMotion.nameDown), accuracy: 0.0001)
        let picture = try XCTUnwrap(UIImage(named: "LaunchName"))
        XCTAssertEqual(picture.size, CGSize(width: 305, height: 90))
        XCTAssertGreaterThan(picture.size.width, LaunchMotion.nameWidth)
    }

    /// Nothing moves: the yellow is whole through the hold, then fades in 0.30 s and is done.
    func testItHoldsThenTheYellowFades() {
        for t in [0, 0.1, LaunchMotion.hold] {
            XCTAssertEqual(LaunchMotion.frame(at: t), LaunchMotion.Frame(yellow: 1, done: false), "at \(t)")
        }
        let half = LaunchMotion.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade / 2)
        XCTAssertGreaterThan(half.yellow, 0)
        XCTAssertLessThan(half.yellow, 0.5, "the mock's ease-out is past halfway by half time")
        let end = LaunchMotion.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade)
        XCTAssertEqual(end.yellow, 0)
        XCTAssertTrue(end.done)
        XCTAssertEqual(LaunchMotion.hold + LaunchMotion.yellowFade, 0.65, accuracy: 0.0001)
    }

    /// A tap is the launch's while the yellow is up and reaches the app once it's mostly gone
    /// (Jesse, 2026-11-02); `LaunchBallTests` taps at 300 and 1500 ms.
    func testATapReachesTheAppOnceTheYellowIsMostlyGone() {
        XCTAssertTrue(LaunchMotion.frame(at: 0.3).takesTaps)
        // Half way through the fade the ease-out has left about 3% of the yellow.
        let late = LaunchMotion.frame(at: LaunchMotion.hold + LaunchMotion.yellowFade / 2)
        XCTAssertFalse(late.takesTaps)
        XCTAssertFalse(late.done)
        XCTAssertTrue(LaunchMotion.frame(at: 1.5).done)
    }

    /// The yellow only ever goes one way.
    func testTheYellowNeverComesBack() {
        var last = 1.0
        for ms in stride(from: 0, through: 800, by: 5) {
            let yellow = LaunchMotion.frame(at: Double(ms) / 1000).yellow
            XCTAssertLessThanOrEqual(yellow, last, "at \(ms) ms")
            last = yellow
        }
    }
}
