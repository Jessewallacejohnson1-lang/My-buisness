//
//  ShareCard.swift
//  Block Party — the card a share shows and sends (BP app share-sheet 01).
//

import ImageIO
import SwiftUI

/// The share card, Hypelist's measured story card (BP app `references/share-sheet/SPEC.md`): its look's fade with light
/// along its edges and fine grain, the picture in its middle, and the Block Party name under it, 15% larger than the
/// mock's first and 6 pt nearer the picture (Jesse, 2026-11-19). The picture keeps its own shape, and a flyer that says
/// its own name is the card itself (`ShareShape`, BP app framed-card 05). Plain views only, so `ImageRenderer` draws
/// exactly what the sheet shows.
struct ShareCard: View {
    let story: ShareStory
    /// The look around the picture. nil draws the picture that's sent: no look around it and square edges (Jesse,
    /// 2026-12-02, BP app framed-card 05).
    let look: ShareLook?
    /// The picture, decoded. Nil with a photo to come shimmers until it lands; nil with none, the yellow face.
    let photo: CGImage?

    /// The card's size in the sheet: today's 216 x 385 until the picture's shape is known.
    static func size(_ story: ShareStory, photo: CGImage?) -> CGSize {
        ShareShape.card(aspect: ShareShape.aspect(of: photo), bare: isBare(story, photo: photo))
    }

    /// A flyer that says its own name, once it's in: the card is the flyer alone.
    static func isBare(_ story: ShareStory, photo: CGImage?) -> Bool { story.bare && photo != nil }

    private var aspect: CGFloat? { ShareShape.aspect(of: photo) }
    /// The picture that's sent has no picture to wait for: the yellow face keeps today's 150 x 188 shape.
    private var size: CGSize {
        look == nil ? ShareShape.card(aspect: aspect ?? ShareMetric.faceWidth / ShareMetric.faceHeight, bare: true)
            : Self.size(story, photo: photo)
    }

    var body: some View {
        Group {
            if let look, !Self.isBare(story, photo: photo) {
                framed(look)
            } else {
                bare
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: look == nil ? 0 : Radius.shareCard, style: .continuous))
        // A picture that's sent: the same in dark mode as in light, so white words stay white.
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
    }

    /// The picture in its look: 33 pt around it, the name 16 pt under it. Before its shape is known, today's card.
    private func framed(_ look: ShareLook) -> some View {
        VStack(spacing: ShareMetric.nameGap) {
            face
            BlockPartyWordmark(height: ShareMetric.name)
                .foregroundStyle(look.dark ? Hue.surface : Hue.ink)
        }
        .padding(.top, aspect == nil ? 0 : ShareMetric.lookPad)
        .frame(width: size.width, height: size.height, alignment: aspect == nil ? .center : .top)
        .background(LinearGradient(stops: look.stops, startPoint: .top, endPoint: .bottom))
        .overlay { edges(look) }
        .overlay { ShareGrain() }
    }

    /// The picture card: the photo with its title and line over a shade, else the Event page's yellow with ink words.
    private var face: some View {
        let yellow = story.photo == nil
        let side = ShareShape.face(aspect: aspect)
        return ZStack(alignment: .bottomLeading) {
            fill(side)
            VStack(alignment: .leading, spacing: ShareMetric.lineGap) {
                title
                Text(story.line)
                    .font(.sans(12))
                    .opacity(ShareMetric.lineOpacity)
                    .lineLimit(1)
            }
            .foregroundStyle(yellow ? Hue.onBrandDisc : Hue.surface)
            .padding(ShareMetric.facePad)
            .frame(width: side.width, alignment: .leading)
        }
        .frame(width: side.width, height: side.height)
        .clipShape(RoundedRectangle(cornerRadius: Radius.shareFace, style: .continuous))
        .shadow(color: .black.opacity(ShareMetric.faceShadow), radius: ShareMetric.faceShadowRadius, y: ShareMetric.faceShadowY)
    }

    /// The picture alone, edge to edge: a flyer that says its own name in the sheet, and the picture that's sent. Our
    /// title only where the picture doesn't say it; the day and time at the foot's left, the name small at its right.
    private var bare: some View {
        let yellow = story.photo == nil
        return ZStack(alignment: .bottomLeading) {
            fill(size)
            VStack(alignment: .leading, spacing: ShareMetric.lineGap) {
                if !story.bare { title }
                HStack(alignment: .bottom, spacing: ShareMetric.bareGap) {
                    Text(story.line)
                        .font(.sans(12))
                        .opacity(ShareMetric.lineOpacity)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    BlockPartyWordmark(height: ShareMetric.bareName)
                        .opacity(yellow ? 1 : ShareMetric.bareNameOpacity)
                }
            }
            .foregroundStyle(yellow ? Hue.onBrandDisc : Hue.surface)
            .padding(.horizontal, ShareMetric.facePad)
            .padding(.bottom, ShareMetric.bareFoot)
        }
    }

