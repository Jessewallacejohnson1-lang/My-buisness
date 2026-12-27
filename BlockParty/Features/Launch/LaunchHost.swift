//
//  LaunchHost.swift
//  Block Party — the launch (Jesse, 2026-12-01, 12-02, 12-19 and 12-24; BP app references/robinhood-opening,
//  references/splash-house and references/splash-centre, taste's launch lines). Every fresh start shows the yellow
//  house in the middle of the black, BlockParty. at the bottom, and holds it; then, as Cash App's opening does, the black draws in to a circle that carries the house down
//  into the Post button as the app shows around it, where in three beats the house swells into the yellow
//  button, a dot pops in its middle and stretches into the + (robinhood-opening 02); with no button to go
//  to, it shoots out at you, or with Reduce Motion fades. The app loads underneath from the first frame, and
//  the still holds until Town has all it opens with, 2 s at most (BP app backlog 138), so nothing on it moves
//  once it shows. After an hour or more away without a restart it plays again (`LaunchStage.replay`). A tap does
//  nothing until the black is mostly gone.
//
//  `LaunchMotion` holds the numbers; this file draws them, one frame at a time, from a
//  `TimelineView`. No `phaseAnimator`: the splash deleted on 2026-09-18 used one and left the app
//  black on every cold start (docs/rules/swift-traps.md).
//

import SwiftUI

/// What the launch shares with the screens under it.
@Observable final class LaunchStage {
    static let shared = LaunchStage()

    /// Whether this process start plays the launch: always, except under UI tests that don't ask
    /// for it (`-launch-play`), or every test would wait it out. Back after an hour it plays whatever the start did.
    private(set) var plays: Bool
    /// Which play this is, from 0: up by one each time it plays again.
    private(set) var run = 0
    private(set) var clock = LaunchClock()
    /// DEBUG: a moment to hold (`-launch-at <ms>`), for a still frame of the close.
    let frozenAt: Double?
    /// Reduce Motion: the still fades, and nothing moves.
    private(set) var reduceMotion: Bool
    /// The launch is over and gone.
    private(set) var finished: Bool
    /// The Post button shows: the launch's circle has become it, so two never show.
    private(set) var landed: Bool
    /// The launch has set off for the Post button.
    private(set) var closing = false
    /// The still holds, before it sets off: the clock is white over the black (Jesse, 2026-12-25, BP app backlog 131).
    private(set) var holding: Bool
    /// The Welcome is under the launch and slides up over its still (BP app onboarding 64), set by the Welcome
    /// as it shows; read as the hold ends.
    var welcomeWaits = false
    /// The still stays and the Welcome slides up over it: the launch draws under the app till it ends.
    private(set) var under = false
    /// The Post button on screen, while it is there and the launch heads for it.
    var button: CGRect?
    /// Town is what the launch opens onto, so its still waits for `townReady`; the root view says when it isn't (the
    /// Welcome, an alert's or a link's page).
    var opensTown = true
    /// Town has its list, poster, Going and Today, and its first screen's photos are drawn (`TownView`).
    var townReady = false
    /// The hold is over: the photos on screen settle and the buttons wake (`LaunchTouch`).
    var awake: Bool { !holding || reduceMotion }

    private init() {
        frozenAt = LaunchFlags.value(.launchAt).flatMap(Double.init).map { $0 / 1000 }
        // Back after iOS shut the app down, the restart doesn't show (`LeftOff`).
        let plays = (!LaunchFlags.has(.uiTests) || LaunchFlags.has(.launchPlay) || frozenAt != nil) && LeftOff.current == nil
        self.plays = plays
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        self.reduceMotion = reduceMotion
        finished = !plays
        landed = !plays || reduceMotion
        holding = plays
    }

    /// The still holds on for Town.
    var waits: Bool { opensTown && !townReady && frozenAt == nil }

