//
//  PostButton.swift
//  Block Party — the Post button (GLOSSARY): a BP yellow round button with a black + beside the tab bar, on Town,
//  that opens New post the way Cash App's $ opens its keypad: its circle grows over the screen,
//  turning white, and New post fades in; closing runs it back into the button (BP app backlog 45, Jesse's recording
//  references/post-button/cash-openup.mp4, mock references/post-button/mock.src.html).
//

import SwiftUI

/// The Post button's numbers. Sizes from Cash App's screenshot and Nextdoor's (references/post-button); times MEASURED
/// at 60 fps on Jesse's Cash App recording; curves fitted to it on the mock Jesse said yes to (2026-12-10).
nonisolated enum PostButtonMetric {
    /// 60 pt across, the tab bar's own height, on its bottom line: Cash App's 62 pt $ beside its 61 pt pill.
    static let size: CGFloat = TabBarMetric.height
    /// Between the tab bar and the button: Nextdoor's ~9 pt, 10 on the mock.
    static let gap: CGFloat = 10
    /// What the tab bar leaves on its right while the button shows: 360 pt narrows to 290 on a 402 pt phone.
    static let room: CGFloat = size + gap
    /// The +: the mock's 16-of-24 arms in a 26 pt box with round ends, 2.8 pt thick.
    static let glyph: CGFloat = 20
    static let line: CGFloat = 2.8
    /// Cash App's press grows the button to 1.1 in 80 ms (MEASURED), not a squish.
    static let pressedScale: CGFloat = 1.1
    static let press = Animation.easeOut(duration: 0.08)
    /// Leaving a tab it isn't on: shrinks to nothing and fades in 0.2 s (Jesse's Q12 "yes").
    static let leave = Animation.easeIn(duration: 0.2)
    /// The tab bar's width giving and taking the button's room, with the mock's small bounce (Jesse: "agree").
    static let widen = Animation.spring(duration: 0.42, bounce: 0.25)

    // Cash App's open, MEASURED at 60 fps: the circle covers the screen in ~190 ms, holds ~150 ms, then the page
    // fades in over ~200 ms. Its growth is 40%, 67% and 84% of the way at each quarter of its time.
    static let grow = Animation.timingCurve(0.45, 0.85, 0.8, 0.8, duration: 0.19)
    /// Yellow to the page's white as it grows, yellow most of the way (mock pick B; Jesse: "yes agree").
    static let whiten = Animation.timingCurve(0.6, 0, 0.8, 0.6, duration: 0.19)
    static let pageIn: Duration = .milliseconds(340)
    static let fadeIn = Animation.easeOut(duration: 0.2)
    // The close: the page fades out in ~130 ms, the circle shrinks back near-evenly in ~150 ms, the glyph 60 ms after.
    static let fadeOut = Animation.easeIn(duration: 0.13)
    static let shrink = Animation.timingCurve(0.25, 0.3, 0.7, 0.9, duration: 0.15)
    static let yellowAgain = Animation.timingCurve(0.2, 0.4, 0.4, 1, duration: 0.15)
    static let glyphBack: Duration = .milliseconds(60)
    /// The shrink's 150 ms and the ~80 ms it starts late after New post goes (MEASURED, eyes pass).
    static let landed: Duration = .milliseconds(230)

    /// The button's centre on a screen this size: on the tab bar's bottom line, `TabBarMetric.margin` in from the
    /// right and up from the physical bottom edge.
    static func centre(in screen: CGSize) -> CGPoint {
        CGPoint(x: screen.width - TabBarMetric.margin - size / 2, y: screen.height - TabBarMetric.margin - size / 2)
    }

    /// How large the circle must grow to cover the screen from that centre: to its farthest corner.
    static func cover(from centre: CGPoint, in screen: CGSize) -> CGFloat {
        let dx = max(centre.x, screen.width - centre.x), dy = max(centre.y, screen.height - centre.y)
        return (dx * dx + dy * dy).squareRoot() + 2
    }
}

/// Where the Post button's open stands. The shell owns one; the button, the circle and New post read it.
@Observable final class PostReveal {
    /// The circle is on screen (grown or growing, shrinking back).
    var drawn = false
    /// It covers the screen (else it sits the button's size behind it).
    var grown = false
    /// It has turned white.
    var white = false
    /// New post is presented over it (with no animation of its own) and shown.
    var presented = false
    var shown = false
    /// The + is off the button while its circle is away.
    var blank = false
    /// Each open and close counts, so a late step of one that was overtaken does nothing.
    private var turn = 0

    func open(reduceMotion: Bool) {
        turn += 1
        let mine = turn
        blank = true
        drawn = true
        if reduceMotion {
            grown = true
            white = true
            Self.instantly { presented = true }
            withAnimation(.easeOut(duration: 0.15)) { shown = true }
            return
        }
        withAnimation(PostButtonMetric.whiten) { white = true }
        // Each step waits for the one before it to land, not for a clock: on a busy phone a sleep ran ahead of the
        // animation it waited on, and the circle went before it had shrunk (eyes pass, 2026-12-10).
        withAnimation(PostButtonMetric.grow) { grown = true } completion: { [self] in
            guard mine == turn else { return }
            Self.instantly { presented = true }
            Task { @MainActor in
                try? await Task.sleep(for: PostButtonMetric.pageIn - .milliseconds(190))
                guard mine == turn else { return }
                withAnimation(PostButtonMetric.fadeIn) { shown = true }
            }
        }
    }

