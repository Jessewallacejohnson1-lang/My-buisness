//
//  LaunchHost.swift
//  Block Party — the launch (Jesse, 2026-12-01 and 12-02; BP app references/robinhood-opening,
//  taste's launch lines). Every fresh start shows the BlockParty. still on the yellow and holds
//  it; then, as Cash App's opening does, the yellow draws in to a circle that carries the word,
//  clicking together into Bp!, down into the tab bar's own Bp! as the app shows around it; with
//  no tab bar to go to, it fades. The app loads underneath from the first frame and never waits
//  on it. A tap does nothing until the yellow is mostly gone.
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
    /// for it (`-launch-play`), or every test would wait it out.
    let plays: Bool
    /// DEBUG: a moment to hold (`-launch-at <ms>`), for a still frame of the close.
    let frozenAt: Double?
    /// Reduce Motion: the still fades, and nothing moves.
    let reduceMotion: Bool
    /// The launch is over and gone.
    private(set) var finished: Bool
    /// The tab bar's own Bp! shows: the launch's has landed on it, so two never show.
    private(set) var landed: Bool
    /// The launch has set off for the tab bar's Bp!.
    private(set) var closing = false
    /// The tab bar's Bp! on screen, while it is there and the launch heads for it.
    var dailyMark: CGRect?

    private init() {
        frozenAt = LaunchFlags.value(.launchAt).flatMap(Double.init).map { $0 / 1000 }
        // Back after iOS shut the app down, the restart doesn't show (`LeftOff`).
        plays = (!LaunchFlags.has(.uiTests) || LaunchFlags.has(.launchPlay) || frozenAt != nil) && LeftOff.current == nil
        reduceMotion = UIAccessibility.isReduceMotionEnabled
        finished = !plays
        landed = !plays || reduceMotion
    }

    /// The hold is over and the launch goes as `ending` says. Fading, the tab bar's own Bp! shows
    /// at once rather than popping in as the yellow goes.
    func setOff(_ ending: LaunchMotion.Ending) {
        if case .tab = ending { closing = true } else { landed = true }
    }

    func finish() {
        withTransaction(Transaction(animation: nil)) {
            landed = true
            finished = true
            dailyMark = nil
        }
    }
}

/// The app with the launch over it. Keeps the app at one place in the tree whether the launch
/// plays or not, so nothing in it restarts when the launch ends.
struct LaunchHost<Content: View>: View {
    @ViewBuilder var content: Content

    private let stage = LaunchStage.shared
    @State private var clock = LaunchClock()
    /// The launch's own frame on screen, which puts the tab bar's Bp! in its space. The screen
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
                // safe area back as padding.
                .safeAreaPadding(stage.finished ? EdgeInsets() : insets)
                .scaleEffect(backScale)
                .ignoresSafeArea(.container, edges: stage.finished ? [] : .all)
            // Paused only once done: a paused timeline doesn't draw again when what it reads
            // changes, so a held DEBUG frame (`-launch-at`) keeps ticking on its one moment, to
            // pick up the tab bar's Bp! once the bar has measured it.
            TimelineView(.animation(paused: stage.finished)) { context in
                let frame = self.frame(at: context.date)
                LaunchDrawing(frame: frame)
                    .contentShape(Rectangle())
                    // A touch on the yellow is the launch's and does nothing (Jesse, 2026-11-18).
                    .gesture(DragGesture(minimumDistance: 0))
                    .allowsHitTesting(frame.takesTaps)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { screen = $0 }
                    .sensoryFeedback(.impact(weight: .light), trigger: frame.landed) { _, landed in landed }
                    .onChange(of: clock.ending) { _, ending in if let ending { stage.setOff(ending) } }
                    // A held DEBUG frame never ends: its first frames come before the tab bar has
                    // measured its Bp!, and ending there showed the app in place of the close.
                    .onChange(of: frame.backScale, initial: true) { _, scale in backScale = stage.finished ? 1 : scale }
                    .onChange(of: frame.done, initial: true) { _, done in if done, stage.frozenAt == nil { stage.finish() } }
            }
            // Done, it goes, from here. It stays in the tree: taken out when done, SwiftUI kept it
            // on screen and ticking, an invisible layer over the app taking every tap (traced,
            // and caught by `LaunchBallTests`, 2026-11-01).
            .opacity(stage.finished ? 0 : 1)
            .allowsHitTesting(!stage.finished)
            // VoiceOver hears "Block Party" once, and its focus stays in the app.
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("launch")
            .accessibilityHidden(stage.finished || !LaunchFlags.has(.launchPlay))
            .ignoresSafeArea()
        }
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
        .onChange(of: stage.finished) { _, done in if done { backScale = 1 } }
        .onAppear {
            guard stage.plays || LeftOff.current != nil, UIAccessibility.isVoiceOverRunning else { return }
            AccessibilityNotification.Announcement("Block Party").post()
        }
        // Whatever stalls it, the app shows within 6 s: the splash deleted on 2026-09-18 left
        // the app black on every cold start (swift-traps). It plays in under 2.
        .task {
            guard stage.plays, stage.frozenAt == nil else { return }
            try? await Task.sleep(for: .seconds(6))
            stage.finish()
        }
    }

    private func frame(at date: Date) -> LaunchMotion.Frame {
        let t = stage.frozenAt ?? clock.time(at: date)
        var ending = LaunchMotion.Ending.fade
        if !stage.reduceMotion {
            ending = stage.dailyMark.map { .tab($0.offsetBy(dx: -screen.minX, dy: -screen.minY)) } ?? .zoom
        }
        // The ending is the one in place as the hold ends: a tab bar measured after that would
        // turn a fade under way into a close. A held DEBUG frame keeps looking, to pick up the tab
        // bar's Bp! once the bar has measured it.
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
    /// How the still goes, kept from the moment the hold ends.
    var ending: LaunchMotion.Ending?

    func time(at date: Date) -> Double {
        if let lastDate, date > lastDate {
            t += min(0.05, date.timeIntervalSince(lastDate))
        }
        if lastDate.map({ date > $0 }) ?? true { lastDate = date }
        return t
    }
}

