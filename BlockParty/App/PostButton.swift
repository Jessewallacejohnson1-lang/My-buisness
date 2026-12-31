//
//  PostButton.swift
//  Block Party — the Post button (GLOSSARY): a BP yellow round button with a black + beside the tab bar, on Town and Search,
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
    /// The +: the mock's 16-of-24 arms in a 26 pt box with round ends, 3.64 pt thick: 2.8 made 30% thicker
    /// (BP app backlog 110, Jesse 2026-12-22: "30 percent").
    static let glyph: CGFloat = 20
    static let line: CGFloat = 3.64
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

    // After Post (BP app backlog 64; Jesse's yes 2026-12-17; every value references/say-it-posted/SPEC.md):
    /// The check the + turns into: the pill tick's 4.5 pt (Jesse: "checkmark it thicker").
    static let checkLine: CGFloat = 4.5
    /// The + into the check and back: the pill tick's check stroke (0.24 s).
    static let check = Animation.timingCurve(0.3, 0, 0.2, 1, duration: 0.24)
    /// Once in, the check holds, then turns back into the + as the pill drops (guessed, Jesse's yes).
    static let checkHold: Duration = .milliseconds(240 + 750)
    /// A no's shake (`turnBackShake`, taste buttons-and-pills 2026-09-27): the pill drops as it ends.
    static let shake: Duration = .milliseconds(300)
    /// The + takes the post's knock over 0.42 s on CSS's ease-out, from the frame the post meets it (guessed, Jesse's yes).
    static let knockTime: TimeInterval = 0.42
    static let knockCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0, y: 0), endControlPoint: UnitPoint(x: 0.58, y: 1))

    /// The knock at `p`, 0 to 1 of its eased time: 5 pt down and flat (1.08 x 0.86) at 0.2, back past rest
    /// (-2 pt, 0.97 x 1.04) at 0.55, at rest at 0 and 1; straight lines between, as the mock's keyframes.
    static func knock(at p: Double) -> (dy: CGFloat, x: CGFloat, y: CGFloat) {
        let keys: [(at: Double, dy: CGFloat, x: CGFloat, y: CGFloat)] = [(0, 0, 1, 1), (0.2, 5, 1.08, 0.86),
                                                                          (0.55, -2, 0.97, 1.04), (1, 0, 1, 1)]
        guard let next = keys.firstIndex(where: { $0.at > p }), next > 0 else { return (0, 1, 1) }
        let a = keys[next - 1], b = keys[next]
        let f = CGFloat((p - a.at) / (b.at - a.at))
        return (a.dy + (b.dy - a.dy) * f, a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f)
    }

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
    /// After Post (backlog 64): the post falling into the button, until it has gone in and the knock settled.
    private(set) var fall: PostFall?
    /// The + is the check: from the check's yes until the pill drops.
    private(set) var checked = false
    /// Each post landing knocks the button, each yes plays the check's haptic, each no shakes it.
    private(set) var knocks = 0
    private(set) var checks = 0
    private(set) var shakes = 0
    /// The waits between the answer's steps; a test makes them nothing.
    @ObservationIgnored var pause: @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    /// Each open and close counts, so a late step of one that was overtaken does nothing.
    private var turn = 0

    /// The post just sent falls into the button as New post closes (backlog 64): it meets the button's top at
    /// `PostFall.hit`, which knocks it. `PostFallLayer` draws it off this clock.
    func drop(_ fall: PostFall) {
        var fall = fall
        fall.start = Date()
        self.fall = fall
        let start = fall.start
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(PostFall.hit))
            guard self.fall?.start == start else { return }
            knocks += 1
            try? await Task.sleep(for: .seconds(PostButtonMetric.knockTime))
            if self.fall?.start == start { self.fall = nil }
        }
    }

    /// The check's answer on the button (backlog 64), no sooner than `PostFall.answer` after a fall began: a yes turns
    /// the + into the check, holds it, and turns it back as `say` drops the pill; a no shakes it, then says it.
    func answer(_ yes: Bool, say: @MainActor () -> Void) async {
        if let fall { await pause(.seconds(max(0, fall.start.addingTimeInterval(PostFall.answer).timeIntervalSinceNow))) }
        if yes {
            checked = true
            checks += 1
            await pause(PostButtonMetric.checkHold)
            checked = false
        } else {
            shakes += 1
            await pause(PostButtonMetric.shake)
        }
        say()
    }

    func open(reduceMotion: Bool) {
        turn += 1
        let mine = turn
        blank = true
        drawn = true
        if reduceMotion {
            grown = true
            white = true
            Self.instantly { presented = true }
            withAnimation(.easeOut(duration: 0.15)) { shown = true } completion: { [self] in covered(mine) }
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
                withAnimation(PostButtonMetric.fadeIn) { shown = true } completion: { [self] in covered(mine) }
            }
        }
    }

    /// New post covers the screen: its circle goes, so a swipe out shows the Town behind it, not the circle's white.
    private func covered(_ mine: Int) {
        guard mine == turn else { return }
        drawn = false
        blank = false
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
        // Back behind New post, still opaque, for the circle to shrink from.
        drawn = true
        blank = true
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
    /// On Town and Search (`shows`); elsewhere it shrinks away and the tab bar takes its room.
    let shown: Bool
    /// The feed reads down: it rests small with the tab bar.
    let compact: Bool
    let reveal: PostReveal
    let action: () -> Void
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Beside the bar on Town and on Search (Jesse, 2026-12-30, BP app backlog 163), not on Friends or an Owner's Insights:
    /// your Profile, where it also sat (you-tab 15), is a page over the bar since you-tab 17.
    static func shows(on tab: Tab) -> Bool {
        tab == .town || tab == .search
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            // The + turns into a thick check on a post's yes, and back (backlog 64); Reduce Motion swaps them.
            PlusCheck(check: reveal.checked ? 1 : 0)
                .foregroundStyle(Hue.onBrandDisc)
                .animation(reduceMotion ? nil : PostButtonMetric.check, value: reveal.checked)
                .opacity(reveal.blank ? 0 : 1)
                .frame(width: PostButtonMetric.size, height: PostButtonMetric.size)
        }
        .buttonStyle(PostButtonStyle())
        // The post lands (backlog 64): the button is knocked down and flat and springs back, with a firm tap.
        .keyframeAnimator(initialValue: 0.0, trigger: reveal.knocks) { content, p in
            let knock = PostButtonMetric.knock(at: p)
            content.scaleEffect(x: knock.x, y: knock.y).offset(y: knock.dy)
        } keyframes: { _ in
            MoveKeyframe(0.0)
            LinearKeyframe(1.0, duration: PostButtonMetric.knockTime, timingCurve: PostButtonMetric.knockCurve)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: reveal.knocks)
        // The check comes in with one smooth swell, no click (Jesse: "a smooth heptic feel when check mark comes in").
        .onChange(of: reveal.checks) { TickHaptics.swell() }
        // A no: the commit's shake and its error buzz (taste buttons-and-pills 2026-09-27).
        .turnBackShake(failures: reveal.shakes, shakes: !reduceMotion)
        .sensoryFeedback(.error, trigger: reveal.shakes)
        // The launch's yellow circle lands here and becomes it (BP app five-tabs 17).
        .launchLanding(shows: shown)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityLabel("New post")
        .accessibilityHint("Share with the town")
        .dimsOverPicture(when: shown)
        .scaleEffect(shown ? (compact ? TabBarMetric.compactScale : 1) : 0.01)
        .opacity(shown ? 1 : 0)
        .animation(reduceMotion ? nil : TabBarMetric.compaction, value: compact)
        .animation(reduceMotion ? nil : (shown ? TabBarMetric.compaction : PostButtonMetric.leave), value: shown)
        .allowsHitTesting(shown && !reveal.drawn)
        .accessibilityHidden(!shown)
    }
}