    private var title: some View {
        Text(story.title)
            .font(.display(ShareMetric.title, relativeTo: .title3))
            .lineHeight(Font.cardTitleLine)
            .lineLimit(3)
            .minimumScaleFactor(0.7)
    }

    /// The picture, filling its box with its ends cut, a shade over its foot; else the yellow, or a shimmer while it loads.
    @ViewBuilder private func fill(_ box: CGSize) -> some View {
        if let photo {
            Image(decorative: photo, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: box.width, height: box.height)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(ShareMetric.shade)], startPoint: .top, endPoint: .bottom)
                .frame(width: box.width, height: box.height * ShareMetric.shadeReach)
        } else if story.photo == nil {
            Hue.brandDisc
        } else {
            SkeletonBlock(cornerRadius: 0).shimmering()
        }
    }

    /// Light along the sides and the top, fading inward, as on Hypelist's card's edges.
    private func edges(_ look: ShareLook) -> some View {
        let light = Hue.surface.opacity(look.dark ? ShareMetric.edgeOnDark : ShareMetric.edgeOnPale)
        return ZStack {
            HStack(spacing: 0) {
                LinearGradient(colors: [light, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: ShareMetric.edge)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, light], startPoint: .leading, endPoint: .trailing)
                    .frame(width: ShareMetric.edge)
            }
            VStack(spacing: 0) {
                LinearGradient(colors: [light, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: ShareMetric.edgeTop)
                Spacer(minLength: 0)
            }
        }
        .allowsHitTesting(false)
    }

    /// The look's colour: the picture's own, grey once called off.
    static func colour(of image: CGImage, cancelled: Bool) -> UInt32 {
        cancelled ? EventLook.grey : EventLook.dominant(pixels: EventLook.pixels(of: image))
    }

    /// The picture, from the cache a card or page already filled, else fetched and decoded here.
    static func picture(_ url: URL) async -> CGImage? {
        if let shown = FeedCardImageLoader.shared.largest(for: url) { return shown }
        let data: Data?
        if url.isFileURL {
            data = try? Data(contentsOf: url)
        } else {
            data = try? await URLSession.shared.data(from: url).0
        }
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: ShareMetric.decodePixels]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// A held Town card, lifted in its share card's look (BP app framed-card 02): the sheet's first look, from the picture
/// the card already shows, so it lifts in its own shape at once; else the picture loads here.
struct HoldShareCard: View {
    let story: ShareStory
    let cancelled: Bool
    @State private var loaded: CGImage?

    var body: some View {
        let photo = loaded ?? story.photo.flatMap { FeedCardImageLoader.shared.largest(for: $0) }
        // No picture, charcoal.
        let colour = photo.map { ShareCard.colour(of: $0, cancelled: cancelled) }
        ShareCard(story: story, look: .colour(colour), photo: photo)
            .task {
                guard photo == nil, let url = story.photo else { return }
                loaded = await ShareCard.picture(url)
            }
    }
}

/// Fine grain over the card, about 3.8 brightness levels a pixel as Hypelist's: one pixel in two a touch lighter, the
/// other a touch darker, a third of a point each, the same pattern every time.
private struct ShareGrain: View {
    private static let tile: CGImage? = {
        let side = 128
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        var seed: UInt32 = 7
        for i in stride(from: 0, to: bytes.count, by: 4) {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let level: UInt8 = seed >> 31 == 0 ? 0 : 255
            let alpha = ShareMetric.grain
            // Premultiplied: white at `alpha` is (alpha, alpha, alpha, alpha), black is (0, 0, 0, alpha).
            bytes[i] = level == 0 ? 0 : alpha
            bytes[i + 1] = bytes[i]
            bytes[i + 2] = bytes[i]
            bytes[i + 3] = alpha
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)
        return provider.flatMap {
            CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                    provider: $0, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }
    }()

    var body: some View {
        if let tile = Self.tile {
            Image(decorative: tile, scale: 3)
                .resizable(resizingMode: .tile)
                .allowsHitTesting(false)
        }
    }
}