/// One frame of the launch: the yellow, the app icon's glass edge at 2.5x (Jesse, 2026-11-02) and
/// Jesse's signature, drawing in to a circle or fading; over it the wordmark, then Bp!.
private struct LaunchDrawing: View {
    let frame: LaunchMotion.Frame
    @Environment(\.colorScheme) private var colorScheme

    /// The glass picture's corners, which keep their shape on any screen; its middle stretches.
    /// The same 90 pt as the 270 px cap insets in LaunchGlass.imageset (drawn at 62 pt corners by
    /// BP app references/launch-ball/make_still.py): change one, change both.
    private static let glassCaps = EdgeInsets(top: 90, leading: 90, bottom: 90, trailing: 90)
    /// The signature's bottom above the screen's, as on the launch screen.
    private static let footerLift: CGFloat = 64
    /// Bp!'s shade, the still word's (drop-shadow 0 3.4 4.5 at 21%) at its size.
    private static let shade = 0.21
    /// The tab bar's own ink for its Bp! (`BlockPartyTabBar.ink`), so in dark mode it doesn't turn
    /// light only once the launch ends.
    private var tabInk: Color { colorScheme == .dark ? Hue.ink.onDarkCanvas : Hue.ink.onLightCanvas }

    /// Bp! takes the tab's ink as the circle gets smaller than it, from 28 pt across to 14: blended
    /// over the whole close, it was dark grey on the dark bar, nearly gone (2026-12-02).
    private static func inkShift(_ disc: LaunchMotion.Disc?) -> Double {
        guard let disc else { return 0 }
        return Double(min(1, max(0, (28 - disc.radius) / 14)))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ZStack {
                // Plain yellow under the glass picture, filling its rounded corners (the screen's
                // own corners clip it).
                Rectangle()   // a shape, not `Color`: a Color here reached 120 pt above the screen (measured, 2026-11-08)
                    .fill(Hue.brandDisc)
                Group {
                    Image("LaunchGlass")
                        .resizable(capInsets: Self.glassCaps, resizingMode: .stretch)
                    // "Made by Jesse" alone since 2026-11-14 (Jesse: "keep made by jesse", 2026-12-01).
                    Image("LaunchFooter")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, Self.footerLift)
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
            .opacity(frame.yellowOpacity)
            // The wordmark with its shade, as one picture, its ink in its middle: the launch
            // screen's own, in its place until it moves, shrinking and clicking together.
            Image("LaunchName")
                .scaleEffect(x: frame.width / LaunchMotion.nameInk.width, y: frame.height / LaunchMotion.nameInk.height)
                .scaleEffect(frame.zoom)
                .position(frame.centre)
                .opacity(frame.bp ? 0 : frame.markOpacity)
            // Bp!, drawn at its size on screen, never drawn large and shrunk: shrunk into the tab
            // bar, its edges went jagged (recorded 2026-11-07, BP app references/launch-glitch).
            let k = frame.height / LaunchMotion.nameInk.height
            ZStack {
                bp.foregroundStyle(Hue.onBrandDisc)
                bp.foregroundStyle(tabInk).opacity(Self.inkShift(frame.disc))
            }
            .frame(width: frame.height * LaunchMotion.markAspect, height: frame.height)
            .shadow(color: Hue.onBrandDisc.opacity(Self.shade * frame.yellow), radius: 4.5 * k, y: 3.4 * k)
            .position(frame.centre)
            .opacity(frame.bp ? frame.markOpacity : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private var bp: some View { Image("DailyMark").renderingMode(.template).resizable() }
}

extension View {
    /// The tab bar's Daily Bp!: hidden until the launch's lands on it, and telling the launch
    /// where it sits.
    func launchLanding() -> some View { modifier(LaunchLanding()) }
}

private struct LaunchLanding: ViewModifier {
    private let stage = LaunchStage.shared

    func body(content: Content) -> some View {
        content
            // Its own opacity, not a dimmed glass: the bar is Liquid Glass (swift-traps).
            .opacity(stage.landed ? 1 : 0)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if !stage.landed { stage.dailyMark = frame }
            }
            // The tab bar went (a page pushed over it): a launch still holding fades instead, and
            // one already closing ends with the bar, rather than Bp! hanging over the page
            // (review, 2026-11-07 and 2026-12-02).
            .onDisappear {
                guard !stage.landed else { return }
                if stage.closing { stage.finish() } else { stage.dailyMark = nil }
            }
    }
}