/// The Post button's + (two 20 pt arms, 3.64 pt, `PlusGlyph`'s) turning into the pill tick's check, 22 x 16 pt and
/// 4.5 pt, at `check` 1: each arm runs to one of its strokes, round-ended, as the approved mock draws it (backlog 64).
nonisolated struct PlusCheck: Shape {
    var check: CGFloat

    var animatableData: CGFloat {
        get { check }
        set { check = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let arm = PostButtonMetric.glyph / 2 - PostButtonMetric.line / 2
        // From the + (across, then down) to the check (its short stroke, then its long one), about the centre.
        let strokes: [(from: (CGPoint, CGPoint), to: (CGPoint, CGPoint))] = [
            ((CGPoint(x: -arm, y: 0), CGPoint(x: arm, y: 0)), (CGPoint(x: -11, y: 1.3), CGPoint(x: -3.1, y: 8.5))),
            ((CGPoint(x: 0, y: -arm), CGPoint(x: 0, y: arm)), (CGPoint(x: -3.1, y: 8.5), CGPoint(x: 11, y: -7.5))),
        ]
        let at = { (a: CGPoint, b: CGPoint) in
            CGPoint(x: rect.midX + a.x + (b.x - a.x) * check, y: rect.midY + a.y + (b.y - a.y) * check)
        }
        var path = Path()
        for stroke in strokes {
            path.move(to: at(stroke.from.0, stroke.to.0))
            path.addLine(to: at(stroke.from.1, stroke.to.1))
        }
        let line = PostButtonMetric.line + (PostButtonMetric.checkLine - PostButtonMetric.line) * check
        return path.strokedPath(StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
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
