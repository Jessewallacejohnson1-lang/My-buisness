//
//  PicturePress.swift
//  Block Party — the Picture press (BP app docs/plans/framed-card, ticket 01; GLOSSARY).
//
//  A photo that opens something keeps its size under a finger while its picture grows in its frame, and everything
//  else on the screen dims, the bars included (Jesse, 2026-12-01: "i want everywhere but the card to dim", "grow 105. 20
//  percent dim"), through `Press.picture`: Search's tiles and photo cards, You's Agenda, the Event page's photo and
//  small map (framed-card 04; logos, crests, faces and no photo keep their squish). Not a list row with a small photo,
//  which takes the row's shade (Jesse, 2026-12-29). Not the Town cards:
//  they hold still under a finger, wherever they show (Jesse, 2026-12-08, BP app town-feed 86).
//

import SwiftUI

/// The dim comes in once the finger has stayed `FeedMotion.dimAfter`, and goes as soon as it lifts or moves.
private struct PicturePressHold: ViewModifier {
    let pressed: Bool
    let reduceMotion: Bool
    let corners: RectangleCornerRadii
    @State private var held = false

    func body(content: Content) -> some View {
        content
            .modifier(PicturePressSpotModifier(level: held ? 1 : 0, corners: corners))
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

/// The pressed card's frame, how far the dim around it has come in (0 to 1), and its corners, which the dim cuts out.
struct PicturePressSpot {
    let frame: Anchor<CGRect>
    let level: Double
    let corners: RectangleCornerRadii
}

/// Something over a picture without being it: a shape that dims whole, or a fade, whose dim comes in with it.
struct PicturePressOver {
    enum Look {
        case solid((CGRect) -> Path)
        /// A page's ground fading out over what's under it: how much of it shows at its top and at its bottom.
        case fade(top: Double, bottom: Double)
    }

    let frame: Anchor<CGRect>
    let look: Look
}

/// A bar at the screen's top, up through the clock.
struct TopBarShape: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY - 200, width: rect.width, height: rect.height + 200))
    }
}

/// The pressed card, and what sits over a picture without being it (the tab bar, a page's top and its round buttons, a
/// logo disc on a cover's foot): those dim with the rest of the screen even over the pressed card ("everything else dims", GLOSSARY).
struct PicturePressSpots {
    var spot: PicturePressSpot?
    var over: [PicturePressOver] = []
}

struct PicturePressKey: PreferenceKey {
    static var defaultValue: PicturePressSpots { PicturePressSpots() }
    static func reduce(value: inout PicturePressSpots, nextValue: () -> PicturePressSpots) {
        let next = nextValue()
        value.spot = value.spot ?? next.spot
        value.over += next.over
    }
}

/// Sends the card's frame up while its dim shows, the level animating, so the dim follows the card and fades out with
/// its picture.
private struct PicturePressSpotModifier: ViewModifier, Animatable {
    var level: Double
    let corners: RectangleCornerRadii

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func body(content: Content) -> some View {
        content.anchorPreference(key: PicturePressKey.self, value: .bounds) { frame in
            PicturePressSpots(spot: level > 0.001 ? PicturePressSpot(frame: frame, level: level, corners: corners) : nil)
        }
    }
}

extension View {
    /// A card with a picture under a finger: everything on the screen but it dims (`picturePressDim`, on the shell),
    /// the dim cut to the card's `corner`.
    func picturePress(_ pressed: Bool, reduceMotion: Bool, corner: CGFloat = Radius.card) -> some View {
        modifier(PicturePressHold(pressed: pressed, reduceMotion: reduceMotion, corners: .all(corner)))
    }

    /// The picture inside a `Press.picture` button: it grows in its frame while the button is down. Put it before the
    /// picture's clip, so it grows inside it.
    func pictureGrows() -> some View {
        modifier(PictureGrows())
    }

    /// The picture of a `Press.pictureInside` button: everything on the screen but it dims, cut to its own frame and
    /// `corner`. Put it after the picture's clip.
    func pictureSpot(corner: CGFloat) -> some View { pictureSpot(corners: .all(corner)) }

    /// A picture that fills one end of its card: only that end's corners are round.
    func pictureSpot(corners: RectangleCornerRadii) -> some View { modifier(PictureSpot(corners: corners)) }

    /// A thing that can sit over a pressed picture without being it, a round button or a bar: it dims whole with the
    /// rest of the screen, in its own shape. Put it inside a scale or an offset, so it goes where the thing is drawn.
    func dimsOverPicture<S: Shape>(in shape: S = Circle(), when on: Bool = true) -> some View {
        dimsOver(.solid { shape.path(in: $0) }, when: on)
    }

