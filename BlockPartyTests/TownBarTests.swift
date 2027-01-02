//
//  TownBarTests.swift
//  BlockPartyTests — the Town tab's top bar (`TownBarRules`).
//
//  The chrome fades and the bar collapses off ONE scroll number, and the
//  interesting input is the NEGATIVE one: a rubber-banded overscroll (pull to
//  refresh) must not drive either past its rest state.
//

import XCTest
import SwiftUI   // ColorScheme, for the appearance-switch tests at the bottom
import UIKit     // UIUserInterfaceStyle, ditto
@testable import BlockParty

@MainActor
final class TownBarTests: XCTestCase {

    // MARK: - Geometry constants

    func testBarGeometryConstants() {
        // Arrange / Act / Assert — a guard so a later tweak to the bar is deliberate
        // rather than an accidental drift back toward the old scrolling masthead.
        // Grown on 2026-09-18 with the larger map disc (50pt). The guard stays a
        // guard — it just guards the new numbers.
        XCTAssertEqual(TownBarRules.contentHeight, 58)

        // The bar clears the 45pt round button it carries (you-tab 17; the 50pt map disc
        // before it). `maxHeight` and `collapsedHeight` are gone with the collapse itself
        // (2026-09-19).
        XCTAssertGreaterThan(TownBarRules.contentHeight, YouButtonMetric.ring)
    }

    // MARK: - Luma's frosted band (BP app you-tab 18)

    /// Nothing at home, so the bar sits on the white page; full once the feed is 24pt down and wherever it is after;
    /// a rubber-band pull above the top shows none.
    func testTheBandShowsOnlyOffHome() {
        XCTAssertEqual(TownBarRules.bandShown(travel: 0), 0)
        XCTAssertEqual(TownBarRules.bandShown(travel: -40), 0)
        XCTAssertEqual(TownBarRules.bandShown(travel: 12), 0.5, accuracy: 0.001)
        XCTAssertEqual(TownBarRules.bandShown(travel: 24), 1)
        XCTAssertEqual(TownBarRules.bandShown(travel: TownBarRules.contentHeight), 1)
    }

    /// The band's straight edge sits 9pt under the buttons, and as the feed carries the bar out it rises by exactly
    /// that much, so its edge lands on the status bar's as the bar goes, never short of it or past it.
    func testTheBandsEdgeFollowsTheBarUpToTheStatusBar() {
        XCTAssertEqual(TownBarRules.bandBelow, 32 + YouButtonMetric.ring / 2 + 9)
        XCTAssertEqual(TownBarRules.bandLift(carried: 0), 0)
        XCTAssertEqual(TownBarRules.bandLift(carried: TownBarRules.contentHeight), TownBarRules.bandBelow)
        XCTAssertEqual(TownBarRules.bandLift(carried: TownBarRules.contentHeight / 2), TownBarRules.bandBelow / 2,
                       accuracy: 0.001)
        XCTAssertEqual(TownBarRules.bandLift(carried: 500), TownBarRules.bandBelow)
        XCTAssertEqual(TownBarRules.bandLift(carried: -10), 0)
    }

    // MARK: - The chrome leaves on a downward scroll and comes back on an upward one

    /// The rule Jesse asked for, in one function: down hides, up shows, wherever
    /// you are in the feed. This is the part a distance-keyed fade could not do —
    /// it could only bring the bar back by scrolling all the way home.
    func testScrollingDownHidesTheChromeAndScrollingUpBringsItBack() {
        // Down, well past the threshold, deep in the feed.
        XCTAssertTrue(TownBarRules.chromeHidden(wasHidden: false, floating: true, anchor: 300, offset: 360))
        // Up again, without going anywhere near the top.
        XCTAssertFalse(TownBarRules.chromeHidden(wasHidden: true, floating: true, anchor: 360, offset: 300))
    }

