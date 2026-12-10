//
//  FaceShapeTests.swift
//  Block Party — every picture is round, a person's too (BP app circle-faces, ending backlog 40's squircle).
//

import SwiftUI
import XCTest
@testable import BlockParty

final class FaceShapeTests: XCTestCase {

    /// A face is a true circle at a tab bar face's size and at the Photo step's: all the way round, a point 1% of the
    /// radius inside its edge is in and 1% outside is out. The squircle fails it at its corners, and so does a smooth
    /// rounded square at half its side, pinched 0.55 pt on a 100 pt face.
    func testAFaceIsACircleAtEverySize() {
        for side: CGFloat in [18, 25, 40, 96, 184] {
            let path = FaceShape().path(in: CGRect(x: 0, y: 0, width: side, height: side))
            let r = side / 2
            for degrees in stride(from: 0.0, to: 360.0, by: 7.5) {
                let a = degrees * .pi / 180
                let inside = CGPoint(x: r + r * 0.99 * cos(a), y: r + r * 0.99 * sin(a))
                let outside = CGPoint(x: r + r * 1.01 * cos(a), y: r + r * 1.01 * sin(a))
                XCTAssertTrue(path.contains(inside), "\(side) pt face pinched at \(degrees)°")
                XCTAssertFalse(path.contains(outside), "\(side) pt face too square at \(degrees)°")
            }
        }
    }

    /// A ring drawn inside keeps to the picture: the inset shape's box is the box, inset.
    func testAnInsetKeepsToTheBox() {
        let box = FaceShape().inset(by: 2).path(in: CGRect(x: 0, y: 0, width: 96, height: 96)).boundingRect
        XCTAssertEqual(box.minX, 2, accuracy: 0.5)
        XCTAssertEqual(box.width, 92, accuracy: 0.5)
    }
}
