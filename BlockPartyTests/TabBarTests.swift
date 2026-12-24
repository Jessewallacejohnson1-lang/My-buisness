//
//  TabBarTests.swift
//  Block Party — pins the tab bar: a neighbour's four destinations and an Owner's five,
//  Instagram's measured geometry, and the one ink it draws, with BP yellow only in the
//  Friends dot.
//
//  The first two tests keep the bar to its tabs: `Tab.bar` names each account's in order,
//  and the bar draws one slot per tab it is handed and nothing else. (It carried a
//  non-tab Create slot from 2026-09-21 until posting was paused 2026-09-24; Friends took
//  the middle on 2026-11-01, BP app docs/plans/five-tabs; the Block Party tab left on
//  2026-12-10, five-tabs 17, and an Owner's Insights took its slot.)
//
//  The geometry tests pin `TabBarMetric` to Instagram's bar (2026-09-27,
//  `references/instagram-tab-bar/MEASURED.md`): equal slots inside a 9pt side
//  inset, the bubble one slot wide and 5pt inside the capsule top and bottom.
//  Everything is capsule-local: x = 0 at the capsule's edge.
//
//  The colour tests render the item row alone, WITHOUT the glass — nothing in this
//  suite has ever rendered `.glassEffect`. The on-device sample over real glass is
//  the check that matters; these catch a wrong token or an outline creeping back.
//
//  Limit: the second test is a source scan, not a render. If the bar ever grows a
//  non-tab control again, upgrade it to a rendered slot count.
//

import XCTest
import SwiftUI
@testable import BlockParty

/// SwiftUI declares its own `Tab`; this file means the app's.
private typealias Tab = BlockParty.Tab

@MainActor
final class TabBarTests: XCTestCase {

    func testEachBarHasItsDestinationsInOrder() {
        // You left the bar on 2026-12-17 for the round button at the top right (you-tab 17).
        // Friends and Search traded places on 2026-12-24 (Jesse); an Owner's Insights keeps Friends' place.
        XCTAssertEqual(Tab.bar(business: false), [.town, .search, .friends])
        // An Owner's Create tab left on 2026-12-14: the Post button posts (you-tab 15).
        XCTAssertEqual(Tab.bar(business: true), [.town, .search, .insights])
    }

    func testTheBarDrawsOneSlotPerTab() throws {
        let tabBar = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()      // BlockPartyTests
            .deletingLastPathComponent()      // repo root
            .appendingPathComponent("BlockParty/App/TabBar.swift")
        let source = try String(contentsOf: tabBar, encoding: .utf8)

        // `BlockPartyTabBar`'s declaration, up to the first top-level closing brace.
        let start = try XCTUnwrap(source.range(of: "struct BlockPartyTabBar"),
                                  "BlockPartyTabBar is no longer declared in TabBar.swift")
        let end = source.range(of: "\n}\n", range: start.upperBound..<source.endIndex)?.lowerBound
            ?? source.endIndex
        let bar = source[start.lowerBound..<end]

        XCTAssertTrue(
            bar.contains("ForEach(tabs)") && !bar.contains("Tab.allCases"),
            "The tab bar must build its slots with ForEach(tabs), one per destination it is handed and nothing else."
        )
    }

    // MARK: - Geometry (capsule-local points)

    /// Instagram's layout rule, at the 393pt phone's capsule and the Air's: the end
    /// bubbles sit 9pt in, neighbouring bubbles touch, and every bubble is 5pt inside
    /// the capsule top and bottom.
    func testSlotsSplitTheCapsuleEvenlyInsideInstagramsInset() {
        XCTAssertEqual(TabBarMetric.height, 60)
        XCTAssertEqual((TabBarMetric.height - TabBarMetric.bubbleHeight) / 2, 5)
        for tabs in [bar, Tab.bar(business: true)] {
            for width: CGFloat in [351, 378] {
                let bubble = TabBarMetric.bubbleWidth(capsuleWidth: width, tabs: tabs)
                let centre = { (tab: Tab) in TabBarMetric.centreX(of: tab, capsuleWidth: width, tabs: tabs) }
                XCTAssertEqual(centre(.town) - bubble / 2, 9, accuracy: 0.001, "first bubble at \(width)")
                XCTAssertEqual(centre(tabs.last!) + bubble / 2, width - 9, accuracy: 0.001, "last bubble at \(width)")
                XCTAssertEqual(centre(.search) - centre(.town), bubble * CGFloat(tabs.firstIndex(of: .search)!),
                               accuracy: 0.001, "even slots at \(width)")
            }
        }
        XCTAssertEqual(TabBarMetric.bubbleWidth(capsuleWidth: 351, tabs: bar), (351 - 18) / 3, accuracy: 0.001,
                       "a neighbour's three tabs share the same bar evenly")
    }