    /// The top always shows the bar, including through a rubber-band pull past it —
    /// a bounce must not read as "scrolling down" and take the chrome with it.
    func testTheChromeIsAlwaysHomeAtTheTopOfTheFeed() {
        XCTAssertFalse(TownBarRules.chromeHidden(wasHidden: true, floating: true, anchor: 40, offset: 0))
        XCTAssertFalse(TownBarRules.chromeHidden(wasHidden: true, floating: true, anchor: 0, offset: -80),
                       "a rubber-band pull past the top is not a downward scroll")
        XCTAssertFalse(TownBarRules.chromeHidden(wasHidden: false, floating: false, anchor: 0, offset: 20),
                       "the bar's own height belongs to the top of the feed")
    }

    /// Travel under `flipDistance` holds whatever the bar was doing. Without this
    /// the bar flickers: a finger resting on the glass and the last millimetres of
    /// inertia both deliver a stream of sub-point deltas in both directions.
    func testTinyMovementsDoNotFlipTheChrome() {
        XCTAssertTrue(TownBarRules.chromeHidden(wasHidden: true, floating: true, anchor: 300, offset: 302))
        XCTAssertFalse(TownBarRules.chromeHidden(wasHidden: false, floating: true, anchor: 300, offset: 298))
        XCTAssertTrue(TownBarRules.chromeHidden(wasHidden: true, floating: true, anchor: 300, offset: 300))
    }

    // MARK: - Any speed: slow drags count, jitter does not (taste.md, 2026-09-24)

    /// Feeds a run of scroll offsets through the rule exactly as `TownView` does,
    /// frame by frame, and returns whether the bar is hidden after each frame.
    /// Mid-feed runs start floating: a bar mid-feed has been away and come back.
    private func drive(_ offsets: [CGFloat], startHidden: Bool, startFloating: Bool = true) -> [Bool] {
        var hidden = startHidden
        var floating = startFloating
        var previous = offsets[0]
        var anchor = offsets[0]
        var states: [Bool] = []
        for offset in offsets.dropFirst() {
            anchor = TownBarRules.directionAnchor(anchor: anchor, previousOffset: previous, offset: offset)
            hidden = TownBarRules.chromeHidden(wasHidden: hidden, floating: floating, anchor: anchor, offset: offset)
            floating = TownBarRules.chromeFloating(wasFloating: floating, hidden: hidden, offset: offset)
            previous = offset
            states.append(hidden)
        }
        return states
    }

    /// A slow drag moves 1–3pt a frame. Measured per frame, none of those steps
    /// ever passed the threshold, so a slow drag never took the bar away.
    func testSlowDragAccumulatesToHide() {
        let down = stride(from: CGFloat(300), through: 400, by: 2).map { $0 }
        XCTAssertEqual(drive(down, startHidden: false).last, true,
                       "50 frames of 2pt down must hide the bar")
    }

    func testSlowDragAccumulatesToShow() {
        let up = stride(from: CGFloat(400), through: 300, by: -2).map { $0 }
        XCTAssertEqual(drive(up, startHidden: true).last, false,
                       "50 frames of 2pt up must bring the bar back")
    }

    /// A finger resting on the glass: ±3pt forever, never a direction.
    func testJitterUnderThresholdDoesNotFlip() {
        let jitter = (0..<60).map { CGFloat(300 + ($0 % 2 == 0 ? 0 : 3)) }
        XCTAssertFalse(drive(jitter, startHidden: false).contains(true), "jitter must not hide the bar")
        XCTAssertFalse(drive(jitter, startHidden: true).contains(false), "jitter must not show the bar")
    }

    // MARK: - The feed carries the bar out of home (Instagram, 2026-09-27)

    /// Out of home the bar rides the scroll 1:1, and only its own height of it:
    /// half a bar of scroll is half the bar gone, and a rubber-band pull is home.
    func testTheFeedCarriesTheBarOutOneToOne() {
        XCTAssertEqual(TownBarRules.barTravel(offset: 0), 0)
        XCTAssertEqual(TownBarRules.barTravel(offset: -40), 0, "a pull past home is home")
        XCTAssertEqual(TownBarRules.barTravel(offset: 29), 29, "the bar follows the finger")
        XCTAssertEqual(TownBarRules.barTravel(offset: 400), TownBarRules.contentHeight)
    }