    func close(reduceMotion: Bool) {
        turn += 1
        let mine = turn
        if reduceMotion {
            Self.instantly { presented = false }
            shown = false
            grown = false
            white = false
            drawn = false
            blank = false
            return
        }
        withAnimation(PostButtonMetric.fadeOut) { shown = false } completion: { [self] in
            guard mine == turn else { return }
            Self.instantly { presented = false }
            withAnimation(PostButtonMetric.yellowAgain) { white = false }
            withAnimation(PostButtonMetric.shrink) { grown = false }
            // Not the shrink's completion: with New post just dismissed it came 1.4 s late, the circle sitting on the
            // button with no + (eyes pass, 2026-12-10). The shrink draws a few frames after this line; `landed` covers both.
            Task { @MainActor in
                try? await Task.sleep(for: PostButtonMetric.landed)
                guard mine == turn else { return }
                drawn = false
                try? await Task.sleep(for: PostButtonMetric.glyphBack)
                guard mine == turn else { return }
                blank = false
            }
        }
    }

    /// New post comes and goes with no slide of its own: the circle is the move.
    private static func instantly(_ change: () -> Void) {
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet, change)
    }
}

/// The yellow button itself, at the tab bar's bottom right.
struct PostButton: View {
    /// On Town and your Profile (`shows`); elsewhere it shrinks away and the tab bar takes its room.
    let shown: Bool
    /// The feed reads down: it rests small with the tab bar.
    let compact: Bool
    let reveal: PostReveal
    let action: () -> Void
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Beside the bar on Town and on your Profile (you-tab 15); not over a Place you run, which has its own Post.
    static func shows(on tab: Tab, asPlace: Bool) -> Bool {
        tab == .town || (tab == .you && !asPlace)
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            PlusGlyph(size: PostButtonMetric.glyph, line: PostButtonMetric.line)
                .foregroundStyle(Hue.onBrandDisc)
                .opacity(reveal.blank ? 0 : 1)
                .frame(width: PostButtonMetric.size, height: PostButtonMetric.size)
        }
        .buttonStyle(PostButtonStyle())
        // The launch's yellow circle lands here and becomes it (BP app five-tabs 17).
        .launchLanding(shows: shown)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityLabel("New post")
        .accessibilityHint("Share with the town")
        .scaleEffect(shown ? (compact ? TabBarMetric.compactScale : 1) : 0.01)
        .opacity(shown ? 1 : 0)
        .animation(reduceMotion ? nil : TabBarMetric.compaction, value: compact)
        .animation(reduceMotion ? nil : (shown ? TabBarMetric.compaction : PostButtonMetric.leave), value: shown)
        .allowsHitTesting(shown && !reveal.drawn)
        .accessibilityHidden(!shown)
    }
}

/// Solid BP yellow (not glass) with Cash App's shadow: a soft wide one under it and a tight one where it sits, a
/// hair of edge and a faint light rim inside (the mock's). Pressed, it grows to 1.1 at once, as Cash App's does.
private struct PostButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                Circle()
                    .fill(Hue.brandDisc)
                    .overlay { Circle().strokeBorder(Hue.surface.onLightCanvas.opacity(0.28), lineWidth: 1) }
                    .overlay { Circle().stroke(.black.opacity(0.08), lineWidth: 0.5) }
                    .shadow(color: .black.opacity(0.17), radius: 8, x: 0, y: 5)
                    .shadow(color: .black.opacity(0.10), radius: 1.5, x: 0, y: 1)
            }
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? PostButtonMetric.pressedScale : 1)
            .animation(configuration.isPressed ? PostButtonMetric.press : TabBarMetric.compaction,
                       value: configuration.isPressed)
    }
}

/// The circle: the button's own yellow growing over the screen from its centre and whitening, and back.
struct PostRevealCircle: View {
    let reveal: PostReveal
    /// The button rests small with a scrolled feed, so the circle starts and lands at that size.
    let compact: Bool

    var body: some View {
        GeometryReader { screen in
            let centre = PostButtonMetric.centre(in: screen.size)
            let cover = PostButtonMetric.cover(from: centre, in: screen.size)
            let rest = PostButtonMetric.size * (compact ? TabBarMetric.compactScale : 1)
            Circle()
                .fill(reveal.white ? Hue.paper : Hue.brandDisc)
                .frame(width: cover * 2, height: cover * 2)
                .scaleEffect(reveal.grown ? 1 : rest / 2 / cover)
                .position(centre)
                .opacity(reveal.drawn ? 1 : 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(reveal.drawn)
        .accessibilityHidden(true)
    }
}
