//
//  ShareCard.swift
//  Block Party — the card a share shows and sends (BP app share-sheet 01).
//

import ImageIO
import SwiftUI

/// The share card, Luma's (Jesse, 2026-12-26: "copy lumas and their font", BP app framed-card 09,
/// `references/share-card-simpler/SPEC.md`): the picture near the card's edges, the title and one line under it in
/// Google Sans, on the picture's own colour. A photo or flyer keeps its shape (`ShareShape`). Plain views
/// only, so `ImageRenderer` draws exactly what the sheet shows.
struct ShareCard: View {
    let story: ShareStory
    let look: ShareLook
    /// The picture, decoded. Nil with a photo to come shimmers until it lands or fails (`firstPicture`); nil with none,
    /// the mark's picture.
    let photo: CGImage?
    /// With no photo, the mark's logo or profile picture, decoded; nil while it loads (its colour alone).
    var markPicture: CGImage? = nil
    /// The picture that's sent: square corners, so none shows a background (Jesse, 2026-12-02, framed-card 05), and our
    /// name in a row of its own at the foot.
    var sent = false

    /// The picture's room on the card.
    private var picture: CGSize { ShareShape.picture(aspect: story.photo == nil ? nil : ShareShape.aspect(of: photo)) }

    /// The card's own size, as one number a side. Left to add its parts up, SwiftUI could come out a hair over a pixel
    /// on a tall flyer, and the picture that's sent got a see-through last column (2026-12-27). The picture that's sent is
    /// never narrower than Messages shows whole (`ShareShape.sentNarrowest`).
    private var size: CGSize {
        func whole(_ side: CGFloat) -> CGFloat { (side * 3).rounded() / 3 }
        let height = whole(ShareMetric.pad + picture.height + (sent ? ShareMetric.sentWords : ShareMetric.words))
        let width = max(picture.width, ShareShape.narrowest) + ShareMetric.pad * 2
        return CGSize(width: whole(sent ? max(width, height * ShareShape.sentNarrowest) : width), height: height)
    }

    /// The card between its sides: the words' room, and a mark's; a photo or flyer keeps its shape in the middle.
    private var room: CGFloat { size.width - ShareMetric.pad * 2 }

    var body: some View {
        Group {
            if story.choices.isEmpty {
                VStack(spacing: 0) {
                    pictureView
                    if sent { VStack(spacing: 0) { words; name }.frame(height: ShareMetric.sentWords, alignment: .top) } else { words }
                }
                .padding([.top, .horizontal], ShareMetric.pad)
                .frame(width: size.width, height: size.height)
            } else {
                PollShareShape(sent: sent) {
                    PollShareFace(question: story.title, choices: story.choices, name: story.line)
                }
            }
        }
        .background(LinearGradient(colors: [Color(hex: look.top), Color(hex: look.foot)], startPoint: .top, endPoint: .bottom))
        .overlay { if !sent { edge } }
        .clipShape(RoundedRectangle(cornerRadius: sent ? 0 : Radius.shareCard, style: .continuous))
        // The card is a picture: its words grow only as far as its foot holds, and it's the same in dark mode as in light.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
    }

