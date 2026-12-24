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
    /// The picture, decoded. Nil with a photo to come shimmers until it lands or fails (`firstPicture`); nil with none,
    /// the mark's face.
    let photo: CGImage?
    /// With no photo, the mark's logo or profile picture, decoded; nil while it loads (its colour alone).
    var markPicture: CGImage? = nil

    /// The card's size in the sheet: today's 216 x 385 until the picture's shape is known.
    static func size(_ story: ShareStory, photo: CGImage?) -> CGSize {
        ShareShape.card(aspect: ShareShape.aspect(of: photo), bare: isBare(story, photo: photo))
    }

    /// A flyer that says its own name, once it's in: the card is the flyer alone.
    static func isBare(_ story: ShareStory, photo: CGImage?) -> Bool { story.bare && photo != nil }

    private var aspect: CGFloat? { ShareShape.aspect(of: photo) }
    /// The picture that's sent has no picture to wait for: the mark's face keeps today's 150 x 188 shape.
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

    /// The picture card: the photo with its title and line over a shade, else its mark with ink words under it.
    private var face: some View {
        let side = ShareShape.face(aspect: aspect)
        return ZStack(alignment: .bottomLeading) {
            if story.photo == nil {
                marked(side) { faceWords }
            } else {
                fill(side)
                faceWords
                    .foregroundStyle(Hue.surface)
                    .padding(ShareMetric.facePad)
                    .frame(width: side.width, alignment: .leading)
            }
        }
        .frame(width: side.width, height: side.height)
        .clipShape(RoundedRectangle(cornerRadius: Radius.shareFace, style: .continuous))
        .shadow(color: .black.opacity(ShareMetric.faceShadow), radius: ShareMetric.faceShadowRadius, y: ShareMetric.faceShadowY)
    }

    /// The picture alone, edge to edge: a flyer that says its own name in the sheet, and the picture that's sent. Our
    /// title only where the picture doesn't say it; the day and time at the foot's left, the name small at its right.
    private var bare: some View {
        ZStack(alignment: .bottomLeading) {
            if story.photo == nil {
                marked(size) { bareWords(name: 1) }
            } else {
                fill(size)
                bareWords(name: ShareMetric.bareNameOpacity)
                    .foregroundStyle(Hue.surface)
                    .padding(.horizontal, ShareMetric.facePad)
                    .padding(.bottom, ShareMetric.bareFoot)
            }
        }
    }

    private var faceWords: some View {
        VStack(alignment: .leading, spacing: ShareMetric.lineGap) {
            title
            Text(story.line)
                .font(.sans(12))
                .opacity(ShareMetric.lineOpacity)
                .lineLimit(1)
        }
    }

    private func bareWords(name: Double) -> some View {
        VStack(alignment: .leading, spacing: ShareMetric.lineGap) {
            if !story.bare { title }
            HStack(alignment: .bottom, spacing: ShareMetric.bareGap) {
                Text(story.line)
                    .font(.sans(12))
                    .opacity(ShareMetric.lineOpacity)
                    .lineLimit(2)
                Spacer(minLength: 0)
                BlockPartyWordmark(height: ShareMetric.bareName)
                    .opacity(name)
            }
        }
    }

    /// No photo: the mark in the room above the words, on its logo's Search backdrop (a neutral one for anything but a
    /// logo), the words in ink under it (BP app framed-card 07, mock https://claude.ai/artifact/PfVg8eDWKz8JEyeTtu8c2r).
    private func marked<Words: View>(_ box: CGSize, @ViewBuilder words: () -> Words) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ShareMarkPicture(mark: story.mark, picture: markPicture, box: box)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // The card reads as its title and line; the mark only repeats a name.
                .accessibilityHidden(true)
                .padding(.top, ShareMetric.markTop)
            words()
                .foregroundStyle(Hue.ink)
                .padding(.horizontal, ShareMetric.facePad)
                .padding(.bottom, look == nil ? ShareMetric.bareFoot : ShareMetric.facePad)
                .frame(width: box.width, alignment: .leading)
        }
        .frame(width: box.width, height: box.height)
        .background {
            ZStack {
                SearchBackdrop(colors: story.mark.backdrop)
                SearchFloor()
            }
        }
    }

    private var title: some View {
        Text(story.title)
            .font(.display(ShareMetric.title, relativeTo: .title3))
            .lineHeight(Font.cardTitleLine)
            .lineLimit(3)
            .minimumScaleFactor(0.7)
    }

    /// The photo, filling its box with its ends cut, a shade over its foot; a shimmer while it loads.
    @ViewBuilder private func fill(_ box: CGSize) -> some View {
        if let photo {
            Image(decorative: photo, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: box.width, height: box.height)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(ShareMetric.shade)], startPoint: .top, endPoint: .bottom)
                .frame(width: box.width, height: box.height * ShareMetric.shadeReach)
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

    /// A mark's logo or profile picture, from a cache that already holds it, else nil. A logo comes cut to its ink, so it
    /// fills the room it's given (Search's files leave up to a third of each side empty).
    static func cachedMark(_ mark: ShareMark) -> CGImage? {
        switch mark {
        case .logo(let logo, _): POILogoCache.shared.image(for: logo.url)?.inked.cgImage
        case .face(let url, _): FeedCardImageLoader.shared.largest(for: url)
        case .letter, .wordmark: nil
        }
    }

    /// A mark's picture, cached or fetched; nil when it has none or its fetch failed.
    static func markPicture(_ mark: ShareMark) async -> CGImage? {
        if let cached = cachedMark(mark) { return cached }
        guard let url = mark.url, let image = await picture(url) else { return nil }
        guard case .logo = mark, let box = image.inkBox else { return image }
        return image.cropping(to: box) ?? image
    }

    /// The story's picture: its photo, else the first of its next ones that loads. The story it comes back with is the
    /// card to show: with no photo when none loaded, so the card shows its mark's face and its shimmer ends (BP app
    /// break-it 10).
    static func firstPicture(_ story: ShareStory,
                             load: (URL) async -> CGImage? = ShareCard.picture) async -> (story: ShareStory, photo: CGImage?) {
        var story = story
        #if DEBUG
        // `-dead-photos`: every photo link dead, for a still of the card with none; its mark's logo still loads.
        if LaunchFlags.has(.deadPhotos) { while story.photo != nil { story = story.photoFailed } }
        #endif
        while let url = story.photo {
            if let image = await load(url) { return (story, image) }
            story = story.photoFailed
        }
        return (story, nil)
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
    /// The card once a photo of its didn't load: on its next, or its mark's face (`ShareCard.firstPicture`).
    @State private var fell: ShareStory?
    @State private var mark: CGImage?
    /// The mark's picture didn't load: its first letter.
    @State private var markFailed = false

    var body: some View {
        let story = fell ?? self.story
        let photo = loaded ?? story.photo.flatMap { FeedCardImageLoader.shared.largest(for: $0) }
        let markPicture = mark ?? (story.photo == nil ? ShareCard.cachedMark(story.mark) : nil)
        // No photo: a logo's own colour; anything else, charcoal.
        let colour = story.photo == nil ? story.mark.colour : photo.map { ShareCard.colour(of: $0, cancelled: cancelled) }
        ShareCard(story: markFailed ? story.lettered : story, look: .colour(colour), photo: photo, markPicture: markPicture)
            .task {
                var shown = story
                if shown.photo != nil, photo == nil {
                    let found = await ShareCard.firstPicture(shown)
                    guard !Task.isCancelled else { return }
                    shown = found.story
                    fell = found.story
                    loaded = found.photo
                }
                if shown.photo == nil, markPicture == nil, shown.mark.url != nil {
                    mark = await ShareCard.markPicture(shown.mark)
                    markFailed = mark == nil
                }
            }
    }
}