    /// Picks by x alone. Apple's bar switches on a release 150pt ABOVE it (Air
    /// pre-step (c)), so there is no cancel zone and no nil.
    func testReleasePointPicksTheTabUnderTheFinger() {
        let width: CGFloat = 351
        for tabs in [bar, Tab.bar(business: true)] {
            let centre = { (tab: Tab) in TabBarMetric.centreX(of: tab, capsuleWidth: width, tabs: tabs) }
            for tab in tabs {
                XCTAssertEqual(TabBarMetric.tab(atX: centre(tab), capsuleWidth: width, tabs: tabs), tab)
            }
            for (left, right) in zip(tabs, tabs.dropFirst()) {
                let midpoint = (centre(left) + centre(right)) / 2
                XCTAssertEqual(TabBarMetric.tab(atX: midpoint - 1, capsuleWidth: width, tabs: tabs), left)
                XCTAssertEqual(TabBarMetric.tab(atX: midpoint + 1, capsuleWidth: width, tabs: tabs), right)
            }
            XCTAssertEqual(TabBarMetric.tab(atX: -60, capsuleWidth: width, tabs: tabs), .town)
            XCTAssertEqual(TabBarMetric.tab(atX: width + 60, capsuleWidth: width, tabs: tabs), tabs.last)
        }
    }

    /// Between the stops the Lens sits under the finger; past them it parks 9pt
    /// beyond the end centres (Apple's MEASURED overshoot, `references/tab-bar/
    /// MEASURED.md` §3.5; the left end mirrors it).
    func testLensCentreFollowsFingerAndClampsAtTheEnds() {
        let width: CGFloat = 351
        let first = TabBarMetric.centreX(of: .town, capsuleWidth: width, tabs: bar) - 9
        let last = TabBarMetric.centreX(of: .friends, capsuleWidth: width, tabs: bar) + 9
        for finger in stride(from: CGFloat(75), through: 275, by: 25) {
            XCTAssertEqual(TabBarMetric.lensCentreX(fingerX: finger, capsuleWidth: width, tabs: bar), finger, accuracy: 0.001)
        }
        for finger: CGFloat in [-80, 0, 30] {
            XCTAssertEqual(TabBarMetric.lensCentreX(fingerX: finger, capsuleWidth: width, tabs: bar), first, accuracy: 0.001)
        }
        for finger: CGFloat in [325, width, width + 80] {
            XCTAssertEqual(TabBarMetric.lensCentreX(fingerX: finger, capsuleWidth: width, tabs: bar), last, accuracy: 0.001)
        }
    }

    // MARK: - Ink (item row only, no glass)

    /// Instagram's selected tab is its icon filled, in the same ink as the rest: the
    /// filled house covers far more of its box than the outline does.
    func testSelectedIconIsFilledInTheSameInk() throws {
        let selected = try renderedItems(selected: .town)
        let unselected = try renderedItems(selected: .friends)
        let inkPixels = { (bitmap: TabBarBitmap) in
            bitmap.pixels(in: self.iconBox(.town)).filter { self.isInkDark($0.0, $0.1, $0.2, $0.3) }.count
        }
        XCTAssertGreaterThan(Double(inkPixels(selected)), Double(inkPixels(unselected)) * 1.5,
                             "the selected house is not filled")
    }

    /// An Owner's Insights is Apple's bar chart, outline at rest and filled when picked, like the other symbols
    /// (five-tabs 17: the Bp! it replaced stayed solid both ways).
    func testInsightsIsFilledWhenPicked() throws {
        let inkPixels = { (bitmap: TabBarBitmap) in
            bitmap.pixels(in: self.iconBox(.insights, tabs: self.owner)).filter { self.isInkDark($0.0, $0.1, $0.2, $0.3) }.count
        }
        let picked = inkPixels(try renderedItems(selected: .insights, tabs: owner))
        let resting = inkPixels(try renderedItems(selected: .town, tabs: owner))
        XCTAssertGreaterThan(resting, 0, "Insights is not drawn")
        XCTAssertGreaterThan(picked, resting, "Insights is not filled when picked")
    }

    func testEveryIconIsInkAndNothingIsYellow() throws {
        let bitmap = try renderedItems(selected: .town)

        for tab in bar {
            let darkest = try XCTUnwrap(bitmap.pixels(in: iconBox(tab)).filter { $0.3 > 200 }
                .min { Int($0.0) + Int($0.1) + Int($0.2) < Int($1.0) + Int($1.1) + Int($1.2) },
                "\(tab) icon: nothing drawn")
            for channel in [darkest.0, darkest.1, darkest.2] {
                XCTAssertLessThanOrEqual(abs(Int(channel) - 0x11), 3, "\(tab) icon core is not #111111: \(darkest)")
            }
        }

        var yellow = 0
        for y in 0..<bitmap.height {
            for x in 0..<bitmap.width {
                let (r, g, b, a) = bitmap.pixel(x: x, y: y)
                if a > 200, Int(r) - Int(b) > 40, Int(g) - Int(b) > 40 { yellow += 1 }
            }
        }
        XCTAssertEqual(yellow, 0, "yellow drawn in the tab bar")
    }