    /// The direction rule never fights the carry: inside the bar's own height the
    /// bar is carried, not hidden, whichever way the finger last went.
    func testTheDirectionRuleWaitsUntilTheBarHasBeenCarriedAway() {
        XCTAssertEqual(TownBarRules.hideAfter, TownBarRules.contentHeight)
        XCTAssertFalse(TownBarRules.chromeHidden(wasHidden: false, floating: false, anchor: 0, offset: 50))
        XCTAssertTrue(TownBarRules.chromeHidden(wasHidden: false, floating: false, anchor: 58, offset: 59),
                      "carried its full height, the bar is away at once")
    }

    /// A slow drag that slips back a little every step (11pt down, 2pt back)
    /// never builds a 12pt run. The bar still has to count as away once the feed
    /// has carried it off, so a scroll back up mid-feed brings it back. Before the
    /// fix it stayed faded out and "showing" at offset 122.
    func testAWobblyDragOutOfHomeStillLetsTheBarComeBack() {
        var offsets: [CGFloat] = [0]
        for _ in 0..<12 { offsets += [offsets.last! + 11, offsets.last! + 9] }
        let deepest = offsets.last!
        offsets += stride(from: deepest - 2, through: deepest - 30, by: -2).map { $0 }

        var hidden = false, floating = false
        var previous = offsets[0], anchor = offsets[0]
        var awayAtDeepest = false
        for offset in offsets.dropFirst() {
            anchor = TownBarRules.directionAnchor(anchor: anchor, previousOffset: previous, offset: offset)
            hidden = TownBarRules.chromeHidden(wasHidden: hidden, floating: floating, anchor: anchor, offset: offset)
            floating = TownBarRules.chromeFloating(wasFloating: floating, hidden: hidden, offset: offset)
            if offset == deepest { awayAtDeepest = hidden }
            previous = offset
        }
        XCTAssertGreaterThan(deepest - 30, TownBarRules.hideAfter, "the run back up stays mid-feed")
        XCTAssertTrue(awayAtDeepest, "away once carried off, wobbles and all")
        XCTAssertFalse(hidden, "a scroll back up mid-feed brings it back")
        XCTAssertTrue(floating, "and it comes back floating, not still carried off")
    }

    // MARK: - Bare at home, frosted circles while floating (Instagram, 2026-09-27)

    /// Instagram's side buttons are bare marks at the top of the feed and sit in
    /// frosted circles once the bar comes back over the feed. The whole trip:
    /// home, the first scroll down, away mid-feed, back mid-feed, home again.
    func testTheButtonsFloatOnlyAfterTheBarHasLeftMidFeed() {
        XCTAssertFalse(TownBarRules.chromeFloating(wasFloating: false, hidden: false, offset: 0),
                       "home is bare")
        XCTAssertFalse(TownBarRules.chromeFloating(wasFloating: false, hidden: false, offset: 30),
                       "the first scroll down, before the bar leaves, stays bare")
        XCTAssertTrue(TownBarRules.chromeFloating(wasFloating: false, hidden: true, offset: 400),
                      "the bar leaves floating, so it comes back with its circles")
        XCTAssertTrue(TownBarRules.chromeFloating(wasFloating: true, hidden: false, offset: 380),
                      "back over the feed, the circles stay")
        XCTAssertTrue(TownBarRules.chromeFloating(wasFloating: true, hidden: false, offset: 10),
                      "still over the feed near the top")
        XCTAssertFalse(TownBarRules.chromeFloating(wasFloating: true, hidden: false, offset: 0),
                       "home again is bare")
        XCTAssertFalse(TownBarRules.chromeFloating(wasFloating: true, hidden: false, offset: -60),
                       "a rubber-band pull past home is home")
    }

