import UIKit

/// Whether a logo's own ink reads on the ground behind it (BP app follow3-glass, Jesse 2026-12-04: "everything
/// must be readable"). A logo is faint when over half its ink sits under 2:1 contrast with the ground, as a white
/// or pale logo does on Follow 3's milky glass; that logo sits on dark glass instead. Read from the file's own
/// alpha (`EventLook.pixels`), so a cut-out white logo counts.
enum LogoInk {
    /// How opaque a pixel must be to count as ink (out of 255).
    private static let solid: UInt32 = 128
    /// Under this contrast with the ground, an ink pixel is hard to see.
    static let minContrast = 2.0
    /// Over this share of hard-to-see ink, the logo is faint.
    static let maxFaintShare = 0.5

    @MainActor private static var cache: [URL: Bool] = [:]

    /// Kept per logo: a ground never changes for one caller, and the grid asks on every draw.
    @MainActor static func isFaint(_ image: UIImage, url: URL, on ground: UIColor) -> Bool {
        if let faint = cache[url] { return faint }
        let faint = isFaint(image, on: ground)
        cache[url] = faint
        return faint
    }

    static func isFaint(_ image: UIImage, on ground: UIColor) -> Bool {
        (faintShare(image, on: ground) ?? 0) > maxFaintShare
    }

    /// The share of the logo's ink under `minContrast` with `ground`; nil when it has no ink to read.
    static func faintShare(_ image: UIImage, on ground: UIColor) -> Double? {
        guard let cg = image.cgImage else { return nil }
        let px = EventLook.pixels(of: cg)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ground.getRed(&r, green: &g, blue: &b, alpha: &a)
        let back = EventLook.luminance(UInt32(r * 255) << 16 | UInt32(g * 255) << 8 | UInt32(b * 255))
        var ink = 0, faint = 0
        var i = 0
        while i + 3 < px.count {
            let alpha = UInt32(px[i + 3])
            if alpha >= solid {
                // Premultiplied: divide the alpha back out for the pixel's own colour.
                func own(_ c: UInt8) -> UInt32 { min(255, UInt32(c) * 255 / alpha) }
                let lum = EventLook.luminance(own(px[i]) << 16 | own(px[i + 1]) << 8 | own(px[i + 2]))
                ink += 1
                if contrast(lum, back) < minContrast { faint += 1 }
            }
            i += 4
        }
        return ink == 0 ? nil : Double(faint) / Double(ink)
    }

    /// WCAG's contrast ratio of two luminances (`EventLook.luminance`), 1 to 21.
    static func contrast(_ a: Double, _ b: Double) -> Double {
        (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
