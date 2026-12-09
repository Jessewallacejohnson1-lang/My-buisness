//
//  FeedMotion.swift
//  Block Party — the Town feed's motion vocabulary, and its Reduce Motion contract.
//
//  The feed stays quiet: a Town card holds still under a finger, wherever it shows, and only a hold
//  lifts it, into its share card (Jesse, 2026-12-08: "I want it to be stagnant", BP app town-feed 86).
//
//  Reduce Motion is not a dimmer here — it is a different animation. Every branch
//  below collapses to a CROSS-FADE: no spring, no scale, no offset, and every view in the
//  feed reads its numbers from here.
//
//  Never attach a whole-card LongPressGesture/DragGesture/.gesture(TapGesture) to
//  anything inside the feed's scroll views — it claims the touch on press-down and
//  out-competes the vertical pan. Press feedback is a ButtonStyle's `isPressed`.
//  A SwiftUI LongPressGesture on a card, even simultaneous, stopped the feed scrolling
//  (2026-09-25). The photo's `.gesture(PhotoDoubleTap …)`, a
//  UIKit double tap, is covered too: a UIKit tap fails as soon as the finger
//  moves, so it never competes with the scroll.
//

import SwiftUI

nonisolated enum FeedMotion {
    /// One duration for every reduced-motion cross-fade in the feed, so a skeleton,
    /// an error card and a press all hand over at the same speed.
    static let crossFade: Double = 0.20

    /// Reduce Motion swaps the press scale for a dip in opacity — the same
    /// information, carried by a fade.
    static func pressOpacity(isPressed: Bool, reduceMotion: Bool) -> Double {
        guard reduceMotion, isPressed else { return 1 }
        return 0.78
    }
}