    // MARK: - The bar's height still does not follow the scroll

    /// The bar's height is a CONSTANT, and this is the guard on that.
    ///
    /// `TownBarRules` deliberately exposes nothing derived from the scroll at all now
    /// — the fade went with the lock (2026-09-21) and no height function preceded
    /// it. The bar is a `safeAreaInset` on the feed's scroll, so its height IS that
    /// scroll's top inset: anything read back off that scroll and fed to the height
    /// rang instead of settling (1420 direction reversals in 1422 samples; the feed
    /// would not scroll at all). If a height is ever derived from scroll again, it
    /// has to be driven by something the scroll does not read back.
    func testTheBarsHeightDoesNotFollowTheScroll() {
        XCTAssertEqual(TownBarRules.contentHeight, 58)
    }

    // MARK: - The soft top edge

    /// Stacked blurs add as squares, so at every band edge the stack must blur exactly
    /// the straight line to nothing that Instagram's edge measured.
    func testStackedBlursThinInAStraightLine() {
        for (top, steps) in [(CGFloat(4), 2), (6.5, 2), (6, 3)] {
            let layers = EdgeBlur.layers(top: top, steps: steps)
            XCTAssertEqual(layers.count, steps)
            for band in 0...steps {
                let t = CGFloat(band) / CGFloat(steps)
                // Every layer still solid at t blurs it; the ones thinning below t don't.
                let variance = layers.filter { $0.solidTo >= t }.reduce(0) { $0 + $1.sigma * $1.sigma }
                XCTAssertEqual(variance.squareRoot(), top * (1 - t), accuracy: 0.001, "\(top) at \(t)")
            }
        }
    }

    // MARK: - What the bar carries

    /// Pinterest's row (BP app you-tab 20, references/pinterest-top-logo), on Jesse's 402 pt phone: the house 26.4 pt wide,
    /// 16.3 from the left, its middle 32 under the status bar; the B 47.4 in, its capitals 20.6 tall and centred on the
    /// house. Counted as INK: a missing house or wordmark fails.
    func testTheHouseAndTheNameSitWherePinterestsDo() throws {
        let bitmap = try renderedRow()
        let all = 0.0..<1.0
        let house = try XCTUnwrap(bitmap.span(xFraction: 0..<(45 / 402), yFraction: all, where: isInk))
        XCTAssertEqual(Double(house.lowerBound) / 3, 16.3, accuracy: 0.7)
        XCTAssertEqual(Double(house.upperBound + 1) / 3, 42.7, accuracy: 0.7)
        let houseRows = try XCTUnwrap(bitmap.rows(xFraction: 0..<(45 / 402), yFraction: all, where: isInk))
        XCTAssertEqual(Double(houseRows.lowerBound + houseRows.upperBound + 1) / 6, 32, accuracy: 0.5)
        let name = try XCTUnwrap(bitmap.span(xFraction: (45 / 402)..<0.6, yFraction: all, where: isInk))
        XCTAssertEqual(Double(name.lowerBound) / 3, 47.4, accuracy: 0.7)
        // The B alone, the first letter: a capital, with nothing under the line.
        let capital = try XCTUnwrap(bitmap.rows(xFraction: (45 / 402)..<(58 / 402), yFraction: all, where: isInk))
        XCTAssertEqual(Double(capital.count) / 3, 20.6, accuracy: 0.7)
        XCTAssertEqual(Double(capital.lowerBound + capital.upperBound + 1) / 6, 32, accuracy: 0.5)
    }

