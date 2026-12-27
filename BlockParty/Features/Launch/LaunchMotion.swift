//
//  LaunchMotion.swift
//  Block Party — the launch as numbers at a moment (Jesse, 2026-12-01: "match the robin hood
//  opening"; BP app references/robinhood-opening). Every open starts as one still, at Duolingo's sizing
//  (Jesse, 2026-12-24: "make a new splash screen cover reflecting this sizing same animation"; BP app
//  references/splash-centre, backlog 132): the yellow house on black, 165 pt wide as Duolingo's owl is, with its middle
//  where Duolingo's owl's is, over BlockParty. in white at the bottom, where Duolingo's word is. The iPhone's
//  launch picture is the same still, so the hand-off can't be seen.
//
//  It holds, then closes as Cash App's opening does (Jesse, 2026-12-02: "copy the cashapp opening ref
//  pretty closly"; BP app references/robinhood-opening/cashapp, measured frame by frame): the black
//  draws in to a circle around the house and carries it, still a house, down into the Post button,
//  shrinking to the button there as the app shows around it. Then three beats, 0.18 s apart, each with
//  a small overshoot (Jesse, 2026-12-19: "the house expands turns circle yellow the + comes in", "create
//  a rythm feel and that that + comes from a . in the middle"; the close mock, "yes perfect"): the house
//  swells into the yellow button, a dot pops in its middle, and the dot stretches into the +. With no
//  Post button to go to (signed out, on the Welcome; a page covering it) the house shoots out at you as
//  the black fades and the app settles from 105%, the 2026-11-14 launch's exactly (Jesse, 2026-12-02:
//  "the one that shoots at you"). With Reduce Motion the black only fades and nothing moves.
//
//  Values marked guessed have no Reference behind them; change one only with Jesse.
//

import SwiftUI

