//
//  LaunchMotion.swift
//  Block Party — the launch as numbers at a moment (Jesse, 2026-12-01: "match the robin hood
//  opening no animation just our BlockParty. Logo across the screen match robin hoods sizing";
//  BP app references/robinhood-opening). Every open is one still: the BlockParty. wordmark on the
//  yellow glass, 275 pt wide with its middle where Robinhood's feather's is, over Jesse's
//  signature. Nothing on it moves, and nothing under it either. It holds, then the yellow fades
//  into the app. The iPhone's launch picture is the same still, so the hand-off can't be seen.
//

import SwiftUI

nonisolated enum LaunchMotion {
    /// The wordmark's width (Jesse, 2026-12-01: "try 275", off the mock).
    static let nameWidth: CGFloat = 275
    /// The wordmark's middle, as a share of the way down the screen: Robinhood's feather's,
    /// measured on Jesse's screenshot (260 of 874 pt on an iPhone 16 Pro). The launch screen holds
    /// it as its 0.595 multiplier on the screen's middle: change one, change both.
    static let nameDown: CGFloat = 0.2975
    /// The still holds this long once the app draws: The Fork's measured word hold, the beat the
    /// launch has held its finished word since 2026-11-18.
    static let hold = 0.35
    /// Then the yellow fades on the mock's ease-out, cubic-bezier(0.23, 1, 0.32, 1), as Reduce
    /// Motion's did.
    static let yellowFade = 0.30
    static let easeOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))

    /// The wordmark's middle on a screen this size.
    static func nameCentre(in screen: CGSize) -> CGPoint {
        CGPoint(x: screen.width / 2, y: screen.height * nameDown)
    }

    /// Everything the screen draws at one moment.
    struct Frame: Equatable {
        /// How much of the yellow is left, 1 to 0.
        var yellow = 1.0
        var done = false

        /// A touch belongs to the launch until its yellow is mostly gone, then goes through to the
        /// app (Jesse, 2026-11-02).
        var takesTaps: Bool { yellow > 0.25 }
    }

    static func frame(at t: Double) -> Frame {
        let v = (t - hold) / yellowFade
        let yellow = v <= 0 ? 1 : v >= 1 ? 0 : 1 - easeOut.value(at: v)
        return Frame(yellow: yellow, done: yellow <= 0.001)
    }
}