    /// On Friends and Search your picture is the only thing at the right (Jesse, 2027-01-01): nothing between the
    /// name's full stop and its 45 pt ring, 16 pt from the edge.
    func testYourPictureIsAloneAtTheRightOffTown() throws {
        let bitmap = try renderedRow(bell: false)
        let drawn = { (r: UInt8, g: UInt8, b: UInt8, a: UInt8) in a > 200 && min(r, g, b) < 225 }
        XCTAssertEqual(bitmap.countPixels(xFraction: (190 / 402)..<(339 / 402), yFraction: 0..<1, where: drawn), 0)
        let picture = try XCTUnwrap(bitmap.span(xFraction: (339 / 402)..<1, yFraction: 0..<1, where: drawn))
        XCTAssertGreaterThanOrEqual(Double(picture.lowerBound) / 3, 340)
        XCTAssertLessThanOrEqual(Double(picture.upperBound) / 3, 387)
    }

    /// Town's bell is at the left of your picture, its middle 48 pt from the picture's, as Pinterest's + is from its
    /// chat mark, and level with the house (Jesse, 2027-01-01: "left to the profile on the home screen").
    func testTownsBellIsLeftOfYourPicture() throws {
        let bitmap = try renderedRow()
        let between = (190.0 / 402)..<(339.0 / 402)
        let bell = try XCTUnwrap(bitmap.span(xFraction: between, yFraction: 0..<1, where: isInk))
        XCTAssertEqual(Double(bell.lowerBound + bell.upperBound + 1) / 6, 402 - 16 - 22.5 - 48, accuracy: 0.7)
        XCTAssertEqual(Double(bell.count) / 3, 20.6, accuracy: 0.7)
        let rows = try XCTUnwrap(bitmap.rows(xFraction: between, yFraction: 0..<1, where: isInk))
        XCTAssertEqual(Double(rows.lowerBound + rows.upperBound + 1) / 6, 32, accuracy: 0.7)
    }

    /// Something new puts the yellow dot on the bell, and nowhere else in the row.
    func testSomethingNewPutsTheDotOnTheBell() async throws {
        let keep = try XCTUnwrap(UserDefaults(suiteName: "TopRowDot.\(UUID().uuidString)"))
        let notices = Notices(read: { Notices.samples(now: Date()) }, keep: keep)
        await notices.refresh()
        XCTAssertTrue(notices.somethingNew)
        let yellow = { (r: UInt8, g: UInt8, b: UInt8, a: UInt8) in a > 200 && r > 230 && g > 220 && b < 90 }
        // `ImageRenderer` draws UIKit glass as a yellow of its own, its green under 216: the ring's corner is read apart.
        let bell = (300.0 / 402)..<(339.0 / 402), corner = (372.0 / 402)..<(384.0 / 402)
        let new = try renderedRow(notices)
        XCTAssertGreaterThan(new.countPixels(xFraction: bell, yFraction: 0..<0.5, where: yellow), 200)
        XCTAssertEqual(new.countPixels(xFraction: corner, yFraction: 0..<0.45, where: yellow), 0)
        XCTAssertEqual(try renderedRow().countPixels(xFraction: bell, yFraction: 0..<1, where: yellow), 0)
    }

    private func renderedRow(_ notices: Notices? = nil, bell: Bool = true) throws -> HeaderBitmap {
        let renderer = ImageRenderer(
            content: TopRow(bell: bell)
                .environment(notices)
                .frame(width: 402)
                .background(Hue.paper)
        )
        renderer.scale = 3
        return try HeaderBitmap(cgImage: XCTUnwrap(renderer.cgImage))
    }

    // MARK: - The bell (BP app you-tab 20)

    /// The bell's ink fills its frame, so "24 pt tall" is what is seen: a wrong box would draw it small or cut it off.
    func testTheBellIsAsTallAsItSays() throws {
        let renderer = ImageRenderer(content: BellGlyph(height: 24).foregroundStyle(Hue.ink).padding(10).background(Hue.paper))
        renderer.scale = 3
        let bitmap = try HeaderBitmap(cgImage: XCTUnwrap(renderer.cgImage))
        let rows = try XCTUnwrap(bitmap.rows(xFraction: 0..<1, yFraction: 0..<1, where: isInk))
        let columns = try XCTUnwrap(bitmap.span(xFraction: 0..<1, yFraction: 0..<1, where: isInk))
        XCTAssertEqual(Double(rows.count) / 3, 24, accuracy: 0.7)
        XCTAssertEqual(Double(columns.count) / 3, 20.6, accuracy: 0.7)
    }