    /// The same for a ground that fades out over the page: the dim fades with it, so it leaves no line.
    func dimsOverPicture(fadingFrom top: Double, to bottom: Double, when on: Bool = true) -> some View {
        dimsOver(.fade(top: top, bottom: bottom), when: on)
    }

    private func dimsOver(_ look: PicturePressOver.Look, when on: Bool) -> some View {
        transformAnchorPreference(key: PicturePressKey.self, value: .bounds) { spots, frame in
            if on { spots.over.append(PicturePressOver(frame: frame, look: look)) }
        }
    }

    /// Dims everything here but the pressed card, the card's corners cut out: over the whole screen, its bars included,
    /// and over what sits on the card (`dimsOverPicture`). `overToasts`: on a tab or a pushed page, whose dim is under
    /// the shell's toasts, it tells them to dim too (`dimsWithPage`).
    func picturePressDim(overToasts: Bool = false) -> some View {
        overlayPreferenceValue(PicturePressKey.self) { spots in
            GeometryReader { proxy in
                if let spot = spots.spot {
                    PicturePressDim(spot: spot, over: spots.over, proxy: proxy)
                }
            }
            .onChange(of: spots.spot != nil) { _, held in if overToasts { PicturePressPage.shared.held = held } }
            .onDisappear { if overToasts { PicturePressPage.shared.held = false } }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// The dim itself: the whole screen less the pressed card, then what sits over the card, each in its own shape.
private struct PicturePressDim: View {
    let spot: PicturePressSpot
    let over: [PicturePressOver]
    let proxy: GeometryProxy

    var body: some View {
        let card = proxy[spot.frame]
        let dark = FeedMotion.pressDim * spot.level
        let solid = over.reduce(Path()) { all, thing in
            guard case .solid(let shape) = thing.look else { return all }
            let path = shape(proxy[thing.frame])
            return path.boundingRect.intersects(card) ? all.union(path) : all
        }
        let lit = Path(roundedRect: card, cornerRadii: spot.corners, style: .continuous).subtracting(solid)
        ZStack {
            Path(CGRect(origin: .zero, size: proxy.size).insetBy(dx: -50, dy: -50)).subtracting(lit)
                .fill(.black.opacity(dark))
            ForEach(over.indices, id: \.self) { index in
                if case .fade(let top, let bottom) = over[index].look, proxy[over[index].frame].intersects(card) {
                    let frame = proxy[over[index].frame]
                    lit.intersection(Path(frame))
                        .fill(LinearGradient(colors: [.black.opacity(dark * top), .black.opacity(dark * bottom)],
                                             startPoint: UnitPoint(x: 0.5, y: frame.minY / max(proxy.size.height, 1)),
                                             endPoint: UnitPoint(x: 0.5, y: frame.maxY / max(proxy.size.height, 1))))
                }
            }
        }
    }
}

/// A picture on a tab or a pushed page is held. The shell's toasts sit over both and their dims, so they dim themselves.
@Observable final class PicturePressPage {
    static let shared = PicturePressPage()
    var held = false
}

extension View {
    /// A toast of the shell's: it dims in its own shape with the Picture press under it.
    func dimsWithPage<S: Shape>(in shape: S) -> some View { modifier(DimsWithPage(shape: shape)) }
}

private struct DimsWithPage<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let held = PicturePressPage.shared.held
        content.overlay {
            shape.fill(.black.opacity(held ? FeedMotion.pressDim : 0))
                .animation(FeedMotion.pictureAnimation(down: held, reduceMotion: reduceMotion), value: held)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

extension RectangleCornerRadii {
    static func all(_ corner: CGFloat) -> Self {
        Self(topLeading: corner, bottomLeading: corner, bottomTrailing: corner, topTrailing: corner)
    }
}

extension EnvironmentValues {
    /// A `Press.picture` button is down: its picture grows (`pictureGrows`).
    @Entry var picturePressed = false
}

private struct PictureSpot: ViewModifier {
    let corners: RectangleCornerRadii
    @Environment(\.picturePressed) private var pressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.modifier(PicturePressHold(pressed: pressed, reduceMotion: reduceMotion, corners: corners))
    }
}

private struct PictureGrows: ViewModifier {
    @Environment(\.picturePressed) private var pressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(FeedMotion.pictureScale(isPressed: pressed, reduceMotion: reduceMotion))
            .animation(FeedMotion.pictureAnimation(down: pressed, reduceMotion: reduceMotion), value: pressed)
    }
}