/// The share sheet's measures, from Hypelist's (BP app `references/share-sheet/SPEC.md`), in points.
nonisolated enum ShareMetric {
    /// The sheet's top, down the screen.
    static let sheetTop: CGFloat = 88
    /// Send to's sheet, Search's, its top this far down the screen: Instagram's share sheet on the mock (backlog 48).
    static let pickerTop: CGFloat = 330
    static let titleTop: CGFloat = 29
    static let cardsTop: CGFloat = 88
    static let peopleTop: CGFloat = 542
    static let ruleTop: CGFloat = 635.7
    static let appsTop: CGFloat = 652
    /// A row's circle, its word and the space under it, from the row's top.
    static let rowFoot: CGFloat = 106
    /// The space under the card a short phone gives up first, of its 69: down to 24.
    static let gapGive: CGFloat = 45

    /// Today's card, kept while a picture's shape is unknown or there is none; every card fits its height.
    static let cardWidth: CGFloat = 216
    static let cardHeight: CGFloat = 385
    /// The second look, off to the side, at 85%.
    static let sideScale: CGFloat = 0.85
    static let cardGap: CGFloat = 8

    static let faceWidth: CGFloat = 150
    static let faceHeight: CGFloat = 188
    static let facePad: CGFloat = 12
    static let title: CGFloat = 21
    static let lineGap: CGFloat = 4
    static let lineOpacity: Double = 0.9
    static let shade: Double = 0.7
    static let shadeReach: CGFloat = 0.65
    static let faceShadow: Double = 0.14
    static let faceShadowRadius: CGFloat = 15
    static let faceShadowY: CGFloat = 10

    static let name: CGFloat = 17.25
    static let nameGap: CGFloat = 16
    /// The look around a picture in its own shape, at its sides, its top and under the name (framed-card 05).
    static let lookPad: CGFloat = 33
    /// A bare flyer's name at its foot's right: 15 tall, 80% white, 11 up; 10 between it and the day and time (picked).
    static let bareName: CGFloat = 15
    static let bareNameOpacity: Double = 0.8
    static let bareFoot: CGFloat = 11
    static let bareGap: CGFloat = 10
    static let edge: CGFloat = 25
    static let edgeTop: CGFloat = 30
    static let edgeOnDark: Double = 0.3
    static let edgeOnPale: Double = 0.75
    static let grain: UInt8 = 9
    static let decodePixels = 900

    /// The round buttons: 58.5 across, 80 apart, the first 33.7 in, the word 9 under.
    static let circle: CGFloat = 58.5
    static let circleGap: CGFloat = 21.5
    static let rowSide: CGFloat = 33.7
    static let wordTop: CGFloat = 9
    static let wordWidth: CGFloat = 76
    static let glyph: CGFloat = 24
    static let badge: CGFloat = 22
    static let badgeRing: CGFloat = 2.5
    static let badgeGlyph: CGFloat = 11
    static let copiedHold: Duration = .seconds(1.5)
}

/// The share card's shape (Jesse, 2026-12-01, BP app framed-card 05, `references/share-card-shape/SPEC.md`): the face
/// keeps the picture's own shape between 9:16 and 2:1, its ends cut past that, always about 150 x 188's area, so a wide
/// picture is not small and a tall one is not huge.
nonisolated enum ShareShape {
    static let tallest: CGFloat = 9.0 / 16
    static let widest: CGFloat = 2

    static func aspect(of image: CGImage?) -> CGFloat? {
        guard let image, image.height > 0 else { return nil }
        return CGFloat(image.width) / CGFloat(image.height)
    }

    /// The face for a picture this shape (width over height); nil, today's 150 x 188.
    static func face(aspect: CGFloat?) -> CGSize {
        guard let aspect, aspect > 0 else { return CGSize(width: ShareMetric.faceWidth, height: ShareMetric.faceHeight) }
        let shape = min(widest, max(tallest, aspect))
        let width = (ShareMetric.faceWidth * ShareMetric.faceHeight * shape).squareRoot().rounded()
        return CGSize(width: width, height: (width / shape).rounded())
    }

    /// The card: the look 33 pt around the face and the name under it; bare, the flyer alone as wide as that card would
    /// be. nil, today's 216 x 385.
    static func card(aspect: CGFloat?, bare: Bool) -> CGSize {
        guard let aspect, aspect > 0 else { return CGSize(width: ShareMetric.cardWidth, height: ShareMetric.cardHeight) }
        let face = face(aspect: aspect)
        let width = face.width + 2 * ShareMetric.lookPad
        if bare { return CGSize(width: width, height: (width * face.height / face.width).rounded()) }
        return CGSize(width: width,
                      height: ShareMetric.lookPad + face.height + ShareMetric.nameGap + ShareMetric.name + ShareMetric.lookPad)
    }
}
