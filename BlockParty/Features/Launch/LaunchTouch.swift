//
//  LaunchTouch.swift
//  Block Party — the two small touches as the Splash screen opens onto Town (Jesse, 2026-12-26: "very minor
//  antimations when opened", then "both"; BP app references/town-ready): the photos on screen settle inside their
//  cards, and the poster's chip, Attend and the hearts wake one after the other. Each stays where it is and none goes
//  past its full size. Nothing plays with Reduce Motion, or on a page opened later (`LaunchStage.awake`).
//
//  All of its values are guessed, seen by Jesse on the mock; change one only with them.
//

import SwiftUI

nonisolated enum LaunchTouch {
    /// Seconds after the hold ends, while the black still draws in.
    static let photoAfter = 0.10
    static let photoTakes = 0.70
    static let photoFrom: CGFloat = 1.06
    static let buttonAfter = 0.22
    static let buttonGap = 0.07
    static let buttonTakes = 0.30
    static let buttonFrom: CGFloat = 0.88

    /// Cubic ease-out, 1 - (1 - x)^3 as a curve: it slows into its end and never passes it.
    static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 1.0 / 3, y: 1), endControlPoint: UnitPoint(x: 2.0 / 3, y: 1))

    /// When the button in `place` (0 the chip, 1 Attend, 2 the heart) starts.
    static func starts(_ place: Int) -> Double { buttonAfter + Double(place) * buttonGap }
}

extension View {
    /// A Town card's photo, before the card clips it. Not every photo: it draws a tiny one a hair softer.
    func settlesAtLaunch() -> some View {
        launchTouch(from: LaunchTouch.photoFrom, after: LaunchTouch.photoAfter, takes: LaunchTouch.photoTakes)
    }

    /// A Town card's button, in its order: 0 the chip, 1 Attend, 2 the heart.
    func wakesAtLaunch(_ place: Int) -> some View {
        launchTouch(from: LaunchTouch.buttonFrom, after: LaunchTouch.starts(place), takes: LaunchTouch.buttonTakes)
    }

    private func launchTouch(from: CGFloat, after: Double, takes: Double) -> some View {
        let awake = LaunchStage.shared.awake
        return animation(awake ? .timingCurve(LaunchTouch.curve, duration: takes).delay(after) : nil) {
            $0.scaleEffect(awake ? 1 : from)
        }
    }
}
