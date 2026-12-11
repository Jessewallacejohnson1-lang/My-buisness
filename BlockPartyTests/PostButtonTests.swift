//
//  PostButtonTests.swift
//  The Post button's place beside the tab bar and the circle that opens New post (BP app backlog 45).
//

import XCTest
@testable import BlockParty

final class PostButtonTests: XCTestCase {
    /// On Jesse's 402 pt phone the bar narrows from 360 pt to 290, and the button sits on its bottom line.
    func testTheButtonSitsBesideTheBarOnItsBottomLine() {
        let screen = CGSize(width: 402, height: 874)
        XCTAssertEqual(screen.width - 2 * TabBarMetric.margin - PostButtonMetric.room, 290)
        let centre = PostButtonMetric.centre(in: screen)
        XCTAssertEqual(centre.x, 402 - 21 - 30)
        XCTAssertEqual(centre.y, 874 - 21 - 30, "the bar's own centre line: 21 pt up from the edge, 60 pt tall")
    }

    /// The circle grows from the button to past the screen's farthest corner, the top left, so no corner is left
    /// uncovered when New post fades in.
    func testTheCircleCoversTheWholeScreen() {
        for screen in [CGSize(width: 402, height: 874), CGSize(width: 420, height: 912), CGSize(width: 375, height: 667)] {
            let centre = PostButtonMetric.centre(in: screen)
            let r = PostButtonMetric.cover(from: centre, in: screen)
            for corner in [CGPoint.zero, CGPoint(x: screen.width, y: 0), CGPoint(x: 0, y: screen.height),
                           CGPoint(x: screen.width, y: screen.height)] {
                let d = ((corner.x - centre.x) * (corner.x - centre.x) + (corner.y - centre.y) * (corner.y - centre.y)).squareRoot()
                XCTAssertLessThan(d, r, "\(screen): corner \(corner) left out")
            }
        }
    }
}
