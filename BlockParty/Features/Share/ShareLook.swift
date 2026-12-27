//
//  ShareLook.swift
//  Block Party — the share card's colours (BP app share-sheet 01).
//

import SwiftUI

/// The share card's ground, measured off Luma's (BP app `references/share-card-simpler/SPEC.md`): its grey under the
/// panel's white wash, #7A7A7A at the top to #909090 at the foot. A colourful picture's ground is that same grey turned
/// to the picture's own hue. White words on it.
nonisolated struct ShareLook: Equatable, Sendable {
    let top: UInt32
    let foot: UInt32

    /// Under this saturation a picture's colour counts as grey (`EventLook.grey` is 0).
    static let greyBelow = 0.08

    static let grey = ShareLook(top: 0x7A7A7A, foot: 0x909090)

    /// The ground for a picture's colour; grey for none and for a grey.
    static func colour(_ rgb: UInt32?) -> ShareLook {
        guard let hue = hue(rgb) else { return grey }
        return ShareLook(top: hsv(hue, 0.20, 0.478), foot: hsv(hue, 0.25, 0.565))
    }

    /// The colour's hue (0 to 1), or nil for none and for a grey.
    static func hue(_ rgb: UInt32?) -> Double? {
        guard let rgb else { return nil }
        let (h, s, _) = hsv(of: rgb)
        return s < greyBelow ? nil : h
    }

    /// Hue (0 to 1), saturation and brightness, as Python's colorsys gives them (the mock's rule).
    static func hsv(of rgb: UInt32) -> (Double, Double, Double) {
        let r = Double(rgb >> 16 & 0xFF) / 255, g = Double(rgb >> 8 & 0xFF) / 255, b = Double(rgb & 0xFF) / 255
        let high = max(r, g, b), low = min(r, g, b), d = high - low
        guard high > 0, d > 0 else { return (0, 0, high) }
        let h = high == r ? (g - b) / d + (g < b ? 6 : 0) : high == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h / 6, d / high, high)
    }

    static func hsv(_ h: Double, _ s: Double, _ v: Double) -> UInt32 {
        let i = Int(h * 6) % 6, f = h * 6 - Double(Int(h * 6))
        let p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s)
        let (r, g, b) = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][i]
        func channel(_ c: Double) -> UInt32 { UInt32((c * 255).rounded()) }
        return channel(r) << 16 | channel(g) << 8 | channel(b)
    }
}
