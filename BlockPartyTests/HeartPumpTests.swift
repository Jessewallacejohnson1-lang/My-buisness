//
//  HeartPumpTests.swift
//  Block Party — a like pumps the heart and bursts its lines as the approved mock does (BP app
//  references/heart-pump, Jesse's yes on 2026-12-01: the "Slight" take with the clip's lines).
//  Every expected number is the mock's (`mock.src.html`, TAKES.slight and RAYS), so a drift in
//  the port fails here before anyone has to see it.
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

    /// No line until the heart passes full size at 133 ms; then they shoot out, thin to dots and
    /// are gone by 533, before the clock stops at 540.
    func testTheLinesBurstAndDieAway() {
        for kind in [HeartPump.RayKind.long, .short] {
            XCTAssertEqual(HeartPump.ray(kind, at: 132).opacity, 0)
            XCTAssertEqual(HeartPump.ray(kind, at: 133).opacity, 1)
            XCTAssertEqual(HeartPump.ray(kind, at: 450).opacity, 1)
            XCTAssertEqual(HeartPump.ray(kind, at: 533).opacity, 0)
            XCTAssertLessThan(533, HeartPump.end)
        }
        XCTAssertEqual(HeartPump.ray(.long, at: 133), HeartPump.Ray(inner: 9, outer: 17, width: 2.1, opacity: 1))
        XCTAssertEqual(HeartPump.ray(.short, at: 133), HeartPump.Ray(inner: 11, outer: 15, width: 1.6, opacity: 1))
        XCTAssertEqual(HeartPump.ray(.long, at: 283).inner, 14.5, accuracy: 0.0001)
        XCTAssertEqual(HeartPump.ray(.long, at: 283).outer, 22, accuracy: 0.0001)
        XCTAssertEqual(HeartPump.ray(.short, at: 433).outer, 20.5, accuracy: 0.0001)
        // The first stretch eases out: past halfway out by half its time.
        let half = HeartPump.ray(.long, at: 208)
        XCTAssertGreaterThan(half.outer, (17 + 22) / 2)
        // Every line keeps its inner end inside its outer end, so it never turns inside out.
        for ms in stride(from: 133.0, through: 533, by: 1) {
            for kind in [HeartPump.RayKind.long, .short] {
                let ray = HeartPump.ray(kind, at: ms)
                XCTAssertLessThanOrEqual(ray.inner, ray.outer, "\(kind) at \(ms) ms")
            }
        }
    }
}