    private func isInk(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) -> Bool {
        alpha > 200 && max(red, green, blue) < 90
    }
}

private struct HeaderBitmap {
    let width: Int
    let height: Int
    private let rgba: [UInt8]

    init(cgImage: CGImage) throws {
        let pixelWidth = cgImage.width
        let pixelHeight = cgImage.height

        var bytes = [UInt8](repeating: 0, count: pixelWidth * pixelHeight * 4)
        let rendered = bytes.withUnsafeMutableBytes { storage -> Bool in
            guard let context = CGContext(
                data: storage.baseAddress,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: pixelWidth * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(
                cgImage,
                in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight)
            )
            return true
        }
        guard rendered else { throw HeaderBitmapError.contextCreationFailed }
        width = pixelWidth
        height = pixelHeight
        rgba = bytes
    }

    func pixel(x: Int, y: Int) -> (UInt8, UInt8, UInt8, UInt8) {
        let offset = (y * width + x) * 4
        return (rgba[offset], rgba[offset + 1], rgba[offset + 2], rgba[offset + 3])
    }

    func countPixels(
        xFraction: Range<Double>,
        yFraction: Range<Double>,
        where predicate: (_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: UInt8) -> Bool
    ) -> Int {
        let xStart = max(0, Int(Double(width) * xFraction.lowerBound))
        let xEnd = min(width, Int(Double(width) * xFraction.upperBound))
        let yStart = max(0, Int(Double(height) * yFraction.lowerBound))
        let yEnd = min(height, Int(Double(height) * yFraction.upperBound))

        var count = 0
        for y in yStart..<yEnd {
            for x in xStart..<xEnd {
                let offset = (y * width + x) * 4
                if predicate(rgba[offset], rgba[offset + 1], rgba[offset + 2], rgba[offset + 3]) {
                    count += 1
                }
            }
        }
        return count
    }

    /// The pixel columns, first to last, that hold a pixel `predicate` takes; nil for none.
    func span(
        xFraction: Range<Double>,
        yFraction: Range<Double>,
        where predicate: (_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: UInt8) -> Bool
    ) -> ClosedRange<Int>? {
        let xStart = max(0, Int(Double(width) * xFraction.lowerBound))
        let xEnd = min(width, Int(Double(width) * xFraction.upperBound))
        let yStart = max(0, Int(Double(height) * yFraction.lowerBound))
        let yEnd = min(height, Int(Double(height) * yFraction.upperBound))
        let columns = (xStart..<xEnd).filter { x in
            (yStart..<yEnd).contains { y in
                let offset = (y * width + x) * 4
                return predicate(rgba[offset], rgba[offset + 1], rgba[offset + 2], rgba[offset + 3])
            }
        }
        guard let first = columns.first, let last = columns.last else { return nil }
        return first...last
    }

    /// The pixel rows, first to last, that hold a pixel `predicate` takes; nil for none.
    func rows(
        xFraction: Range<Double>,
        yFraction: Range<Double>,
        where predicate: (_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: UInt8) -> Bool
    ) -> ClosedRange<Int>? {
        let columns = max(0, Int(Double(width) * xFraction.lowerBound))..<min(width, Int(Double(width) * xFraction.upperBound))
        let rows = (max(0, Int(Double(height) * yFraction.lowerBound))..<min(height, Int(Double(height) * yFraction.upperBound)))
            .filter { y in
                columns.contains { x in
                    let (r, g, b, a) = pixel(x: x, y: y)
                    return predicate(r, g, b, a)
                }
            }
        guard let first = rows.first, let last = rows.last else { return nil }
        return first...last
    }
}

