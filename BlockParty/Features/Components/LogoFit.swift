import SwiftUI

/// A logo as a small circle shows it: its own ink without the empty border its file carries, and how
/// far that ink reaches from its middle, so the circle can size it to sit wholly inside (Jesse,
/// 2026-11-10: The House's square logo broke out of its circle and Sal's lost its ends under the
/// ring). A round badge reaches about half its width and fills the circle (Jesse, 2026-10-24: "make it
/// fit the icon better"); a square or a wordmark reaches to its corners and sits smaller. Worked out
/// from the picture itself, so a new logo needs no marking.
struct LogoFit {
    let image: UIImage
    /// The farthest ink from the trimmed image's middle, over its width: 0.5 for a full round badge,
    /// about 0.71 for a full square. A circle of diameter d shows the image `d / 2 / reach` wide.
    let reach: CGFloat
    /// The ink of the `sample` copy, inside its box, row by row: what `seat` checks a corner against.
    private var mask: [Bool] = []
    private var columns = 0

    /// Side of the copy the ink is read from: enough to find the border, cheap enough for a feed.
    private static let sample = 96
    /// How far from white a pixel must be to count as ink (out of 255), on a white ground: low enough for a logo's palest
    /// part, which was cut off flat at 24 (Trobec's grey swirl, Golden Hour's rays; 2026-12-26).
    private static let inkStep = 5

    @MainActor private static var cache: [URL: LogoFit] = [:]

    @MainActor static func of(_ image: UIImage, url: URL) -> LogoFit {
        if let fit = cache[url] { return fit }
        let fit = LogoFit(image)
        cache[url] = fit
        return fit
    }

    init(_ image: UIImage) {
        guard let cg = image.cgImage, let ink = Self.ink(cg) else {
            self.image = image
            reach = 0.71
            return
        }
        let n = Self.sample
        // The ink's box in the sample, then in the file's own pixels.
        var minX = n, minY = n, maxX = -1, maxY = -1
        for y in 0..<n { for x in 0..<n where ink[y * n + x] {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        } }
        guard maxX >= minX, maxY >= minY else {
            self.image = image
            reach = 0.71
            return
        }
        let sx = CGFloat(cg.width) / CGFloat(n), sy = CGFloat(cg.height) / CGFloat(n)
        let box = CGRect(x: CGFloat(minX) * sx, y: CGFloat(minY) * sy,
                         width: CGFloat(maxX - minX + 1) * sx, height: CGFloat(maxY - minY + 1) * sy).integral
        columns = maxX - minX + 1
        mask = (minY...maxY).flatMap { y in ink[(y * n + minX)...(y * n + maxX)] }
        let trimmed = cg.cropping(to: box).map { UIImage(cgImage: $0, scale: image.scale, orientation: image.imageOrientation) }
        self.image = trimmed ?? image

        // Each ink pixel's far corner from the box's middle, in the file's pixels: never under the truth.
        let cx = CGFloat(minX + maxX + 1) / 2, cy = CGFloat(minY + maxY + 1) / 2
        var far: CGFloat = 0
        for y in minY...maxY { for x in minX...maxX where ink[y * n + x] {
            let dx = max(abs(CGFloat(x) - cx), abs(CGFloat(x + 1) - cx)) * sx
            let dy = max(abs(CGFloat(y) - cy), abs(CGFloat(y + 1) - cy)) * sy
            far = max(far, (dx * dx + dy * dy).squareRoot())
        } }
        reach = far / (CGFloat(maxX - minX + 1) * sx)
    }

    /// A round badge: its ink reaches little past half its width.
    private static let round: CGFloat = 0.56
    /// How much of its ink a corner may hide before a logo makes way: a hair, never a letter.
    private static let hidden = 0.005

    /// How a logo sits on a white circle: its ink's width and how far above the middle it rests.
    struct Seat: Equatable {
        let width: CGFloat
        var lift: CGFloat = 0
    }

    /// How wide the ink is on a circle `disc` across, the Place page's (Mock 3: 71 of 96 pt at most, wide or tall) and
    /// never past the circle 5 of 96 pt inside its edge: a square sits smaller. The one size for a logo on a circle, so
    /// the empty border in a file never shows.
    func across(disc: CGFloat) -> CGFloat {
        let shape = image.size.height > 0 ? min(1, image.size.width / image.size.height) : 1
        return disc * min(BusinessPage.logoInk / BusinessPage.logoDisc * shape,
                          BusinessPage.logoSide / BusinessPage.logoDisc / 2 / max(reach, 0.5))
    }

