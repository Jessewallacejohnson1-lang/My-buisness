//
//  PicturePress.swift
//  Block Party — the Picture press (BP app docs/plans/framed-card, ticket 01; GLOSSARY).
//
//  A photo that opens something keeps its size under a finger while its picture grows in its frame, and everything
//  else on the screen dims, the bars included (Jesse, 2026-12-01: "i want everywhere but the card to dim", "grow 105. 20
//  percent dim"), through `Press.picture`: Search's tiles, photo cards and rows, You's Agenda and Groups, the Event
//  page's host and small map (framed-card 04; logos, crests, faces and no photo keep their squish). Not the Town cards:
//  they hold still under a finger, wherever they show (Jesse, 2026-12-08, BP app town-feed 86).
//

import SwiftUI

/// The dim comes in once the finger has stayed `FeedMotion.dimAfter`, and goes as soon as it lifts or moves.
private struct PicturePressHold: ViewModifier {
    let pressed: Bool
    let reduceMotion: Bool
    let corner: CGFloat
    @State private var held = false

    func body(content: Content) -> some View {
        content
            .modifier(PicturePressSpotModifier(level: held ? 1 : 0, corner: corner))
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
    let corner: CGFloat
}

/// The pressed card, and what sits over a picture without being it (a page's round buttons, a logo disc on a cover's
/// foot): those dim with the rest of the screen even over the pressed card ("everything else dims", GLOSSARY).
struct PicturePressSpots {
    var spot: PicturePressSpot?
    var over: [Anchor<CGRect>] = []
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
    let corner: CGFloat

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func body(content: Content) -> some View {
        content.anchorPreference(key: PicturePressKey.self, value: .bounds) { frame in
            PicturePressSpots(spot: level > 0.001 ? PicturePressSpot(frame: frame, level: level, corner: corner) : nil)
        }
    }
}

extension View {
    /// A card with a picture under a finger: everything on the screen but it dims (`picturePressDim`, on the shell),
    /// the dim cut to the card's `corner`.
    func picturePress(_ pressed: Bool, reduceMotion: Bool, corner: CGFloat = Radius.card) -> some View {
        modifier(PicturePressHold(pressed: pressed, reduceMotion: reduceMotion, corner: corner))
    }

    /// The picture inside a `Press.picture` button: it grows in its frame while the button is down. Put it before the
    /// picture's clip, so it grows inside it.
    func pictureGrows() -> some View {
        modifier(PictureGrows())
    }

    /// The picture of a `Press.pictureInside` button: everything on the screen but it dims, cut to its own frame and
    /// `corner`. Put it after the picture's clip.
    func pictureSpot(corner: CGFloat) -> some View {
        modifier(PictureSpot(corner: corner))
    }

    /// A round thing that can sit over a pressed picture without being it: it dims with the rest of the screen.
    func dimsOverPicture() -> some View {
        anchorPreference(key: PicturePressKey.self, value: .bounds) { PicturePressSpots(over: [$0]) }
    }

    /// Dims everything here but the pressed card, the card's corners cut out: over the whole screen, its bars included,
    /// and over the round things on the card (`dimsOverPicture`).
    func picturePressDim() -> some View {
        overlayPreferenceValue(PicturePressKey.self) { spots in
            GeometryReader { proxy in
                if let spot = spots.spot {
                    let card = proxy[spot.frame]
                    let hole = Path(roundedRect: card, cornerSize: CGSize(width: spot.corner, height: spot.corner),
                                    style: .continuous)
                    let dim = spots.over.map { proxy[$0] }.filter { $0.intersects(card) }.reduce(
                        Path(CGRect(origin: .zero, size: proxy.size).insetBy(dx: -50, dy: -50)).subtracting(hole)
                    ) { $0.union(Path(ellipseIn: $1)) }
                    dim.fill(.black.opacity(FeedMotion.pressDim * spot.level))
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension EnvironmentValues {
    /// A `Press.picture` button is down: its picture grows (`pictureGrows`).
    @Entry var picturePressed = false
}

private struct PictureSpot: ViewModifier {
    let corner: CGFloat
    @Environment(\.picturePressed) private var pressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.picturePress(pressed, reduceMotion: reduceMotion, corner: corner)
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