    /// Back after an hour or more: the whole launch again, over Town as its new list loads (Jesse, 2026-12-26). Not
    /// under UI tests, nor over one still playing.
    func replay() {
        guard finished, frozenAt == nil, !LaunchFlags.has(.uiTests) else { return }
        withTransaction(Transaction(animation: nil)) {
            reduceMotion = UIAccessibility.isReduceMotionEnabled
            run += 1
            clock = LaunchClock()
            plays = true
            opensTown = true
            townReady = false
            closing = false
            under = false
            landed = reduceMotion
            holding = true
            finished = false
        }
    }

    /// The hold is over and the launch goes as `ending` says. Fading, the Post button shows at once
    /// rather than popping in as the yellow goes.
    func setOff(_ ending: LaunchMotion.Ending) {
        holding = false
        if case .button = ending { closing = true } else { landed = true }
        if ending == .under { under = true }
    }

    func finish() {
        withTransaction(Transaction(animation: nil)) {
            landed = true
            finished = true
            holding = false
            button = nil
        }
    }
}

/// The app with the launch over it. Keeps the app at one place in the tree whether the launch
/// plays or not, so nothing in it restarts when the launch ends.
struct LaunchHost<Content: View>: View {
    @ViewBuilder var content: Content

    private let stage = LaunchStage.shared
    /// The launch's own frame on screen, which puts the Post button in its space. The screen
    /// itself for the first frame, before it has measured: it has to land exactly on the launch
    /// screen's still.
    @State private var screen = Self.windowBounds
    /// The window's safe area, for the app while the launch plays, and the app's scale under it.
    @State private var insets = Self.windowInsets
    @State private var backScale: CGFloat = 1

    var body: some View {
        // The app stays outside the launch's timeline, and whether the launch shows is decided
        // here, never inside the timeline.
        ZStack {
            // A parent of its own: the app's root is a Group, whose screens otherwise sit straight in
            // this ZStack beside the timeline, and the gate's switch from onboarding to the tabs
            // then left onboarding on screen (swift-traps; BP app onboarding 58, `OnboardingFinishTests`).
            ZStack { content }
                // A scaled view is a wall the app's full-bleed parts can't reach past: scaled as
                // laid out in the safe area, the whole app stopped at the safe area and its tab bar
                // sat 34 pt high till the launch ended (measured, 2026-11-01). So while the launch
                // plays, the scaled layer fills the screen and the app inside it gets the window's
                // safe area back as padding. With the Welcome under the launch the app is laid out as when done,
                // from the Welcome's first frame: it slides up while the launch plays, and laid out for the launch
                // it sat 88 pt low; set as the slide began, the change reached it 0.15 s late, a jump (onboarding 64).
                .safeAreaPadding(stage.finished || stage.welcomeWaits ? EdgeInsets() : insets)
                .scaleEffect(backScale)
                .ignoresSafeArea(.container, edges: stage.finished || stage.welcomeWaits ? [] : .all)
            // Paused only once done: a paused timeline doesn't draw again when what it reads
            // changes, so a held DEBUG frame (`-launch-at`) keeps ticking on its one moment, to
            // pick up the Post button once it has measured itself.
            TimelineView(.animation(paused: stage.finished)) { context in
                let frame = self.frame(at: context.date)
                LaunchDrawing(frame: frame)
                    .contentShape(Rectangle())
                    // A touch on the yellow is the launch's and does nothing (Jesse, 2026-11-18).
                    .gesture(DragGesture(minimumDistance: 0))
                    .allowsHitTesting(frame.takesTaps)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { screen = $0 }
                    .sensoryFeedback(.impact(weight: .light), trigger: frame.landed) { _, landed in landed }
                    .onChange(of: stage.clock.ending) { _, ending in if let ending { stage.setOff(ending) } }
                    // A held DEBUG frame never ends: its first frames come before the Post button has
                    // measured itself, and ending there showed the app in place of the close.
                    .onChange(of: frame.backScale, initial: true) { _, scale in backScale = stage.finished ? 1 : scale }
                    .onChange(of: frame.done, initial: true) { _, done in if done, stage.frozenAt == nil { stage.finish() } }
            }
            // Done, it goes, from here. It stays in the tree: taken out when done, SwiftUI kept it
            // on screen and ticking, an invisible layer over the app taking every tap (traced,
            // and caught by `LaunchBallTests`, 2026-11-01). Under the Welcome's slide the Welcome draws the
            // still itself, under its page (`LaunchStill`): a zIndex over this layer never took (onboarding 64).
            .opacity(stage.finished || stage.under ? 0 : 1)
            // Under the Welcome's slide its pills answer at once (onboarding 64 review).
            .allowsHitTesting(!stage.finished && !stage.under)
            // VoiceOver hears "Block Party" once, and its focus stays in the app.
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("launch")
            .accessibilityHidden(stage.finished || !LaunchFlags.has(.launchPlay))
            .ignoresSafeArea()
        }
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
        .onChange(of: stage.finished) { _, done in if done { backScale = 1 } }
        .onChange(of: stage.run, initial: true) {
            guard stage.plays || LeftOff.current != nil, UIAccessibility.isVoiceOverRunning else { return }
            AccessibilityNotification.Announcement("Block Party").post()
        }
        // Whatever stalls it, the app shows within 6 s: the splash deleted on 2026-09-18 left
        // the app black on every cold start (swift-traps). It plays in under 3.
        .task(id: stage.run) {
            guard stage.plays, stage.frozenAt == nil else { return }
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            stage.finish()
        }
    }

