//
//  SwipeAway.swift
//  Block Party — leaving a screen with a swipe from the left edge where no navigation stack does it (BP app backlog
//  157; Jesse: "every single place in the app, you're allowed to just swipe out. Just like Instagram"). A stack's pages
//  have Apple's own (`SwipeBack`, RootView) and sheets swipe down. Here: a full-screen cover follows the finger over the
//  page it came from (`swipesAway`), and a flow of steps, which has no page behind, moves its step (`swipesBack`,
//  `followsSwipe`).
//

import SwiftUI
import UIKit

/// When a screen let go leaves. Pure, so a test reads it.
nonisolated enum SwipeAway {
    /// Where the finger would be this many seconds on decides, so a fling leaves early and a flick back stays.
    static let ahead: CGFloat = 0.2
    /// The page behind is dimmed this much as the swipe starts, clear as it ends.
    static let dim: CGFloat = 0.1
    /// The rest of the way off, in seconds.
    static let off: TimeInterval = 0.25

    /// `x` points out, moving at `speed` points a second (right is positive), on a screen `width` wide.
    static func leaves(x: CGFloat, speed: CGFloat, width: CGFloat) -> Bool {
        width > 0 && x + speed * ahead > width / 2
    }
}

// MARK: - The gesture

/// UIKit's own left-edge pan, on the root view of the cover (or the app) this sits in, so it gets every touch inside:
/// a stack's pages, Mapbox, the photo crop, the camera. Every other pan waits for it to say no, which it does at once
/// off the edge, as `SwipeBack`'s.
private struct EdgePan: UIViewControllerRepresentable {
    /// Asked as a finger sets off.
    let begins: () -> Bool
    /// Each step of the pan, with the view it is on.
    let moved: (UIScreenEdgePanGestureRecognizer, UIView) -> Void

    func makeUIViewController(context: Context) -> Probe { Probe() }

    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.begins = begins
        probe.moved = moved
        probe.attach()
    }

    static func dismantleUIViewController(_ probe: Probe, coordinator: ()) { probe.detach() }

    final class Probe: UIViewController, UIGestureRecognizerDelegate {
        var begins: () -> Bool = { false }
        var moved: (UIScreenEdgePanGestureRecognizer, UIView) -> Void = { _, _ in }
        private weak var top: UIViewController?

        private lazy var pan: UIScreenEdgePanGestureRecognizer = {
            let pan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(panned))
            pan.edges = .left
            pan.delegate = self
            return pan
        }()

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            attach()
        }

        /// The top controller can still be on its way in at the first update; this looks again as the screen appears.
        func attach() {
            var root: UIViewController = self
            while let parent = root.parent { root = parent }
            guard root !== self, root !== top, let view = root.viewIfLoaded else { return }
            detach()
            top = root
            view.addGestureRecognizer(pan)
        }

        func detach() {
            pan.view?.removeGestureRecognizer(pan)
            top = nil
        }

        @objc private func panned() {
            guard let view = pan.view else { return }
            moved(pan, view)
        }

        /// Not while the screen itself still comes or goes, nor with a second finger down: that is a pinch.
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let top, top.transitionCoordinator == nil, recognizer.numberOfTouches == 1 else { return false }
            return begins()
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && !(other is UIScreenEdgePanGestureRecognizer)
        }

        /// SwiftUI's own drags are no UIKit pan, so they don't wait: they and the swipe go together. Else the first to
        /// move stops the other, and Contacts' bubbles kept the edge to themselves.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            !(other is UIPanGestureRecognizer)
        }
    }
}

private extension UIPanGestureRecognizer {
    /// How far right the finger has come, in the window's space, as the screen moves under it.
    var out: CGFloat { max(0, translation(in: nil).x) }

    /// Let go now, the screen leaves.
    func leaves(_ view: UIView) -> Bool {
        SwipeAway.leaves(x: out, speed: velocity(in: nil).x, width: view.bounds.width)
    }
}

// MARK: - A full-screen cover

/// Moves the cover's own UIKit view, not a SwiftUI offset: nothing in the screen is drawn again as it moves, and its
/// safe area stays as it was.
private final class CoverSlide {
    /// On its way off: no second swipe.
    private(set) var leaving = false
    /// What had the keyboard as the swipe began, which takes it back if the screen stays.
    private weak var typing: UIView?
    private lazy var dim: UIView = {
        let dim = UIView()
        dim.backgroundColor = .black
        dim.isUserInteractionEnabled = false
        return dim
    }()

    func follow(_ pan: UIPanGestureRecognizer, screen: UIView, ask: (() -> Void)?, leave: @escaping () -> Void) {
        switch pan.state {
        case .began:
            typing = screen.typing
            typing?.resignFirstResponder()
            if let stage = screen.superview {
                dim.frame = stage.bounds
                stage.insertSubview(dim, belowSubview: screen)
            }
            move(screen, to: pan.out)
        case .changed:
            move(screen, to: pan.out)
        case .ended:
            guard pan.leaves(screen) else { return stay(screen) }
            guard let ask else { return go(screen, leave) }
            stay(screen)
            ask()
        case .cancelled:
            stay(screen)
        default:
            break
        }
    }

    private func move(_ screen: UIView, to x: CGFloat) {
        screen.transform = CGAffineTransform(translationX: x, y: 0)
        dim.alpha = SwipeAway.dim * (1 - min(x / max(screen.bounds.width, 1), 1))
    }