private enum HeaderBitmapError: Error {
    case contextCreationFailed
}

// MARK: - The appearance choice on Settings' Appearance page

/// System / Light / Dark, the app's one preference. Its switch lived in the town
/// menu until 2026-10-25 and is back on Settings' Appearance page (BP app
/// settings-appearance 02); its rules stay locked down here.
@MainActor
final class AppearancePreferenceTests: XCTestCase {

    /// A throwaway `UserDefaults` suite per test, so nothing here can touch the
    /// simulator's real `bp.appearance` and change what a screenshot run sees.
    private func makeDefaults(_ name: String = #function) throws -> (UserDefaults, String) {
        let suite = "bp.appearance.tests.\(name).\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        return (defaults, suite)
    }

    // MARK: The three states

    /// System is NOT Light. `nil` is the absence of a request, which is what lets
    /// the phone keep deciding — mapping it to `.light` would pin the app light for
    /// everyone who never opened the menu.
    func testSystemMapsToNoRequestWhileLightAndDarkAreRequests() {
        XCTAssertNil(AppearanceChoice.system.colorScheme)
        XCTAssertEqual(AppearanceChoice.light.colorScheme, .light)
        XCTAssertEqual(AppearanceChoice.dark.colorScheme, .dark)
    }

    /// The same distinction in the UIKit spelling used by `ShareCenter`'s own
    /// window, which the root's `.preferredColorScheme` cannot reach.
    func testSystemIsUnspecifiedInTheUIKitSpellingToo() {
        XCTAssertEqual(AppearanceChoice.system.interfaceStyle, .unspecified)
        XCTAssertEqual(AppearanceChoice.light.interfaceStyle, .light)
        XCTAssertEqual(AppearanceChoice.dark.interfaceStyle, .dark)
    }

    /// While the Town feed holds the clock, `.system` asks for the phone's own
    /// scheme instead of for nothing (2026-09-27): with no request, iOS 26 inked the
    /// clock white over dark photos. Released, `.system` asks for nothing again, so
    /// an event page's hero photo keeps its white clock. Light and Dark never change.
    func testTheFeedHoldsTheClockByRequestingThePhonesOwnScheme() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AppearanceStore(defaults: defaults)

        store.choice = .system
        XCTAssertNil(store.requestedScheme, "released, System asks for nothing")
        store.holdClock("town", true)
        XCTAssertNotNil(store.requestedScheme, "held, System must be a request")
        XCTAssertEqual(store.requestedScheme, store.phoneScheme)

        for hold in [false, true] {
            store.holdClock("town", hold)
            store.choice = .light
            XCTAssertEqual(store.requestedScheme, .light)
            store.choice = .dark
            XCTAssertEqual(store.requestedScheme, .dark)
        }

        // Interests' white clock (onboarding 67): System asks for dark, over any hold; Light and Dark keep theirs.
        store.choice = .system
        store.holdWhiteClock(true)
        XCTAssertEqual(store.requestedScheme, .dark)
        store.choice = .light
        XCTAssertEqual(store.requestedScheme, .light)
        store.choice = .system
        store.holdWhiteClock(false)
        XCTAssertEqual(store.requestedScheme, store.phoneScheme, "the Town hold is back")

