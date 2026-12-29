//
//  TouchWatch.swift
//  Block Party — a finger resting on what can't be a button.
//

import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Says when a finger rests on a view that can't be a button (New post's photos, a pager): it never recognises, so the
/// pager's swipe and the tap go on as if it weren't there, and it lets go once either moves on.
struct TouchWatch: UIGestureRecognizerRepresentable {
    let down: (Bool) -> Void

    final class Recognizer: UIGestureRecognizer {
        var down: ((Bool) -> Void)?
        private var start = CGPoint.zero

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            start = location(in: nil)
            down?(true)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            let now = location(in: nil)
            if hypot(now.x - start.x, now.y - start.y) > 10 { state = .failed }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func reset() {
            super.reset()
            down?(false)
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let watch = Recognizer()
        watch.cancelsTouchesInView = false
        watch.delaysTouchesEnded = false
        return watch
    }

    func updateUIGestureRecognizer(_ watch: Recognizer, context: Context) { watch.down = down }
}