    /// `Motion.smooth`'s own curve, no bounce: past its place the screen would show what lies behind it.
    private func stay(_ screen: UIView) {
        UIView.animate(springDuration: 0.35, bounce: 0, options: [.allowUserInteraction]) {
            self.move(screen, to: 0)
        } completion: { _ in
            // Not when a finger has it again.
            if screen.transform.isIdentity { self.dim.removeFromSuperview() }
        }
        typing?.becomeFirstResponder()
        typing = nil
    }

    private func go(_ screen: UIView, _ leave: @escaping () -> Void) {
        leaving = true
        UIView.animate(withDuration: SwipeAway.off, delay: 0, options: [.curveEaseOut]) {
            self.move(screen, to: screen.bounds.width)
        } completion: { _ in
            self.dim.removeFromSuperview()
            // It has already gone: no slide of the cover's own on top.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still, leave)
        }
    }
}

private extension UIView {
    /// The field with the keyboard, in here.
    var typing: UIView? {
        if isFirstResponder { return self }
        for view in subviews {
            if let found = view.typing { return found }
        }
        return nil
    }
}

private struct SwipesAway: ViewModifier {
    let on: Bool
    let ask: (() -> Void)?
    let leave: () -> Void
    @State private var slide = CoverSlide()

    func body(content: Content) -> some View {
        content
            // The cover's own ground is clear, so the page behind shows as the screen moves off it: it brings its paper.
            .background { Hue.paper.ignoresSafeArea() }
            .background {
                EdgePan(begins: { on && !slide.leaving },
                        moved: { pan, screen in slide.follow(pan, screen: screen, ask: ask, leave: leave) })
                    .frame(width: 0, height: 0)
            }
            .presentationBackground(.clear)
    }
}

// MARK: - A step of a flow

/// The step under the finger. Let go past the line it goes on out to the right by the flow's transition, which reads
/// `on`, as the one before comes in.
@Observable
final class StepSwipe {
    /// A finger has the step.
    fileprivate(set) var on = false
    /// Moves the step on screen: each step holds its own place, so the one on its way out stays where the finger left it.
    @ObservationIgnored fileprivate var move: (CGFloat) -> Void = { _ in }
}

private struct FollowsSwipe: ViewModifier {
    let swipe: StepSwipe
    let when: Bool
    @State private var x: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: x)
            .onAppear(perform: take)
            .onChange(of: when) { take() }
    }

    private func take() { if when { swipe.move = { x = $0 } } }
}

private struct SwipesBack: ViewModifier {
    let swipe: StepSwipe
    let back: () -> (() -> Void)?
    /// What had the keyboard as the swipe began, which takes it back if the step stays: the keyboard goes as the
    /// swipe starts, as a cover's does, not after the step has slid out from over it (night run, 2026-12-30).
    @State private var typing = Typing()

    func body(content: Content) -> some View {
        content.background {
            EdgePan(begins: { back() != nil }, moved: follow).frame(width: 0, height: 0)
        }
    }

    private func follow(_ pan: UIScreenEdgePanGestureRecognizer, _ view: UIView) {
        switch pan.state {
        case .began:
            typing.view = view.typing
            typing.view?.resignFirstResponder()
            swipe.on = true
            swipe.move(pan.out)
        case .changed:
            swipe.move(pan.out)
        case .ended:
            if pan.leaves(view), let back = back() {
                typing.view = nil
                back()
            } else {
                stay()
            }
            swipe.on = false
        case .cancelled:
            stay()
            swipe.on = false
        default:
            break
        }
    }

    private func stay() {
        withAnimation(Motion.smooth) { swipe.move(0) }
        typing.view?.becomeFirstResponder()
        typing.view = nil
    }
}

/// Held across a swipe, not drawn.
private final class Typing {
    weak var view: UIView?
}

// MARK: - On a view

extension View {
    /// On what a `fullScreenCover` shows, outside its own stack: a swipe from the left edge slides it off to the right
    /// over the page it came from, then `leave` takes the cover down with no animation.
    /// - Parameters:
    ///   - when: whether this screen has the swipe at all. Fixed for its life.
    ///   - on: whether one may start now: not with a page pushed on its stack, whose own swipe goes back, nor mid-save.
    ///   - ask: set while there is something to lose: the screen springs back and this asks, as its X does.
    @ViewBuilder
    func swipesAway(when: Bool = true, on: Bool = true, ask: (() -> Void)? = nil,
                    _ leave: @escaping () -> Void) -> some View {
        if when { modifier(SwipesAway(on: on, ask: ask, leave: leave)) } else { self }
    }

    /// On a flow of steps: a swipe from the left edge does what its arrow does. `back` is nil where there is no swipe.
    func swipesBack(_ swipe: StepSwipe, _ back: @escaping () -> (() -> Void)?) -> some View {
        modifier(SwipesBack(swipe: swipe, back: back))
    }

    /// On the flow's step, inside its `.id`: it moves with the finger. A step with steps of its own takes turns with
    /// them: whichever `when` holds for moves (the phone number's code, BP app onboarding 82).
    func followsSwipe(_ swipe: StepSwipe, when: Bool = true) -> some View {
        modifier(FollowsSwipe(swipe: swipe, when: when))
    }
}
