//
//  FramedCard.swift
//  Block Party — the Framed card and the Picture press (BP app docs/plans/framed-card, ticket 01; GLOSSARY).
//
//  A Town card with no photo of its own fills a whole square card, as Spotify sets an audiobook's cover: its host's
//  logo large on a pale tint of the logo's own colour (the share card's second look), else BP yellow with its title
//  as large as fits, never breaking a word. It replaced the short white card. A flyer keeps its own blur
//  (`FeedEventCard`). Jesse at Check-in 1, 2026-12-01: "if no image is availbe like the american legion dont waste
//  space and make it a full card size", then "grow 105. 20 percent dim keep back blur for today".
//
//  The Picture press: the card keeps its size while its picture grows in its frame, and everything else on the
//  screen dims, the bars included (Jesse: "i want everywhere but the card to dim"). Buttons on it keep their squish.
//

import SwiftUI
import UIKit

/// A Framed card with no flyer: the logo on its pale tint, else the yellow with the title. `words` sit at its foot as on
/// a photo card (the title among them over a logo; the yellow sets its own, large).
struct FramedFace<Words: View>: View {
    /// The logo it shows, its backdrop hue with it; nil, the yellow card.
    let logo: PlacePicture?
    let title: String
    /// Whose it is: its first letter stands in for a logo still loading or that won't load.
    let name: String
    /// The Picture press's grow, 1 at rest.
    var grow: CGFloat = 1
    @ViewBuilder let words: Words

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let logo {
                    FramedLogo(url: logo.url, name: name, grow: grow)
                        .padding(.top, FramedMetric.logoTop)
                } else {
                    FramedTitle(title: title, grow: grow)
                        .padding([.top, .leading], FramedMetric.titleInset)
                        .padding(.trailing, FramedMetric.titleRight)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            words
        }
        .aspectRatio(1, contentMode: .fit)
        .background {
            if let logo {
                ShareBackdrop(look: .pale(degrees: logo.hue))
            } else {
                Hue.brandDisc
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// The Check-in 1 mock's measures (BP app `references/framed-card/mock.tpl.html`).
enum FramedMetric {
    /// The logo's box: 58% of the card across, at most 170 pt tall, 28 pt down.
    static let logoWidth: CGFloat = 0.58
    static let logoHeight: CGFloat = 170
    static let logoTop: CGFloat = 28
    /// The yellow's title, in from the top and the left, and clear of the host's mark on the right.
    static let titleInset: CGFloat = 18
    static let titleRight: CGFloat = 56
    /// The first letter in place of a logo: PICKED, the white card's 56 pt mark and 22 pt letter at about 2.1 times.
    static let letter: CGFloat = 120
    static let letterFont: CGFloat = 48
}

/// The host's logo large, its empty border trimmed (`LogoFit`), fading in once it's read; until then, and if it can't be
/// read, its first letter on the light fill, as the white card showed it.
private struct FramedLogo: View {
    let url: URL
    let name: String
    let grow: CGFloat

    @ObservedObject private var logos = POILogoCache.shared

    var body: some View {
        let town = url == Town.logoURL
        let image = town ? nil : logos.image(for: url)
        GeometryReader { proxy in
            Group {
                if town {
                    Image(Town.logo).resizable().interpolation(.high).scaledToFit()
                } else if let image {
                    Image(uiImage: LogoFit.of(image, url: url).image).resizable().interpolation(.high).scaledToFit()
                        .transition(.opacity)
                } else {
                    Avatar(nil, size: FramedMetric.letter, blank: .initial(name, font: FramedMetric.letterFont))
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: proxy.size.width * FramedMetric.logoWidth,
                   maxHeight: min(FramedMetric.logoHeight, proxy.size.height))
            .scaleEffect(grow)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .animation(Motion.smooth, value: image != nil)
        .accessibilityHidden(true)
        .task(id: url) { if !town { logos.prefetch([url]) } }
    }
}

/// The yellow card's title, as large as its room allows (`FramedTitleFit`), growing from its top left on a press.
private struct FramedTitle: View {
    let title: String
    let grow: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let size = FramedTitleFit.size(title, in: proxy.size)
            Text(title)
                .font(.eventDisplay(size))
                .lineSpacing(FramedTitleFit.lineSpacing(size))
                .foregroundStyle(Hue.onBrandDisc)
                // Past the default text size the face grows past what was measured: shrink rather than cut.
                .minimumScaleFactor(0.5)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .scaleEffect(grow, anchor: .topLeading)
        }
    }
}

/// The yellow card's title size: the largest from 58 pt down at which no word is wider than the room and its lines fit
/// the room's height, set solid (the mock's 58 on 58). A word never breaks ("Luminar y" on the first mock).
enum FramedTitleFit {
    static let largest: CGFloat = 58
    static let smallest: CGFloat = 12

    static func size(_ title: String, in room: CGSize) -> CGFloat {
        var size = largest
        while size > smallest, !fits(title, size: size, in: room) { size -= 1 }
        return size
    }

    static func fits(_ title: String, size: CGFloat, in room: CGSize) -> Bool {
        guard room.width > 0, room.height > 0, let font = UIFont(name: Face.eventHeadline, size: size) else { return true }
        let ink: [NSAttributedString.Key: Any] = [.font: font]
        let words = title.split(whereSeparator: \.isWhitespace)
        guard words.allSatisfy({ (String($0) as NSString).size(withAttributes: ink).width <= room.width }) else { return false }
        let box = (title as NSString).boundingRect(with: CGSize(width: room.width, height: .greatestFiniteMagnitude),
                                                    options: .usesLineFragmentOrigin, attributes: ink, context: nil)
        let lines = max(1, (box.height / font.lineHeight).rounded())
        return font.lineHeight + (lines - 1) * size <= room.height
    }

    /// Between lines, so each sits `size` under the last.
    static func lineSpacing(_ size: CGFloat) -> CGFloat {
        guard let font = UIFont(name: Face.eventHeadline, size: size) else { return 0 }
        return size - font.lineHeight
    }
}

extension FeedCardItem {
    /// The Framed card's logo: its place's, else its host's; nil, the yellow card.
    var framedLogo: PlacePicture? {
        if case .placeLogo(let picture) = image { return picture }
        return hostPicture?.kind == .logo ? hostPicture : nil
    }
}

// MARK: - The Picture press

/// The dim comes in once the finger has stayed `FeedMotion.dimAfter`, and goes as soon as it lifts or moves.
private struct PicturePressHold: ViewModifier {
    let pressed: Bool
    let reduceMotion: Bool
    @State private var held = false

    func body(content: Content) -> some View {
        content
            .modifier(PicturePressSpotModifier(level: held ? 1 : 0))
            .animation(FeedMotion.pictureAnimation(down: held, reduceMotion: reduceMotion), value: held)
            .task(id: pressed) {
                guard pressed else { held = false; return }
                try? await Task.sleep(for: FeedMotion.dimAfter)
                if !Task.isCancelled { held = true }
            }
    }
}

extension FeedMotion {
    /// The picture's size in its frame under a finger (Jesse: "grow 105").
    static let pictureGrow: CGFloat = 1.05
    /// How much darker everything else on the screen goes ("20 percent dim").
    static let pressDim: Double = 0.20
    /// How long a finger stays still on a card before the rest of the screen dims, so a scroll that starts on a card
    /// never flashes the whole screen and its bars (taste.md: bars never flicker). PICKED; the picture grows at once.
    static let dimAfter: Duration = .milliseconds(100)

    /// 1 under Reduce Motion: the dim alone says it, a fade.
    static func pictureScale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? pictureGrow : 1
    }

    /// In over the squish's 80 ms, back on the mock's ease with no overshoot: a picture that shrank past its frame
    /// would show the frame's edge.
    static func pictureAnimation(down: Bool, reduceMotion: Bool) -> Animation {
        if reduceMotion { return .easeOut(duration: crossFade / 2) }
        return down ? .easeOut(duration: Press.inSeconds) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.32)
    }
}

/// The pressed card's frame, and how far the dim around it has come in (0 to 1).
struct PicturePressSpot {
    let frame: Anchor<CGRect>
    let level: Double
}

struct PicturePressKey: PreferenceKey {
    static var defaultValue: PicturePressSpot? { nil }
    static func reduce(value: inout PicturePressSpot?, nextValue: () -> PicturePressSpot?) {
        value = value ?? nextValue()
    }
}

/// Sends the card's frame up while its dim shows, the level animating, so the dim follows the card and fades out with
/// its picture.
private struct PicturePressSpotModifier: ViewModifier, Animatable {
    var level: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func body(content: Content) -> some View {
        content.anchorPreference(key: PicturePressKey.self, value: .bounds) { frame in
            level > 0.001 ? PicturePressSpot(frame: frame, level: level) : nil
        }
    }
}

extension View {
    /// A card with a picture under a finger: everything on the screen but it dims (`picturePressDim`, on the shell).
    func picturePress(_ pressed: Bool, reduceMotion: Bool) -> some View {
        modifier(PicturePressHold(pressed: pressed, reduceMotion: reduceMotion))
    }

    /// Dims everything here but the pressed card, the card's corners cut out: over the whole screen, its bars included.
    func picturePressDim() -> some View {
        overlayPreferenceValue(PicturePressKey.self) { spot in
            GeometryReader { proxy in
                if let spot {
                    let corner = CGSize(width: Radius.card, height: Radius.card)
                    Path { path in
                        path.addRect(CGRect(origin: .zero, size: proxy.size).insetBy(dx: -50, dy: -50))
                        path.addRoundedRect(in: proxy[spot.frame], cornerSize: corner, style: .continuous)
                    }
                    .fill(.black.opacity(FeedMotion.pressDim * spot.level), style: FillStyle(eoFill: true))
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