    /// Dark mode: the glass is dark, so every icon is the dark ramp's light ink, #F2F1EC, as
    /// Instagram's dark bar draws white icons (BP app backlog 36). Black there read 1.6:1.
    func testInDarkModeEveryIconIsLightInk() throws {
        let renderer = ImageRenderer(
            content: BlockPartyTabBar.Items(tabs: bar, selection: .town, capsuleWidth: width, onSelect: { _ in }, dark: true)
                .frame(width: width, height: TabBarMetric.height)
                .background(Hue.paper.onDarkCanvas)
        )
        renderer.scale = scale
        let bitmap = try TabBarBitmap(cgImage: XCTUnwrap(renderer.cgImage))
        for tab in bar {
            let lightest = try XCTUnwrap(bitmap.pixels(in: iconBox(tab)).filter { $0.3 > 200 }
                .max { Int($0.0) + Int($0.1) + Int($0.2) < Int($1.0) + Int($1.1) + Int($1.2) },
                "\(tab) icon: nothing drawn")
            for (channel, want) in [(lightest.0, 0xF2), (lightest.1, 0xF1), (lightest.2, 0xEC)] {
                XCTAssertLessThanOrEqual(abs(Int(channel) - want), 3, "\(tab) icon core is not #F2F1EC: \(lightest)")
            }
        }
    }

    /// A new friend request's dot is the bar's one yellow (Jesse at five-tabs 02's Check-in 1),
    /// on the Friends icon's top right and nowhere else.
    func testTheFriendsDotIsTheOnlyYellowAndSitsOnFriends() throws {
        let bitmap = try renderedItems(selected: .town, friendsDot: true)
        func yellow(in box: CGRect?) -> Int {
            var count = 0
            for y in 0..<bitmap.height {
                for x in 0..<bitmap.width where box.map({ $0.contains(CGPoint(x: x, y: y)) }) ?? true {
                    let (r, g, b, a) = bitmap.pixel(x: x, y: y)
                    if a > 200, Int(r) - Int(b) > 40, Int(g) - Int(b) > 40 { count += 1 }
                }
            }
            return count
        }
        let friends = iconBox(.friends)
        XCTAssertGreaterThan(yellow(in: friends), 0, "no dot on Friends")
        XCTAssertEqual(yellow(in: nil), yellow(in: friends), "yellow outside the Friends icon")
        let topRight = CGRect(x: friends.midX, y: friends.minY, width: friends.width / 2, height: friends.height / 2)
        XCTAssertEqual(yellow(in: topRight), yellow(in: friends), "the dot isn't at the icon's top right")
    }

    // MARK: - Rendering

    private let scale: CGFloat = 3
    private let width: CGFloat = 351
    /// A neighbour's bar, and an Owner's.
    private let bar = Tab.bar(business: false)
    private let owner = Tab.bar(business: true)

    private func renderedItems(selected: Tab, friendsDot: Bool = false, tabs: [Tab]? = nil) throws -> TabBarBitmap {
        let renderer = ImageRenderer(
            content: BlockPartyTabBar.Items(tabs: tabs ?? bar, selection: selected, capsuleWidth: width, onSelect: { _ in },
                                            friendsDot: friendsDot)
                .frame(width: width, height: TabBarMetric.height)
                .background(Hue.paper)
        )
        renderer.scale = scale
        return try TabBarBitmap(cgImage: XCTUnwrap(renderer.cgImage))
    }

    /// A 30pt square around the icon's centre; 40pt wide for Friends, whose three people are 36.3pt (2026-12-24).
    private func iconBox(_ tab: Tab, tabs: [Tab]? = nil) -> CGRect {
        let x = TabBarMetric.centreX(of: tab, capsuleWidth: width, tabs: tabs ?? bar)
        let half: CGFloat = tab == .friends ? 20 : 15
        return pixelRect(x: x - half, y: TabBarMetric.iconCentreY - 15, width: half * 2, height: 30)
    }

    private func pixelRect(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: x * scale, y: y * scale, width: width * scale, height: height * scale).integral
    }

    private func isInkDark(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8) -> Bool {
        a > 200 && max(r, g, b) < 90
    }
}

/// RGBA pixels of a rendered image, top-left origin.
private struct TabBarBitmap {
    let width: Int
    let height: Int
    private let rgba: [UInt8]

    init(cgImage: CGImage) throws {
        let width = cgImage.width
        let height = cgImage.height
        self.width = width
        self.height = height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { storage -> Bool in
            guard let context = CGContext(
                data: storage.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw CocoaError(.coderInvalidValue) }
        rgba = bytes
    }

    func pixel(x: Int, y: Int) -> (UInt8, UInt8, UInt8, UInt8) {
        let offset = (y * width + x) * 4
        return (rgba[offset], rgba[offset + 1], rgba[offset + 2], rgba[offset + 3])
    }

    func pixels(in rect: CGRect) -> [(UInt8, UInt8, UInt8, UInt8)] {
        let clipped = rect.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        var out: [(UInt8, UInt8, UInt8, UInt8)] = []
        for y in Int(clipped.minY)..<Int(clipped.maxY) {
            for x in Int(clipped.minX)..<Int(clipped.maxX) { out.append(pixel(x: x, y: y)) }
        }
        return out
    }
}
