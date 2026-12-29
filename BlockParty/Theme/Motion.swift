//
//  Motion.swift
//  Block Party — the ONE motion vocabulary for the app's SwiftUI animations.
//
//  Named springs live here, so timing stays consistent and a feel tweak happens in
//  one place.
//
//  Match the token to the MASS of what's moving (emil-design-eng: physics-credible):
//  a small chip is `snappy`, a small card is `card`, a pick or bump is `select`, a
//  colour/opacity fade is `smooth`, and a big surface is `sheet` (heavier — it
//  shouldn't feel as loose as a small card). `bentoExpand` grows something in place.
//
//  `Press` below is how anything pressable answers the finger.
//
//  NOT here on purpose: Mapbox camera moves (ViewportAnimation) live in the map.
//

import SwiftUI

enum Motion {
    /// Default UI state changes, toggles, chips. ≈ .spring(duration:0.25, bounce:0.15).
    static let snappy: Animation = .spring(duration: 0.25, bounce: 0.15)

    /// A small card settling back (the hello pill after a drag, a like burst).
    static let card: Animation = .spring(response: 0.28, dampingFraction: 0.78)

    /// A pick or a bump: Daily's topic, You's day, a team's star.
    static let select: Animation = .spring(response: 0.32, dampingFraction: 0.72)

    /// Opacity / colour fades, non-bouncy moves (critically damped, no overshoot).
    static let smooth: Animation = .smooth(duration: 0.35)

    /// A big surface moving (the hello drop, the feed's hide and undo). Heavier than
    /// `card` on purpose — a full-width surface should read as more mass than a small card.
    static let sheet: Animation = .spring(response: 0.42, dampingFraction: 0.86)

    /// Something expanding/collapsing in place (the hello drop). Slower and calmer
    /// than `card`: it GROWS where it stands rather than arriving from somewhere, so
    /// it should settle rather than pop.
    static let bentoExpand: Animation = .spring(response: 0.44, dampingFraction: 0.82)

    /// Onboarding's out-quint, mock v8's `cubic-bezier(.22,1,.36,1)`: fast off the mark, settling long.
    static func outQuint(_ duration: Double) -> Animation {
        .timingCurve(0.22, 1, 0.36, 1, duration: duration)
    }
}

/// How a button answers the finger. Everything pressable is one of these four, unless it
/// draws something extra when pressed (Attend, •••, Next, the interest chips, Welcome's pills),
/// and those take these numbers too.
nonisolated enum Press: Equatable {
    /// Sinks while the finger is down, and springs back the way it went.
    case squish
    /// Fades while pressed: words alone, like Cancel.
    case dim
    /// A list row darkens a touch under the finger.
    case row
    /// The row's shade for a row inset from the screen's sides: round corners, a little past its words and picture,
    /// so it never reads as a box drawn tight round them. `white` on a dark page, where the ink's shade can't show; no
    /// `reach` where the row holds its own side room.
    case softRow(white: Bool = false, corner: CGFloat = Radius.button, reach: CGSize = Press.rowReach)
    /// The Picture press (GLOSSARY): the button keeps its size, its picture (`pictureGrows`) grows in its frame, and
    /// everything else on the screen dims, the dim cut to the button's `corner`.
    case picture(corner: CGFloat)
    /// The Picture press of a card with words under its picture: the dim leaves the picture alone lit, in its own
    /// shape (`pictureSpot`). Cut to the whole button, it left a square white box round the words (2026-12-29).
    case pictureInside

    /// A squish takes the same 5 pt off anything's width, so a big card and a small icon
    /// read alike, between these two: a Town card's and Attend's 97%, a 44 pt icon's 88%.
    static let widthLost: CGFloat = 5
    static let shallowest: CGFloat = 0.97
    static let deepest: CGFloat = 0.88
    static func depth(width: CGFloat) -> CGFloat {
        min(shallowest, max(deepest, 1 - widthLost / width))
    }

    /// In fast enough for a quick tap to show it, and back on the spring of Jesse's Search mockup.
    static let inSeconds: Double = 0.08
    static let backResponse: Double = 0.28
    static let backDamping: Double = 0.68

    static func animation(down: Bool, reduceMotion: Bool) -> Animation {
        if reduceMotion { return .easeOut(duration: FeedMotion.crossFade / 2) }
        return down ? .easeOut(duration: inSeconds)
                    : .spring(response: backResponse, dampingFraction: backDamping)
    }

    static let dimmed: Double = 0.45
    static let rowShade: Double = 0.05
    /// Guessed: the white that reads on a dark Event page as `rowShade` does on paper.
    static let rowShadeWhite: Double = 0.10
    static let rowReach = CGSize(width: 8, height: 6)
}

extension View {
    /// `down` from whatever knows the finger is down: a `ButtonStyle`, or a card's own touch tracker.
    func press(_ press: Press, down: Bool) -> some View {
        modifier(PressEffect(press: press, down: down))
    }
}

private struct PressEffect: ViewModifier {
    let press: Press
    let down: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// On a page on glass the ink's shade is lost in the dark: white there.
    @Environment(\.pageGlass) private var glass

    func body(content: Content) -> some View {
        switch press {
        case .squish:
            // Moves the sink alone: what the label does as the finger lifts (a Follow turning) keeps
            // its own timing, as Attend's words do.
            let sinks = down && !reduceMotion
            content.animation(Press.animation(down: down, reduceMotion: reduceMotion)) {
                $0.visualEffect { view, proxy in
                    view.scaleEffect(sinks ? Press.depth(width: proxy.size.width) : 1)
                }
                .opacity(FeedMotion.pressOpacity(isPressed: down, reduceMotion: reduceMotion))
            }
        case .dim:
            content.opacity(down ? Press.dimmed : 1)
        case .row:
            content.background(rowShade(white: false))
        case .softRow(let white, let corner, let reach):
            content.background {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(rowShade(white: white))
                    .padding(.horizontal, -reach.width)
                    .padding(.vertical, -reach.height)
            }
        case .picture(let corner):
            content
                .environment(\.picturePressed, down)
                .picturePress(down, reduceMotion: reduceMotion, corner: corner)
        case .pictureInside:
            content.environment(\.picturePressed, down)
        }
    }

    private func rowShade(white: Bool) -> Color {
        white || glass != nil ? .white.opacity(down ? Press.rowShadeWhite : 0) : Hue.ink.opacity(down ? Press.rowShade : 0)
    }
}

/// `.buttonStyle(.press(.squish))`. `haptic` ticks on touch-down, for the few that commit something.
struct PressStyle: ButtonStyle {
    let press: Press
    var haptic = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .press(press, down: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, down in if haptic && down { Haptics.light() } }
    }
}

/// Draws nothing itself: it says when the finger is down, for a card whose button is one part of it and whose press
/// moves the whole (`press(_:down:)` on the card).
struct PressReport: ButtonStyle {
    @Binding var down: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, isPressed in down = isPressed }
    }
}

extension ButtonStyle where Self == PressStyle {
    static func press(_ press: Press, haptic: Bool = false) -> PressStyle {
        PressStyle(press: press, haptic: haptic)
    }
}