    /// The photo in its own shape; a shimmer while it loads; with none, the mark on its Search backdrop.
    private var pictureView: some View {
        ZStack {
            if story.photo == nil {
                SearchBackdrop(colors: story.mark.backdrop)
                SearchFloor()
                // The card reads as its title and line; the mark only repeats a name.
                ShareMarkPicture(mark: story.mark, picture: markPicture, side: picture.width).accessibilityHidden(true)
            } else if let photo {
                Image(decorative: photo, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                SkeletonBlock(cornerRadius: 0).shimmering()
            }
        }
        .frame(width: story.photo == nil ? room : picture.width, height: picture.height)
        .clipShape(RoundedRectangle(cornerRadius: Radius.shareFace, style: .continuous))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(story.title)
                .font(.shareTitle(ShareMetric.title))
                .tracking(ShareMetric.titleTracking * ShareMetric.title)
                .lineHeight(Font.titleLine(ShareMetric.titleLine))
                .lineLimit(2)
                .minimumScaleFactor(ShareMetric.titleShrink)
                .padding(.top, ShareMetric.wordsTop)
                .padding(.leading, ShareMetric.titleLead)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: ShareMetric.dayGap) {
                if let day = story.day {
                    Text(day).font(.shareTitle(ShareMetric.line)).layoutPriority(1)
                }
                Text(story.line)
                    .font(.shareLine(ShareMetric.line))
                    .opacity(ShareMetric.lineOpacity)
                    .truncationMode(.tail)
            }
            .tracking(ShareMetric.lineTracking * ShareMetric.line)
            .lineLimit(1)
            .padding(.leading, ShareMetric.lineLead)
            .padding(.bottom, ShareMetric.lineFoot)
        }
        .foregroundStyle(Hue.surface)
        .padding(.trailing, ShareMetric.wordsTrail)
        .frame(width: room, height: ShareMetric.words, alignment: .leading)
    }

    /// Our name on the picture that's sent, on its own row in the middle as Luma's, so the place keeps its line (Jesse,
    /// 2026-12-27).
    private var name: some View {
        BlockPartyWordmark(height: ShareMetric.name)
            .foregroundStyle(Hue.surface)
            .opacity(ShareMetric.nameOpacity)
    }

    /// A hairline of light round the card, brightest at its top left and bottom right.
    private var edge: some View {
        let bright = Hue.surface.opacity(ShareMetric.edgeBright), dim = Hue.surface.opacity(ShareMetric.edgeDim)
        return RoundedRectangle(cornerRadius: Radius.shareCard, style: .continuous)
            .strokeBorder(LinearGradient(stops: [.init(color: bright, location: 0), .init(color: dim, location: 0.35),
                                                 .init(color: dim, location: 0.65), .init(color: bright, location: 1)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: ShareMetric.edge)
            .allowsHitTesting(false)
    }

    /// The card's ground: its photo's own colour (grey once called off), else a colourful logo's.
    static func look(_ story: ShareStory, photo: CGImage?, cancelled: Bool) -> ShareLook {
        .colour(story.photo == nil ? story.mark.colour : photo.map { colour(of: $0, cancelled: cancelled) })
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

/// A held Town card, lifted into its share card (BP app framed-card 02), from the picture the card already shows, so it
/// lifts whole at once; else the picture loads here.
struct HoldShareCard: View {
    let story: ShareStory
    let cancelled: Bool
    @State private var loaded: CGImage?
    /// The card once a photo of its didn't load: on its next, or its mark's face (`ShareCard.firstPicture`).
    @State private var fell: ShareStory?
    @State private var mark: CGImage?
    /// The mark's picture didn't load: its initials circle.
    @State private var markFailed = false

    var body: some View {
        let story = fell ?? self.story
        let photo = loaded ?? story.photo.flatMap { FeedCardImageLoader.shared.largest(for: $0) }
        let markPicture = mark ?? (story.photo == nil ? ShareCard.cachedMark(story.mark) : nil)
        ShareCard(story: markFailed ? story.lettered : story,
                  look: ShareCard.look(story, photo: photo, cancelled: cancelled), photo: photo, markPicture: markPicture)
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

/// A share card's mark with no photo (framed-card 07): a logo cut to its ink, at most 62% of its square each way (the
/// framed-card 09 mock), with Search's cast shadow; a profile picture or the initials circle at 43% of its width;
/// the BlockParty. name in ink. Plain views only, for `ImageRenderer`.
private struct ShareMarkPicture: View {
    let mark: ShareMark
    let picture: CGImage?
    /// The square it stands in.
    let side: CGFloat

    var body: some View {
        let circle = side * ShareMetric.markCircle, logoSide = side * ShareMetric.markLogo
        switch mark {
        case .logo(let logo, _):
            if let picture {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: logoSide, maxHeight: logoSide)
                    .castShadow(logo.shadow, side: logoSide)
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
            InitialsCircle(name: name, size: circle)
                .shadow(color: .black.opacity(ShareMetric.markShadow / 2), radius: ShareMetric.markShadowRadius,
                        y: ShareMetric.markShadowY)
        case .wordmark:
            BlockPartyWordmark(height: logoSide / BlockPartyWordmark.aspect)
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

    /// The card's room in the sheet: Luma's 372 pt card stands in its middle, so the rows under it stay put.
    static let cardRoom: CGFloat = 385

    /// The card, Luma's (BP app `references/share-card-simpler/SPEC.md`): the picture 244 square and 9.7 in, the words'
    /// room under it, so the card is 263.3 x 372.3. Whole pixels at 3x, so the picture that's sent has clean edges.
    static let picture: CGFloat = 244
    static let pad: CGFloat = 29.0 / 3
    static let words: CGFloat = 356.0 / 3
    static let title: CGFloat = 21
    /// A title's lines, 25 pt apart, in em.
    static let titleLine: CGFloat = 25.0 / 21
    /// A long title draws smaller before it's cut (picked).
    static let titleShrink: CGFloat = 0.8
    static let wordsTop: CGFloat = 12
    static let titleLead: CGFloat = 7.4
    static let wordsTrail: CGFloat = 4
    static let line: CGFloat = 13.7
    static let lineLead: CGFloat = 7.3
    static let lineFoot: CGFloat = 17.6
    static let lineOpacity: Double = 0.72
    static let dayGap: CGFloat = 4.7
    /// Letters this much closer, in em: the title's, the line's.
    static let titleTracking: CGFloat = -0.01
    static let lineTracking: CGFloat = -0.02
    static let edge: CGFloat = 0.7
    static let edgeBright: Double = 0.5
    static let edgeDim: Double = 0.12
    /// Our name on the picture that's sent, in a row of its own under the line: as much under it as over it.
    static let name: CGFloat = 13
    /// The words' room with that row.
    static let sentWords: CGFloat = 449.0 / 3
    static let nameOpacity: Double = 0.8
    static let decodePixels = 900

    /// The mark with no photo: a logo at most this share of its square, a circle this share of its width; the
    /// circle's soft shadow.
    static let markLogo: CGFloat = 0.62
    static let markCircle: CGFloat = 0.43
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

/// The share card's shape, Luma's (BP app framed-card 09): a mark stands in a square. A photo or flyer shows
/// whole (Jesse, 2027-01-01, BP app event-photos 43), no wider than the square and no taller: a wide one makes the card
/// shorter, a tall one narrower, as far as its words have room.
nonisolated enum ShareShape {
    /// The least room the words need, a 9:16 picture's width; a taller picture stands in the middle of it.
    static let narrowest: CGFloat = (ShareMetric.picture * 9 / 16 * 3).rounded() / 3
    /// The narrowest picture we send, width over height. Messages cuts the ends off one narrower than about 0.765
    /// (Jesse's iPhone, 2026-12-28, BP app `references/news-link/SPEC.md`), and our name is at the foot.
    static let sentNarrowest: CGFloat = 4.0 / 5

    static func aspect(of image: CGImage?) -> CGFloat? {
        guard let image, image.height > 0 else { return nil }
        return CGFloat(image.width) / CGFloat(image.height)
    }

    /// The room for a picture this shape (width over height); nil, a mark's square.
    static func picture(aspect: CGFloat?) -> CGSize {
        let side = ShareMetric.picture
        guard let aspect, aspect > 0 else { return CGSize(width: side, height: side) }
        // To the pixel at 3x, as the card's measures.
        return CGSize(width: (side * min(1, aspect) * 3).rounded() / 3, height: (side / max(1, aspect) * 3).rounded() / 3)
    }
}
