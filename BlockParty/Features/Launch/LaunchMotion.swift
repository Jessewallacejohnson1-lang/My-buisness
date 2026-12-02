//
//  LaunchMotion.swift
//  Block Party — the launch as numbers at a moment (Jesse, 2026-12-01: "match the robin hood
//  opening no animation just our BlockParty. Logo across the screen match robin hoods sizing";
//  BP app references/robinhood-opening). Every open starts as one still: the BlockParty. wordmark
//  on the yellow glass, 275 pt wide with its middle where Robinhood's feather's is, over Jesse's
//  signature. The iPhone's launch picture is the same still, so the hand-off can't be seen.
//
//  It holds, then (Jesse, 2026-12-02: "it just clicks together mid-air and then drops down", BP app
//  references/robinhood-opening/drop-mock) the word hops, clicks together into Bp! at the top of
//  the old leap's curve, and drops into the tab bar's own Bp!, which dips as it lands; the yellow
//  opens as a circle from there. With no tab bar to land in (Welcome is up, a page covers it) or
//  with Reduce Motion, the yellow fades instead and nothing moves.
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
    /// The word's ink in `LaunchName`'s 305 x 90 pt picture, in its middle: 275 pt wide (Jesse,
    /// "try 275") and the wordmark's aspect tall (BP app references/robinhood-opening/make_still.py).
    static let nameInk = CGSize(width: 275, height: 275 / 4.8657)
    /// The still holds this long once the app draws: The Fork's measured word hold (Jesse,
    /// 2026-12-02: "Yes, I agree").
    static let hold = 0.35
    /// With nowhere to land, the yellow fades on the mock's ease-out, cubic-bezier(0.23, 1, 0.32, 1).
    static let yellowFade = 0.30
    static let easeOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))

    // MARK: The drop: the old leap's curve and landing (Jesse, 2026-11-02 to 11-08), new beats guessed

    /// The word crouches onto its foot, 10% short, as the old leap did.
    static let crouch = 0.07
    private static let crouchDip: CGFloat = 0.10
    /// Guessed: it hops to the curve's top in 0.10 s, slowing, stretching 5% at most.
    static let hop = 0.10
    private static let hopStretch: CGFloat = 0.05
    /// Guessed: there it clicks together into Bp! in 0.06 s, faster and faster, and Bp! takes the
    /// click with a 14% squash that rings out.
    static let click = 0.06
    private static let snap: CGFloat = 0.14
    private static let snapRing = Spring(response: 0.22, dampingRatio: 0.45)
    /// Guessed: Bp! falls the rest of the curve in 0.24 s, faster as it goes, leaning 12° and
    /// stretching 8% at most, shrinking to the tab's Bp!.
    static let drop = 0.24
    private static let lean = -12.0
    private static let fallStretch: CGFloat = 0.08
    /// The old leap's curve: its control point 190 pt above the start, 15% of the way across. Its
    /// top is about a fifth of the way along it.
    private static let rise: CGFloat = 190
    private static let apex: CGFloat = 0.2
    /// It lands with the old leap's rubber squash, the tab bar dipping 2.2 pt to catch it.
    private static let land = 0.30
    private static let wobble = Spring(response: 0.40, dampingRatio: 0.30)
    private static let bulge: CGFloat = 0.45
    static let landSettles = settleTime(land, spring: wobble, under: 0.01)
    private static let tabCatch = Spring(response: 0.30, dampingRatio: 0.45)
    private static let tabCatchDip = 2.2
    /// The circle opens in 0.36 s, slow then fast (Jesse, 2026-11-18, BP app references/launch-circle).
    static let holeTime = 0.36
    /// Bp!'s box, the Daily mark's canvas (viewBox 137 302 751 422): the tab bar's Bp! is 39.15 x 22.
    static let markAspect: CGFloat = 751.0 / 422.0
    /// When Bp! lands in the tab bar.
    static let landsAt = hold + crouch + hop + click + drop

    // MARK: Inputs

    /// How the still goes: dropping into the tab bar's Bp! (its frame on screen), or fading.
    enum Ending: Equatable {
        case tab(CGRect)
        case fade
    }

    var screen: CGSize
    var ending: Ending

    /// The wordmark's middle on a screen this size.
    static func nameCentre(in screen: CGSize) -> CGPoint {
        CGPoint(x: screen.width / 2, y: screen.height * nameDown)
    }

    /// The still word's foot: the middle of its ink's bottom, where it crouches and what moves.
    var stillFoot: CGPoint {
        let centre = Self.nameCentre(in: screen)
        return CGPoint(x: centre.x, y: centre.y + Self.nameInk.height / 2)
    }

    // MARK: Frames

    /// A round hole in the yellow.
    struct Hole: Equatable {
        var centre: CGPoint
        var radius: CGFloat
    }

    /// Everything the screen draws at one moment.
    struct Frame: Equatable {
        /// How much of the yellow is left, 1 to 0.
        var yellow = 1.0
        /// The circle in the yellow, once Bp! has landed.
        var hole: Hole?
        /// Where the word, then Bp!, stands: the middle of its bottom.
        var foot = CGPoint.zero
        /// Its ink's height, from the word's down to the tab's Bp!.
        var height = LaunchMotion.nameInk.height
        /// How far the word has clicked together, 0 (BlockParty.) to 1 (Bp!'s width).
        var squeeze: CGFloat = 0
        /// Bp! has taken over from the word.
        var bp = false
        var tilt = 0.0
        /// Its stretch and squash about its foot.
        var squash = CGSize(width: 1, height: 1)
        /// How far the tab bar has dipped catching Bp!, in points.
        var tabDip: CGFloat = 0
        /// Bp! is in the tab bar (one buzz).
        var landed = false
        var done = false

        /// A touch belongs to the launch until its yellow is mostly gone, then goes through to the
        /// app (Jesse, 2026-11-02).
        var takesTaps: Bool { yellow > 0.25 }
        /// The word's width: BlockParty.'s at this height, squeezing to Bp!'s.
        var width: CGFloat {
            let word = height * LaunchMotion.nameInk.width / LaunchMotion.nameInk.height
            return word + (height * LaunchMotion.markAspect - word) * squeeze
        }
        /// The yellow fades when there's no hole; a hole opens it.
        var yellowOpacity: Double { hole == nil ? yellow : yellow > 0.001 ? 1 : 0 }
        /// The word fades with the yellow; Bp! stays till the launch ends, over the tab's own.
        var markOpacity: Double { hole == nil ? yellow : 1 }
    }

    func frame(at t: Double) -> Frame {
        var f = Frame(foot: stillFoot)
        let e = t - Self.hold
        guard e > 0 else { return f }
        guard case .tab(let target) = ending else {
            let v = e / Self.yellowFade
            f.yellow = v >= 1 ? 0 : 1 - Self.easeOut.value(at: v)
            f.done = f.yellow <= 0.001
            return f
        }

        let start = stillFoot, end = CGPoint(x: target.midX, y: target.maxY)
        let control = CGPoint(x: start.x + (end.x - start.x) * 0.15, y: start.y - Self.rise)
        func along(_ u: CGFloat) -> CGPoint {
            let w = 1 - u
            return CGPoint(x: w * w * start.x + 2 * w * u * control.x + u * u * end.x,
                           y: w * w * start.y + 2 * w * u * control.y + u * u * end.y)
        }
        let hopAt = Self.crouch, clickAt = hopAt + Self.hop, dropAt = clickAt + Self.click, landAt = dropAt + Self.drop
        if e < hopAt {
            let q = CGFloat(sin(e / Self.crouch * .pi / 2))
            f.squash = CGSize(width: 1 + Self.crouchDip / 2 * q, height: 1 - Self.crouchDip * q)
        } else if e < clickAt {
            // The hop: up to the curve's top, slowing, letting go of the crouch.
            let a = (e - hopAt) / Self.hop
            f.foot = along(Self.apex * CGFloat(1 - pow(1 - a, 3)))
            let stretch = Self.hopStretch * CGFloat(sin(.pi * a))
            let crouched = Self.crouchDip * (1 - smooth(CGFloat(min(1, a / 0.4))))
            f.squash = CGSize(width: (1 + crouched / 2) / (1 + stretch), height: (1 - crouched) * (1 + stretch))
        } else if e < dropAt {
            // The click: at the top, the letters snap together, faster and faster.
            let c = CGFloat((e - clickAt) / Self.click)
            f.foot = along(Self.apex)
            f.squeeze = c * c * c
        } else if e < landAt {
            // Bp!, its click still ringing, falls the rest of the curve into the tab.
            let since = e - dropAt, d = CGFloat(since / Self.drop)
            f.foot = along(Self.apex + (1 - Self.apex) * d * d)
            f.height = Self.nameInk.height + (target.height - Self.nameInk.height) * smooth(d)
            f.squeeze = 1
            f.bp = true
            f.tilt = Self.lean * sin(.pi * Double(d))
            let ring = Self.snap * CGFloat(1 - Self.snapRing.value(target: 1.0, time: since))
            let stretch = Self.fallStretch * CGFloat(sin(.pi * Double(d)))
            f.squash = CGSize(width: (1 + ring) / (1 + stretch), height: (1 - ring) * (1 + stretch))
        } else {
            // Landed: the rubber squash, the tab bar's catch, and the circle opening from Bp!.
            let tau = e - landAt
            let d = CGFloat(Self.kick(tau, Self.land))
            f.tabDip = CGFloat(Self.kick(tau, Self.tabCatchDip, spring: Self.tabCatch))
            f.foot = CGPoint(x: end.x, y: end.y + f.tabDip)
            f.height = target.height
            f.squeeze = 1
            f.bp = true
            f.landed = true
            f.squash = CGSize(width: 1 + Self.bulge * d, height: 1 - d)
            let v = min(1, tau / Self.holeTime)
            let far = hypot(max(target.midX, screen.width - target.midX), max(target.midY, screen.height - target.midY))
            f.hole = Hole(centre: CGPoint(x: target.midX, y: target.midY), radius: far * CGFloat(v * v))
            f.yellow = 1 - v * v
            // Done once the squash has died down; what's left of the tab bar's dip eases out from
            // there (`LaunchStage.finish`).
            f.done = tau > max(Self.holeTime, Self.landSettles)
        }
        return f
    }

    // MARK: Springs

    /// A spring kicked once from rest, scaled so its first peak is `amp`: Bp!'s rubber landing,
    /// or the tab bar's catch.
    static func kick(_ tau: Double, _ amp: Double, spring: Spring = wobble) -> Double {
        guard tau > 0, amp != 0 else { return 0 }
        let w = 2 * .pi / spring.response, z = spring.dampingRatio, wd = w * (1 - z * z).squareRoot()
        let peak = atan(wd / (z * w)) / wd
        return amp * spring.value(target: 0.0, initialVelocity: 1.0, time: tau)
            / spring.value(target: 0.0, initialVelocity: 1.0, time: peak)
    }

    /// When a `kick` stays under `under` for good: its envelope, not its value, which passes
    /// through zero on every swing.
    static func settleTime(_ amp: Double, spring: Spring, under: Double) -> Double {
        let w = 2 * .pi / spring.response, z = spring.dampingRatio, wd = w * (1 - z * z).squareRoot()
        let peak = atan(wd / (z * w)) / wd
        let atPeak = exp(-z * w * peak) * sin(wd * peak)
        return max(0, log(amp / (atPeak * under)) / (z * w))
    }
}

nonisolated private func smooth(_ v: CGFloat) -> CGFloat { v * v * (3 - 2 * v) }