nonisolated struct LaunchMotion {
    // MARK: The still

    /// The house's middle, as a share of the way down the screen: Duolingo's owl's, measured on Jesse's
    /// screenshot (424.3 of 874 pt on an iPhone 16 Pro; BP app references/splash-centre/SPEC.md). The launch
    /// screen holds it as its 0.971 multiplier on the screen's middle: change one, change both.
    static let nameDown: CGFloat = 0.4855
    /// The house's ink in `LaunchHouseMiddle`'s 180 x 180 pt picture, in its middle: 165 pt wide, the owl's
    /// width (Jesse, 2026-12-24: "yes 165"), and the house's aspect tall, 161 (BP app
    /// references/splash-house/house.svg, 564:552; references/splash-centre/make_pictures.py).
    static let nameInk = CGSize(width: 165, height: 165 * HouseMark.aspect)
    /// BlockParty. at the bottom: `LaunchNameWhite`, 179 x 36 pt as Duolingo's word is wide, its bottom this far
    /// above the screen's, which puts its baseline on Duolingo's, 73 pt up. The launch screen holds the same number.
    static let nameLift: CGFloat = 65
    /// The still holds at least this long once the app draws: The Fork's measured word hold (Jesse,
    /// 2026-12-02: "Yes, I agree").
    static let hold = 0.35
    /// And no longer than this while Town loads under it (Jesse, 2026-12-26: "if needed we can legthen splash", yes to
    /// 2 s in all; BP app references/town-ready). Past it Town opens on what the phone kept.
    static let longestHold = 2.0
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
    /// The house rides the circle down from 161 pt tall to half the button's height, 30 (the close mock).
    private static let landedHouse: CGFloat = 0.5
    /// When the circle is at the Post button and the rest of the black gone.
    static let landsAt = hold + max(travel, shrink)

    // MARK: The three beats at the button (the close mock, Jesse: "yes perfect")

    /// One beat every 0.18 s from the landing, each easing out past its end and back (ease-out-back, 1.7).
    static let beat = 0.18
    private static let overshoot = 1.7
    /// Beat 1: the house grows to 1.5x as the yellow swells out from 12.6 pt to the button's 30, covering it.
    static let swell = 0.16
    private static let swellGrow: CGFloat = 0.5
    private static let swellFrom: CGFloat = 12.6
    /// Beat 2: a black dot pops in, in the middle, 4.2 pt across.
    static let dot = 0.07
    private static let dotSize: CGFloat = 4.2
    /// Beat 3: the dot stretches out into the button's own +.
    static let arms = 0.14
    /// The + is the button's: the launch ends and the button shows.
    static let endsAt = landsAt + 2 * beat + arms

    /// Ease-out-back: past 1 a little near the end, then settling on it.
    static func pop(_ x: Double) -> CGFloat {
        let x = min(1, max(0, x)) - 1, c = overshoot
        return CGFloat(1 + (c + 1) * x * x * x + c * x * x)
    }

    // MARK: The shoot-out: the 2026-11-14 launch's (iOS main 0463857, `LaunchMotion.worded`)

    /// The word shoots out to 6x on the fast spring, gone by 60% of the way, while the yellow and
    /// BlockParty. fade in 0.18 s and the app behind settles from 105%.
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
        /// How much of the black ground is left, 1 to 0 (named for the yellow it was till 2026-12-19).
        var yellow = 1.0
        /// The circle the yellow has drawn in to, once it closes; nil while it fills the screen.
        var disc: Disc?
        /// The middle of the house.
        var centre = CGPoint.zero
        /// The house's height, 161 in the still, half the button's at the landing, swelling 1.5x on the first beat.
        var height = LaunchMotion.nameInk.height
        /// The house shows; it goes once the yellow has swelled over it.
        var house = true
        /// The yellow button swelling out over the landed circle (beat 1).
        var yellowButton: Disc?
        /// The dot in the button's middle, across (beat 2); then the +'s line.
        var dot: CGFloat = 0
        /// The + stretching out of the dot, its full width (beat 3); 0 before.
        var plus: CGFloat = 0
        /// BlockParty. at the bottom, 1 to 0: it goes as the black draws in,
        /// so the circle is plain black, as Cash App's is plain green.
        var dressing = 1.0
        /// How far the word has shot out at you, 1 to 6.
        var zoom: CGFloat = 1
        /// The app behind: 105% under the yellow before a shoot-out, settling to full size.
        var backScale: CGFloat = 1
        /// The house: with the black as it fades, on its own as it comes forward, and
        /// whole as it closes.
        var markOpacity = 1.0
        /// The circle is at the Post button (one buzz).
        var landed = false
        var done = false

        /// A touch belongs to the launch until its yellow is mostly gone, then goes through to the
        /// app (Jesse, 2026-11-02).
        var takesTaps: Bool { yellow > 0.25 }
        /// The house's width at this height.
        var width: CGFloat { height / HouseMark.aspect }
        /// The black fades when it doesn't close; closing, the circle takes it away.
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
        f.height = Self.nameInk.height + (target.height * Self.landedHouse - Self.nameInk.height) * g
        // Guessed: gone by 15% of the way, about as the circle first shows at the corners.
        f.dressing = Double(max(0, 1 - g / 0.15))
        let land = max(Self.travel, Self.shrink)
        f.landed = e >= land
        // The beats, sized to the button on screen (60 pt, or smaller with the bar shrunk).
        let k = target.width / PostButtonMetric.size
        let swell = (e - land) / Self.swell
        if swell > 0 {
            f.height *= 1 + Self.swellGrow * CGFloat(min(1, swell))
            f.house = swell < 1
            f.yellowButton = Disc(centre: end, radius: k * (Self.swellFrom + (rest / k - Self.swellFrom) * Self.pop(swell)))
        }
        let dot = (e - land - Self.beat) / Self.dot, arms = (e - land - 2 * Self.beat) / Self.arms
        if arms > 0 {
            f.dot = k * PostButtonMetric.line
            f.plus = k * PostButtonMetric.glyph * Self.pop(arms)
        } else if dot > 0 {
            f.dot = k * Self.dotSize * Self.pop(dot)
        }
        f.done = e >= Self.endsAt - Self.hold
        return f
    }
}
