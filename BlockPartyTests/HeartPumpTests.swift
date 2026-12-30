//
//  HeartPumpTests.swift
//  Block Party — a like pumps the heart as the approved mock does (BP app references/heart-pump,
//  Jesse's yes on 2026-12-01: the "Slight" take). Every expected number is the mock's
//  (`mock.src.html`, TAKES.slight), so a drift in the port fails here before anyone has to see it.
//

import XCTest
@testable import BlockParty

final class HeartPumpTests: XCTestCase {

    /// Dip to 0.85 at 70 ms, pump to 1.15 at 200, 0.98 at 340, rest at 1 from 460.
    func testTheHeartDipsPumpsAndSettles() {
        let expected: [(Double, Double)] = [(0, 1), (70, 0.85), (200, 1.15), (340, 0.98), (460, 1), (540, 1)]
        for (ms, scale) in expected {
            XCTAssertEqual(HeartPump.scale(at: ms), scale, accuracy: 0.0001, "at \(ms) ms")
        }
        // Halfway down the dip, eased in and out: exactly halfway.
        XCTAssertEqual(HeartPump.scale(at: 35), 0.925, accuracy: 0.0001)
        // Never past the pump, never below the dip.
        for ms in stride(from: 0.0, through: HeartPump.end, by: 1) {
            XCTAssertLessThanOrEqual(HeartPump.scale(at: ms), 1.15 + 1e-9)
            XCTAssertGreaterThanOrEqual(HeartPump.scale(at: ms), 0.85 - 1e-9)
        }
    }

    /// The outline turns red and filled at the bottom of the dip, not on the tap.
    func testTheFillSwapsAtTheBottomOfTheDip() {
        XCTAssertEqual(HeartPump.fill(at: 0), 0)
        XCTAssertEqual(HeartPump.fill(at: 69.9), 0)
        XCTAssertEqual(HeartPump.fill(at: 70), 1)
        XCTAssertEqual(HeartPump.fill(at: HeartPump.end), 1)
    }
}