        XCTAssertEqual(AppearanceStore.scheme(of: UITraitCollection(userInterfaceStyle: .dark)), .dark)
        XCTAssertEqual(AppearanceStore.scheme(of: UITraitCollection(userInterfaceStyle: .light)), .light)
        XCTAssertEqual(AppearanceStore.scheme(of: UITraitCollection(userInterfaceStyle: .unspecified)), .light)
    }

    /// Town to Block Party: the new tab's appear can run before the old tab's disappear
    /// (2026-10-01), so the Town feed's release must leave the Block Party tab's hold (daily-tab 26).
    /// A school's page lets every hold go.
    func testATabSwitchKeepsTheNewTabsHoldOnTheClock() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AppearanceStore(defaults: defaults)
        store.choice = .system

        store.holdClock("town", true)
        var changes = 0
        let watch = store.objectWillChange.sink { changes += 1 }
        store.holdClock("daily", true)
        store.holdClock("town", false)
        watch.cancel()
        XCTAssertTrue(store.holdsClock, "Block Party tab still holds after Town lets go")
        XCTAssertEqual(changes, 0, "the hold moving between tabs changes nothing on screen, so redraws nothing")
        XCTAssertEqual(store.requestedScheme, store.phoneScheme)

        store.releaseClock()
        XCTAssertFalse(store.holdsClock)
        XCTAssertNil(store.requestedScheme)
    }

    /// A switch that is on, where a page tints its controls: ink in light, Apple's green in dark. Ink there was
    /// the dark ramp's cream, and Apple's white knob vanished on it (backlog 16, settings-appearance 02).
    func testASwitchThatIsOnIsInkInLightAndGreenInDark() {
        func hex(_ color: Color, _ style: UIUserInterfaceStyle) -> UInt32 {
            let resolved = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
            func channel(_ v: CGFloat) -> UInt32 { UInt32((v * 255).rounded()) }
            return channel(r) << 16 | channel(g) << 8 | channel(b)
        }
        XCTAssertEqual(hex(Hue.switchOn, .light), 0x111111)
        XCTAssertEqual(hex(Hue.switchOn, .dark), 0x30D158)
        XCTAssertNotEqual(hex(Hue.switchOn, .dark), hex(Hue.ink, .dark), "never the cream ink in dark")
    }

    func testTheControlOffersExactlyThreeOptionsInMenuOrder() {
        XCTAssertEqual(AppearanceChoice.allCases, [.system, .light, .dark])
        XCTAssertEqual(AppearanceChoice.allCases.map(\.label), ["System", "Light", "Dark"])
    }

    // MARK: Persistence

    /// The `bp.*` namespace is required and a `hygge.*` key must never come back —
    /// see the rename section of CLAUDE.md.
    func testTheStoredKeyIsInTheBPNamespace() {
        XCTAssertEqual(AppearanceStore.defaultsKey, "bp.appearance")
        XCTAssertFalse(AppearanceStore.defaultsKey.hasPrefix("hygge."))
    }

    func testDefaultsToSystemWhenNothingHasEverBeenStored() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(AppearanceStore(defaults: defaults).choice, .system)
    }

    /// A relaunch, simulated: a SECOND
    /// store built over the same suite, so it reads bytes that were genuinely
    /// written rather than an in-memory value handed between two references.
    func testAChoiceSurvivesARelaunch() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let firstLaunch = AppearanceStore(defaults: defaults)
        firstLaunch.choice = .dark

        XCTAssertEqual(defaults.string(forKey: AppearanceStore.defaultsKey), "dark")
        XCTAssertEqual(AppearanceStore(defaults: defaults).choice, .dark)
    }

    /// Including the way back. Choosing System again must WRITE "system", not clear
    /// the key and leave a stale "dark" behind it.
    func testChoosingSystemAgainIsPersistedAsSystem() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = AppearanceStore(defaults: defaults)
        store.choice = .dark
        store.choice = .system

        XCTAssertEqual(defaults.string(forKey: AppearanceStore.defaultsKey), "system")
        XCTAssertEqual(AppearanceStore(defaults: defaults).choice, .system)
        XCTAssertNil(AppearanceStore(defaults: defaults).choice.colorScheme)
    }

    /// Forward compat: a value this build does not know is "follow the phone", not
    /// a crash and not a guess at what the neighbour meant.
    func testAnUnreadableStoredValueFallsBackToSystem() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("sepia", forKey: AppearanceStore.defaultsKey)

        XCTAssertEqual(AppearanceStore(defaults: defaults).choice, .system)
        XCTAssertEqual(AppearanceChoice.stored(nil), .system)
    }
}
