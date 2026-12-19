//
//  LaunchMotion.swift
//  Block Party — the launch as numbers at a moment (Jesse, 2026-12-01: "match the robin hood
//  opening no animation just our BlockParty. Logo across the screen match robin hoods sizing";
//  BP app references/robinhood-opening). Every open starts as one still: the BlockParty. wordmark
//  on the plain yellow, 275 pt wide with its middle where Robinhood's feather's is, over Jesse's
//  signature. The iPhone's launch picture is the same still, so the hand-off can't be seen.
//
//  It holds, then closes as Cash App's opening does (Jesse, 2026-12-02: "make it less bouncy copy
//  the cashapp opening ref pretty closly change the circle opening to copy it too"; BP app
//  references/robinhood-opening/cashapp, measured frame by frame): the yellow draws in to a circle
//  around the word, and the circle carries it down into the Post button, shrinking to the button
//  there as the app shows around it, as Cash App's stops at its $ (Jesse at five-tabs 17's
//  Check-in 1: "the splash screen yellow goes into and creates the plus sign on the bottom right";
//  the Bp! tab it ran into until then is gone). On the way the word clicks together into the
//  button's + (2026-12-02: "it just clicks together mid-air"). With no Post button to go to
//  (signed out, on the Welcome; a page covering it) the word shoots out at you as the yellow fades and the app settles
//  from 105%, the 2026-11-14 launch's exactly (Jesse, 2026-12-02: "the one that shoots at you",
//  "i only want it for when someones logged out"). With Reduce Motion the yellow only fades and
//  nothing moves.
//
//  Values marked guessed have no Reference behind them; change one only with Jesse.
//

import SwiftUI