    /// How wide the ink is as a logo `side` at its longest on a small white disc a fifth wider or more (Notifications,
    /// the hello pill, Linked, a team's next game): a square goes smaller, so its corners stay on the disc.
    func inside(_ side: CGFloat) -> CGFloat {
        let shape = image.size.height > 0 ? min(1, image.size.width / image.size.height) : 1
        return side * min(shape, 1.15 / 2 / max(reach, 0.5))
    }

    /// `across`, in the middle. With something over the circle's lower right (the Event page's date tile), its top left
    /// corner `corner` from the circle's middle each way: a round badge stays, only its rim goes under, and any other logo
    /// rises up to `rise`, then shrinks, until none of it is hidden, so no name loses a letter.
    func seat(disc: CGFloat, corner: CGFloat? = nil, rise: CGFloat = 0) -> Seat {
        let full = across(disc: disc)
        guard let corner, reach > Self.round, !mask.isEmpty else { return Seat(width: full) }
        var seat = Seat(width: full)
        for step in 0..<8 {
            for third in 0...3 {
                seat = Seat(width: full * (1 - 0.05 * CGFloat(step)), lift: rise * CGFloat(third) / 3)
                if hides(seat, corner: corner) <= Self.hidden { return seat }
            }
        }
        return seat
    }

    /// The share of the ink right of and below `corner`.
    private func hides(_ seat: Seat, corner: CGFloat) -> Double {
        let rows = mask.count / columns
        let dx = seat.width / CGFloat(columns), dy = seat.width * image.size.height / max(image.size.width, 1) / CGFloat(rows)
        var all = 0, under = 0
        for (i, inked) in mask.enumerated() where inked {
            all += 1
            let x = (CGFloat(i % columns) + 0.5 - CGFloat(columns) / 2) * dx
            let y = (CGFloat(i / columns) + 0.5 - CGFloat(rows) / 2) * dy - seat.lift
            if x > corner, y > corner { under += 1 }
        }
        return Double(under) / Double(max(all, 1))
    }

    /// Which pixels of a `sample`-square copy are ink: any that would show on white and, in a cut-out file, its own white
    /// too. Read as page, a white outline was cut off flat on dark glass (2026-12-27).
    private static func ink(_ cg: CGImage) -> [Bool]? {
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
        let cutOut = (0..<(n * n)).contains { px[$0 * 4 + 3] < 128 }
        return (0..<(n * n)).map { i in
            // How far the darkest channel falls from white once the pixel lies on white.
            let alpha = px[i * 4 + 3]
            let fall = Int(alpha) - Int(min(px[i * 4], px[i * 4 + 1], px[i * 4 + 2]))
            return fall > inkStep || (cutOut && alpha >= 128)
        }
    }
}

/// A Search logo on a circle `disc` across, at `LogoFit`'s one size: the Event page's host, Follow's tiles, Edit place and
/// the business setup's list. The circle itself is the caller's. Nothing until the logo is in.
struct SeatedLogo: View {
    let logo: SearchLogo
    let disc: CGFloat
    /// The corner of what covers the circle's lower right, from its middle, and how far a logo may rise to clear it.
    var corner: CGFloat? = nil
    var rise: CGFloat = 0

    @ObservedObject private var cache = POILogoCache.shared
    @State private var seat: LogoFit.Seat?

    var body: some View {
        let fit = cache.image(for: logo.url).map { LogoFit.of($0, url: logo.url) }
        ZStack {
            // Drawn only once its size is known, so a logo that lands late fades in at its size and never shrinks to it.
            if let fit {
                let place = seat ?? fit.seat(disc: disc, corner: corner, rise: rise)
                let shape = fit.image.size.height / max(fit.image.size.width, 1)
                CastLogo(logo: logo, side: place.width * max(1, shape), strength: 0, trim: true)
                    .offset(y: -place.lift)
                    .transition(.opacity)
            }
        }
        .frame(width: disc, height: disc)
        .animation(Motion.smooth, value: fit != nil)
        // Worked out once: the page redraws as it scrolls.
        .onChange(of: fit != nil, initial: true) { _, _ in seat = fit?.seat(disc: disc, corner: corner, rise: rise) }
        .task(id: logo.url) { cache.prefetch([logo.url]) }
    }
}
