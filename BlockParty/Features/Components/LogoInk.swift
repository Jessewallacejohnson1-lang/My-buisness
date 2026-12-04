import UIKit

/// Whether a logo's own ink reads on the ground behind it (BP app follow3-glass, Jesse 2026-12-04: "everything
/// must be readable"). A logo is faint when over half its ink sits under 2:1 contrast with the ground, as a white
/// or pale logo does on Follow 3's milky glass. Read from the file's own alpha, so a cut-out white logo counts.
enum LogoInk {
    /// Side of the copy the ink is read from: enough for a logo's colours, cheap enough for a grid.
    private static let sample = 64
    /// How opaque a pixel must be to count as ink (out of 255).
    private static let solid = 128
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
        let n = sample
        var px = [UInt8](repeating: 0, count: n * n * 4)
        let drawn = px.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                      bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard drawn else { return nil }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ground.getRed(&r, green: &g, blue: &b, alpha: &a)
        let back = luminance(Double(r), Double(g), Double(b))
        var ink = 0, faint = 0
        for i in 0..<(n * n) {
            let alpha = Int(px[i * 4 + 3])
            guard alpha >= solid else { continue }
            // Premultiplied: divide the alpha back out for the pixel's own colour.
            let k = 1 / Double(alpha)
            let lum = luminance(Double(px[i * 4]) * k, Double(px[i * 4 + 1]) * k, Double(px[i * 4 + 2]) * k)
            ink += 1
            if contrast(lum, back) < minContrast { faint += 1 }
        }
        return ink == 0 ? nil : Double(faint) / Double(ink)
    }

    /// WCAG's relative luminance of an sRGB colour, each part 0...1.
    static func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
        func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }

    /// WCAG's contrast ratio of two luminances, 1 to 21.
    static func contrast(_ a: Double, _ b: Double) -> Double {
        (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