nonisolated struct LaunchMotion {
    // MARK: The still

    /// The wordmark's middle, as a share of the way down the screen: Robinhood's feather's,
    /// measured on Jesse's screenshot (260 of 874 pt on an iPhone 16 Pro). The launch screen holds
    /// it as its 0.595 multiplier on the screen's middle: change one, change both.
    static let nameDown: CGFloat = 0.2975
    /// The word's ink in `LaunchWord`'s 305 x 90 pt picture, in its middle: 275 pt wide (Jesse,
    /// "try 275") and the wordmark's aspect tall (BP app references/robinhood-opening/make_still.py).
    static let nameInk = CGSize(width: 275, height: 275 / BlockPartyWordmark.aspect)
    /// The still holds this long once the app draws: The Fork's measured word hold (Jesse,
    /// 2026-12-02: "Yes, I agree").
    static let hold = 0.35
    /// With nowhere to go, the yellow fades on the mock's ease-out, cubic-bezier(0.23, 1, 0.32, 1).
    static let yellowFade = 0.30
    static let easeOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))

    // MARK: The close: Cash App's, fitted to its frames (BP app references/robinhood-opening/cashapp)

    /// The circle's middle travels from the word to the Post button's in 0.35 s on this curve, along a
    /// path whose control point sits 7% back across and 5% down the way (Cash App's: 3 pt off at most).
    static let travel = 0.35
    private static let travelCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.486, y: 0.778), endControlPoint: UnitPoint(x: 0.544, y: 1))
    private static let bend = CGPoint(x: -0.07, y: 0.05)
    /// The circle starts 3% past the screen's farthest corner and shrinks to the Post button in 0.356 s
    /// on this curve (Cash App's, which stops at its own button: 1 pt off at most).
    static let shrink = 0.356
    private static let shrinkCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.448, y: 0.168), endControlPoint: UnitPoint(x: 0.588, y: 1))
    private static let reach: CGFloat = 1.03
    /// Guessed: the word clicks together into the + 0.12 s in, in 0.06 s, faster and faster, about
    /// where Cash App's icon gives way to its $; it shrinks with the circle all the way.
    static let clickAt = 0.12
    static let click = 0.06
    /// When the circle is the Post button and the rest of the yellow gone.
    static let landsAt = hold + max(travel, shrink)

    // MARK: The shoot-out: the 2026-11-14 launch's (iOS main 0463857, `LaunchMotion.worded`)

    /// The word shoots out to 6x on the fast spring, gone by 60% of the way, while the yellow and
    /// the signature fade in 0.18 s and the app behind settles from 105%.
    private static let zoomTo: CGFloat = 6
    private static let fast = Spring(response: 0.26, dampingRatio: 0.95)
    private static let shootFade = 0.18
    private static let backFrom: CGFloat = 1.05

    // MARK: The Welcome's slide (BP app onboarding 64, references/opening-slide)

    /// With the Welcome under it, the still stays whole while the Welcome slides up over it in this long, on
    /// `slideCurve`: Ellie's opening, which covers the screen in about 0.25 s and then settles (measured on Jesse's
    /// recording, 2026-12-11), drawn as the mock Jesse approved.
    static let welcomeSlide = 0.5
    static let slideCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.16, y: 1), endControlPoint: UnitPoint(x: 0.3, y: 1))

    // MARK: Inputs

    /// How the still goes: closing into the Post button (its frame on screen), coming forward
    /// with no button to go to, staying put while the Welcome slides up over it, or, with Reduce Motion, fading.
    enum Ending: Equatable {
        case button(CGRect)
        case zoom
        case under
        case fade
    }

    var screen: CGSize
    var ending: Ending

    /// The wordmark's middle on a screen this size.
    static func nameCentre(in screen: CGSize) -> CGPoint {
        CGPoint(x: screen.width / 2, y: screen.height * nameDown)
    }

    // MARK: Frames

    /// The yellow, drawn in to a circle.
    struct Disc: Equatable {
        var centre: CGPoint
        var radius: CGFloat
    }

    /// Everything the screen draws at one moment.
    struct Frame: Equatable {
        /// How much of the yellow is left, 1 to 0.
        var yellow = 1.0
        /// The circle the yellow has drawn in to, once it closes; nil while it fills the screen.
        var disc: Disc?
        /// The middle of the word, then the +.
        var centre = CGPoint.zero
        /// Its ink's height, from the word's down to the button's +.
        var height = LaunchMotion.nameInk.height
        /// How far the word has clicked together, 0 (BlockParty.) to 1 (the +'s width).
        var squeeze: CGFloat = 0
        /// The + has taken over from the word.
        var plus = false
        /// Jesse's signature, 1 to 0: it goes as the yellow draws in,
        /// so the circle is plain yellow, as Cash App's is plain green.
        var dressing = 1.0
        /// How far the word has shot out at you, 1 to 6.
        var zoom: CGFloat = 1
        /// The app behind: 105% under the yellow before a shoot-out, settling to full size.
        var backScale: CGFloat = 1
        /// The word, then the +: with the yellow as it fades, on its own as it comes forward, and
        /// whole as it closes, till the launch ends on the button's own.
        var markOpacity = 1.0
        /// The circle is the Post button (one buzz).
        var landed = false
        var done = false

        /// A touch belongs to the launch until its yellow is mostly gone, then goes through to the
        /// app (Jesse, 2026-11-02).
        var takesTaps: Bool { yellow > 0.25 }
        /// The word's width: BlockParty.'s at this height, squeezing to the +'s, as wide as it is tall.
        var width: CGFloat {
            let word = height * LaunchMotion.nameInk.width / LaunchMotion.nameInk.height
            return word + (height - word) * squeeze
        }
        /// The yellow fades when it doesn't close; closing, the circle takes it away.
        var yellowOpacity: Double { disc == nil ? yellow : 1 }
    }

    func frame(at t: Double) -> Frame {
        let start = Self.nameCentre(in: screen)
        var f = Frame(centre: start)
        if ending == .zoom { f.backScale = Self.backFrom }
        let e = t - Self.hold
        guard e > 0 else { return f }
        if ending == .under {
            f.done = e >= Self.welcomeSlide
            return f
        }
        guard case .button(let target) = ending else {
            let v = e / (ending == .zoom ? Self.shootFade : Self.yellowFade)
            f.yellow = v >= 1 ? 0 : 1 - Self.easeOut.value(at: v)
            f.markOpacity = f.yellow
            if ending == .zoom {
                let p = max(0, Self.fast.value(target: 1.0, time: e))
                f.zoom = 1 + (Self.zoomTo - 1) * CGFloat(p)
                f.markOpacity = 1 - min(1, max(0, (p - 0.1) / 0.5))
                f.backScale = 1 + (Self.backFrom - 1) * (1 - CGFloat(min(1, p)))
            }
            f.done = f.yellow <= 0.001
            return f
        }

        let end = CGPoint(x: target.midX, y: target.midY)
        let control = CGPoint(x: start.x + (end.x - start.x) * Self.bend.x, y: start.y + (end.y - start.y) * Self.bend.y)
        let s = CGFloat(Self.travelCurve.value(at: min(1, e / Self.travel))), w = 1 - s
        f.centre = CGPoint(x: w * w * start.x + 2 * w * s * control.x + s * s * end.x,
                           y: w * w * start.y + 2 * w * s * control.y + s * s * end.y)
        let g = CGFloat(Self.shrinkCurve.value(at: min(1, e / Self.shrink)))
        let full = Self.reach * hypot(max(start.x, screen.width - start.x), max(start.y, screen.height - start.y))
        // It stops at the button, as Cash App's does at its $: the button's size, compact or not, is the frame's.
        let rest = target.width / 2
        let radius = rest + (full - rest) * (1 - g)
        f.disc = Disc(centre: f.centre, radius: radius)
        f.yellow = Double(radius * radius / (full * full))
        let plus = target.height * PostButtonMetric.glyph / PostButtonMetric.size
        f.height = Self.nameInk.height + (plus - Self.nameInk.height) * g
        // Guessed: gone by 15% of the way, about as the circle first shows at the corners.
        f.dressing = Double(max(0, 1 - g / 0.15))
        let c = CGFloat(min(1, max(0, (e - Self.clickAt) / Self.click)))
        f.squeeze = c * c * c
        f.plus = c >= 1
        f.landed = e >= max(Self.travel, Self.shrink)
        f.done = f.landed
        return f
    }
}