/// A share card's mark with no photo (framed-card 07): a logo cut to its ink, about two thirds of the face's width and
/// a third of its height at most, with Search's cast shadow; a profile picture or the first letter in a circle 43% of
/// its width; the BlockParty. name in ink. Plain views only, for `ImageRenderer`.
private struct ShareMarkPicture: View {
    let mark: ShareMark
    let picture: CGImage?
    let box: CGSize

    var body: some View {
        let circle = box.width * ShareMetric.markCircle
        switch mark {
        case .logo(let logo, _):
            if let picture {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: box.width * ShareMetric.markWidth, maxHeight: box.height * ShareMetric.markHeight)
                    .castShadow(logo.shadow, side: box.height * ShareMetric.markHeight)
            }
        case .face:
            if let picture {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: circle, height: circle)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(ShareMetric.markShadow), radius: ShareMetric.markShadowRadius,
                            y: ShareMetric.markShadowY)
            }
        case .letter(let name):
            Text(name.initial)
                .font(.displaySemi(circle * ShareMetric.letter))
                .foregroundStyle(Hue.ink)
                .frame(width: circle, height: circle)
                .background(Circle().fill(Hue.surface))
                .shadow(color: .black.opacity(ShareMetric.markShadow / 2), radius: ShareMetric.markShadowRadius,
                        y: ShareMetric.markShadowY)
        case .wordmark:
            BlockPartyWordmark(height: box.width * ShareMetric.markWidth / BlockPartyWordmark.aspect)
                .foregroundStyle(Hue.ink)
        }
    }
}

extension ShareMark {
    /// Its logo's Search backdrop; anything else, Search's neutral studio one.
    var backdrop: [Color] {
        if case .logo(let logo, _) = self { return logo.backdrop }
        return SearchLogo.backdrop(hue: Hue.searchStudioHue, chroma: false)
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

    /// The mark with no photo (framed-card 07, the mock's 104 x 64 logo and 64 pt circle on the 150 x 188 face): a logo
    /// at most this share of the face's width and height, a circle this share of its width, the letter 44% of the
    /// circle, 8 pt clear above it; the circle's soft shadow.
    static let markWidth: CGFloat = 0.67
    static let markHeight: CGFloat = 0.33
    static let markCircle: CGFloat = 0.43
    static let letter: CGFloat = 0.44
    static let markTop: CGFloat = 8
    static let markShadow: Double = 0.18
    static let markShadowRadius: CGFloat = 7
    static let markShadowY: CGFloat = 6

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
