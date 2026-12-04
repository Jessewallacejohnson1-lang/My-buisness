import XCTest
@testable import BlockParty

/// Follow 3's readable rule (`LogoInk`, BP app follow3-glass, Jesse 2026-12-04: "everything must be readable"):
/// a logo whose ink mostly vanishes on milky glass gets clear glass instead.
final class LogoInkTests: XCTestCase {
    /// The milky glass as the rule reads it.
    private let milky = UIColor(red: 0.82, green: 0.83, blue: 0.85, alpha: 1)

    /// A 100-pixel cut-out logo: `draw` in `color` on nothing.
    private func logo(_ color: UIColor, _ draw: (CGContext) -> Void = { $0.fillEllipse(in: CGRect(x: 20, y: 20, width: 60, height: 60)) }) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100), format: format).image { ctx in
            color.setFill()
            draw(ctx.cgContext)
        }
    }

    func testAWhiteLogoIsFaintOnMilkyGlass() {
        XCTAssertEqual(LogoInk.faintShare(logo(.white), on: milky) ?? 0, 1, accuracy: 0.02)
        XCTAssertTrue(LogoInk.isFaint(logo(.white), on: milky))
    }

    func testAPaleYellowLogoIsFaint() {
        XCTAssertTrue(LogoInk.isFaint(logo(UIColor(red: 1, green: 0.92, blue: 0.55, alpha: 1)), on: milky))
    }

    func testAnInkLogoReads() {
        XCTAssertEqual(LogoInk.faintShare(logo(.black), on: milky) ?? 1, 0, accuracy: 0.02)
        XCTAssertFalse(LogoInk.isFaint(logo(.black), on: milky))
    }

    /// Sal's red reads on milky glass (about 3:1).
    func testARedLogoReads() {
        XCTAssertFalse(LogoInk.isFaint(logo(UIColor(red: 0.85, green: 0.1, blue: 0.12, alpha: 1)), on: milky))
    }

    /// Mostly white with a small dark mark is still faint: the mark alone isn't the logo.
    func testMostlyWhiteInkIsFaint() {
        let image = logo(.white) { ctx in
            ctx.fill(CGRect(x: 10, y: 10, width: 80, height: 60))
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 10, y: 70, width: 80, height: 20))
        }
        XCTAssertEqual(LogoInk.faintShare(image, on: milky) ?? 0, 0.75, accuracy: 0.05)
        XCTAssertTrue(LogoInk.isFaint(image, on: milky))
    }

    /// A see-through file has no ink to judge: it keeps the milky glass.
    func testAnEmptyLogoIsNotFaint() {
        let image = logo(.clear) { _ in }
        XCTAssertNil(LogoInk.faintShare(image, on: milky))
        XCTAssertFalse(LogoInk.isFaint(image, on: milky))
    }

    func testContrastIsWCAGs() {
        XCTAssertEqual(LogoInk.contrast(LogoInk.luminance(1, 1, 1), LogoInk.luminance(0, 0, 0)), 21, accuracy: 0.01)
    }
}
