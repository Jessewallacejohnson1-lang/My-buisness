//
//  PageChromeTests.swift
//  Block Party — pins a pushed page's top bar (BP app codebase-health 19): 44pt tall, at the top
//  of the shell's stack since the Profile sheet went (five-tabs 03), the page's whole width, and a
//  back chevron that is 44pt square to the finger.
//

import SwiftUI
import XCTest
@testable import BlockParty

@MainActor
final class PageChromeTests: XCTestCase {
    private let width: CGFloat = 402

    func testTheBarIs44TallAndItsBackIs44Square() {
        XCTAssertEqual(fit(PageBar(title: "Liked") {}), CGSize(width: width, height: 44))
        XCTAssertEqual(fit(BackButton {}), CGSize(width: 44, height: 44))
    }

    /// The one round top button (BP app break-it 39): 44 pt to the finger on every ground, Back's and a menu's circle alike.
    func testTheRoundTopButtonIs44SquareOnEveryGround() {
        let grounds: [TopGround] = [.glass(), .glass(tint: .red), .dim, .frost, .white, .team]
        for ground in grounds {
            XCTAssertEqual(fit(TopBack(ground) {}), CGSize(width: 44, height: 44), "\(ground)")
            XCTAssertEqual(fit(TopCircle(glyph: Image(systemName: "ellipsis"), ground: ground)), CGSize(width: 44, height: 44),
                           "\(ground)")
        }
    }

    /// No page draws its own Back (break-it 39): the chevron lives in `PageChrome` alone, the month arrows aside.
    func testNoPageDrawsItsOwnBack() throws {
        let allowed: Set = ["PageChrome.swift", "GroupCalendar.swift", "PlaceEvents.swift"]
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("BlockParty")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var drawn: [String] = []
        for case let url as URL in walker where url.pathExtension == "swift" && !allowed.contains(url.lastPathComponent) {
            let text = try String(contentsOf: url, encoding: .utf8)
            if text.contains("\"chevron.left\"") || text.contains("\"arrow.left\"") { drawn.append(url.lastPathComponent) }
        }
        XCTAssertEqual(drawn, [], "Back is BackButton (bare) or TopBack (round)")
    }

    /// A small mark's tap area grows to 44 each way around its centre (BP app hit-targets); a big
    /// one, or side 0, keeps its own.
    func testTapAreaGrowsASmallMarkTo44AroundItsCentre() {
        let line = TapArea().path(in: CGRect(x: 20, y: 96, width: 49, height: 20)).boundingRect
        XCTAssertEqual(line, CGRect(x: 20, y: 84, width: 49, height: 44))
        let row = CGRect(x: 0, y: 0, width: 284, height: 60)
        XCTAssertEqual(TapArea().path(in: row).boundingRect, row)
        XCTAssertEqual(TapArea(side: 0).path(in: CGRect(x: 0, y: 0, width: 30, height: 20)).boundingRect,
                       CGRect(x: 0, y: 0, width: 30, height: 20))
    }

    private func fit(_ view: some View) -> CGSize {
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