    private func frame(at date: Date) -> LaunchMotion.Frame {
        let clock = stage.clock
        let t = stage.frozenAt ?? clock.time(at: date, waits: stage.waits)
        var ending = LaunchMotion.Ending.fade
        if !stage.reduceMotion {
            ending = stage.button.map { .button($0.offsetBy(dx: -screen.minX, dy: -screen.minY)) }
                ?? (stage.welcomeWaits ? .under : .zoom)
        }
        // The ending is the one in place as the hold ends: a button measured after that would
        // turn a shoot-out under way into a close. A held DEBUG frame keeps looking, to pick up the
        // Post button once it has measured itself.
        if let kept = clock.ending {
            ending = kept
        } else if stage.frozenAt == nil, t >= LaunchMotion.hold {
            clock.ending = ending
        }
        return LaunchMotion(screen: screen.size, ending: ending).frame(at: t)
    }

    private static var windowInsets: EdgeInsets {
        let window = (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?.windows.first
        let i = window?.safeAreaInsets ?? .zero
        return EdgeInsets(top: i.top, leading: i.left, bottom: i.bottom, trailing: i.right)
    }

    private static var windowBounds: CGRect {
        (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?.screen.bounds ?? .zero
    }
}

/// The launch's clock. A stalled frame slows it rather than skipping ahead (50 ms at most a
/// frame), so a slow first second on a cold start can't cut the hold short.
final class LaunchClock {
    private(set) var t = 0.0
    private var lastDate: Date?
    private var began: Date?
    /// How the still goes, kept from the moment the hold ends.
    var ending: LaunchMotion.Ending?

    /// `waits`: Town isn't ready, so the clock stops just short of the hold's end, till `LaunchMotion.longestHold`
    /// after the first frame at most, counted in real time.
    func time(at date: Date, waits: Bool = false) -> Double {
        let start = began ?? date
        began = start
        if let lastDate, date > lastDate {
            t += min(0.05, date.timeIntervalSince(lastDate))
        }
        if waits, ending == nil, date.timeIntervalSince(start) < LaunchMotion.longestHold {
            t = min(t, LaunchMotion.hold.nextDown)
        }
        if lastDate.map({ date > $0 }) ?? true { lastDate = date }
        return t
    }
}

/// The launch's still as it holds, for the Welcome to draw under its page while it slides up over it (BP app
/// onboarding 64): the same drawing, so the hand-over from the launch's own layer can't be seen.
struct LaunchStill: View {
    var body: some View {
        GeometryReader { proxy in
            LaunchDrawing(frame: LaunchMotion(screen: proxy.size, ending: .under).frame(at: 0))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// One frame of the launch: the plain black, no glass and no shade (Jesse, 2026-12-08), and
/// BlockParty. at the bottom, drawing in to a circle or fading; over it the house, then the yellow button and its +.
private struct LaunchDrawing: View {
    let frame: LaunchMotion.Frame

    /// The Post button's shadow under the circle, coming in over its last 60 pt of radius, so the landing hands over
    /// to the button's own shadow unseen (review, 2026-12-10).
    private var landing: Double {
        guard let radius = frame.disc?.radius else { return 0 }
        let rest = PostButtonMetric.size / 2
        return Double(min(1, max(0, (3 * rest - radius) / (2 * rest))))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ZStack {
                Rectangle()   // a shape, not `Color`: a Color here reached 120 pt above the screen (measured, 2026-11-08)
                    .fill(Hue.launchGround)
                Group {
                    // BlockParty. in white, the launch screen's own picture, in place of "Made by Jesse" (Jesse,
                    // 2026-12-24: yes to BlockParty. at the bottom, BP app backlog 132).
                    Image("LaunchNameWhite")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, LaunchMotion.nameLift)
                }
                .opacity(frame.dressing)
            }
            .mask {
                // The yellow drawn in to its circle, or the whole screen.
                if let disc = frame.disc {
                    Circle()
                        .frame(width: 2 * disc.radius, height: 2 * disc.radius)
                        .position(disc.centre)
                } else {
                    Rectangle()
                }
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.17 * landing), radius: 8, x: 0, y: 5)
            .shadow(color: .black.opacity(0.10 * landing), radius: 1.5, x: 0, y: 1)
            // Gone once the yellow button covers it, so no black hairline rims the button (recorded 2026-12-19).
            .opacity(frame.house ? frame.yellowOpacity : 0)
            // The house, drawn as a shape at its size on screen, never a picture drawn large and shrunk: Bp!
            // shrunk that way went jagged (recorded 2026-11-07, BP app references/launch-glitch). The launch
            // screen's `LaunchHouseMiddle` is this shape at 165 pt.
            HouseMark()
                .fill(Hue.brandDisc)
                .frame(width: frame.width, height: frame.height)
                .scaleEffect(frame.zoom)
                .position(frame.centre)
                .opacity(frame.house ? frame.markOpacity : 0)
            // Beat 1: the yellow swells out over the landed circle and is the Post button. Always in the tree, shown by
            // opacity: an `if` here left the whole launch blank on screen from the hold's end (recorded 2026-12-19).
            let button = frame.yellowButton ?? LaunchMotion.Disc(centre: frame.centre, radius: 0)
            Circle()
                .fill(Hue.brandDisc)
                .frame(width: 2 * button.radius, height: 2 * button.radius)
                .position(button.centre)
                .opacity(frame.yellowButton == nil ? 0 : 1)
            // Beat 2, the dot; beat 3, the button's own + stretching out of it, at its size on screen.
            Circle()
                .fill(Hue.onBrandDisc)
                .frame(width: frame.dot, height: frame.dot)
                .position(button.centre)
                .opacity(frame.dot > 0 && frame.plus == 0 ? 1 : 0)
            PlusGlyph(size: max(frame.dot, frame.plus), line: frame.dot)
                .foregroundStyle(Hue.onBrandDisc)
                .position(button.centre)
                .opacity(frame.plus > 0 ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

extension View {
    /// The Post button: hidden until the launch's circle lands on it, and telling the launch where it sits
    /// while it `shows` (off Town it is shrunk away, and the launch shoots out instead).
    func launchLanding(shows: Bool) -> some View { modifier(LaunchLanding(shows: shows)) }
}

private struct LaunchLanding: ViewModifier {
    let shows: Bool
    private let stage = LaunchStage.shared
    @State private var place: CGRect?

    func body(content: Content) -> some View {
        content
            .opacity(stage.landed ? 1 : 0)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if !stage.landed { stage.button = shows ? frame : nil }
            }
            .onChange(of: shows) { if !stage.landed, !shows { gone() } }
            // Played again, the launch heads for the button where it stands.
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place = $0 }
            .onChange(of: stage.run) { if !stage.landed { stage.button = shows ? place : nil } }
            // The button went (a page pushed over the bar): a launch still holding shoots out instead, and
            // one already closing ends with it, rather than the + hanging over the page (review, 2026-11-07
            // and 2026-12-02).
            .onDisappear { if !stage.landed { gone() } }
    }

    private func gone() {
        if stage.closing { stage.finish() } else { stage.button = nil }
    }
}

/// The house: the business card's curvy house (BP app references/splash-house/house.svg, its viewBox cropped
/// to the ink, 564 x 552), scaled to the rect. `LaunchHouseMiddle`, the launch screen's picture, is drawn from the same file.
nonisolated struct HouseMark: Shape {
    static let aspect: CGFloat = 552.0 / 564.0

    func path(in rect: CGRect) -> Path {
        let k = min(rect.width / 564, rect.height / 552)
        let origin = CGPoint(x: rect.midX - 282 * k, y: rect.midY - 276 * k)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * k, y: origin.y + y * k) }
        var path = Path()
        path.move(to: p(312.7, 13.9))
        path.addQuadCurve(to: p(372.1, 60.2), control: p(345.2, 33.5))
        path.addCurve(to: p(388.3, 52.3), control1: p(380.9, 68.8), control2: p(390.6, 64.3))
        path.addQuadCurve(to: p(388.3, 32.6), control: p(386.3, 42.4))
        path.addCurve(to: p(406.3, 14.6), control1: p(390.4, 22.0), control2: p(395.6, 16.0))
        path.addQuadCurve(to: p(442.3, 14.6), control: p(424.3, 12.2))
        path.addCurve(to: p(460.3, 32.6), control1: p(453.0, 16.0), control2: p(459.4, 21.8))
        path.addQuadCurve(to: p(460.3, 123.8), control: p(464.1, 78.2))
        path.addCurve(to: p(464.1, 131.7), control1: p(460.0, 126.8), control2: p(461.7, 130.1))
        path.addQuadCurve(to: p(555.6, 202.9), control: p(512.5, 163.9))
        path.addCurve(to: p(562.0, 216.0), control1: p(559.2, 206.1), control2: p(560.8, 211.2))
        path.addQuadCurve(to: p(562.0, 225.3), control: p(563.1, 220.6))
        path.addCurve(to: p(545.4, 241.9), control1: p(559.6, 234.9), control2: p(555.2, 240.0))
        path.addQuadCurve(to: p(526.0, 241.9), control: p(535.7, 243.7))
        path.addCurve(to: p(508.0, 259.9), control1: p(515.4, 239.9), control2: p(507.1, 249.1))
        path.addQuadCurve(to: p(508.0, 495.9), control: p(518.0, 377.9))
        path.addCurve(to: p(458.0, 545.9), control1: p(505.5, 525.8), control2: p(488.0, 544.2))
        path.addQuadCurve(to: p(106.0, 545.9), control: p(282.0, 555.9))
        path.addCurve(to: p(56.0, 495.9), control1: p(76.0, 544.2), control2: p(58.5, 525.8))
        path.addQuadCurve(to: p(56.0, 259.9), control: p(46.0, 377.9))
        path.addCurve(to: p(38.0, 241.9), control1: p(56.9, 249.1), control2: p(48.6, 239.9))
        path.addQuadCurve(to: p(18.6, 241.9), control: p(28.3, 243.7))
        path.addCurve(to: p(2.0, 225.3), control1: p(8.8, 240.0), control2: p(4.4, 234.9))
        path.addQuadCurve(to: p(2.0, 216.0), control: p(0.9, 220.6))
        path.addCurve(to: p(8.4, 202.9), control1: p(3.2, 211.2), control2: p(4.8, 206.1))
        path.addQuadCurve(to: p(251.3, 13.9), control: p(123.7, 100.5))
        path.addCurve(to: p(312.7, 13.9), control1: p(270.6, 0.8), control2: p(292.7, 1.9))
        path.closeSubpath()
        return path
    }
}
