//
//  LaunchHost.swift
//  Block Party — the launch (Jesse, 2026-12-01; BP app references/robinhood-opening, taste's launch
//  lines). Every fresh start shows the BlockParty. still on the yellow, holds it, and fades into
//  the app, which loads underneath from the first frame, never waits on it and doesn't move under
//  it. A tap does nothing until the yellow is mostly gone.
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
    /// DEBUG: a moment to hold (`-launch-at <ms>`), for a still frame of the fade.
    let frozenAt: Double?
    /// The launch is over and gone.
    private(set) var finished: Bool

    private init() {
        frozenAt = LaunchFlags.value(.launchAt).flatMap(Double.init).map { $0 / 1000 }
        // Back after iOS shut the app down, the restart doesn't show (`LeftOff`).
        plays = (!LaunchFlags.has(.uiTests) || LaunchFlags.has(.launchPlay) || frozenAt != nil) && LeftOff.current == nil
        finished = !plays
    }

    func finish() {
        withTransaction(Transaction(animation: nil)) { finished = true }
    }
}

/// The app with the launch over it. Keeps the app at one place in the tree whether the launch
/// plays or not, so nothing in it restarts when the launch ends.
struct LaunchHost<Content: View>: View {
    @ViewBuilder var content: Content

    private let stage = LaunchStage.shared
    @State private var clock = LaunchClock()

    var body: some View {
        // The app stays outside the launch's timeline, and whether the launch shows is decided
        // here, never inside the timeline.
        ZStack {
            content
            // Paused only once done: a paused timeline doesn't draw again when what it reads
            // changes.
            TimelineView(.animation(paused: stage.finished)) { context in
                let frame = LaunchMotion.frame(at: stage.frozenAt ?? clock.time(at: context.date))
                LaunchStill()
                    .opacity(frame.yellow)
                    .contentShape(Rectangle())
                    // A touch on the yellow is the launch's and does nothing (Jesse, 2026-11-18).
                    .gesture(DragGesture(minimumDistance: 0))
                    .allowsHitTesting(frame.takesTaps)
                    .onChange(of: frame.done, initial: true) { _, done in if done { stage.finish() } }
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
        .onAppear {
            guard stage.plays || LeftOff.current != nil, UIAccessibility.isVoiceOverRunning else { return }
            AccessibilityNotification.Announcement("Block Party").post()
        }
        // Whatever stalls it, the app shows within 6 s: the splash deleted on 2026-09-18 left
        // the app black on every cold start (swift-traps). It plays in under 1.
        .task {
            guard stage.plays, stage.frozenAt == nil else { return }
            try? await Task.sleep(for: .seconds(6))
            stage.finish()
        }
    }
}

/// The launch's clock. A stalled frame slows it rather than skipping ahead (50 ms at most a
/// frame), so a slow first second on a cold start can't cut the hold short.
final class LaunchClock {
    private(set) var t = 0.0
    private var lastDate: Date?

    func time(at date: Date) -> Double {
        if let lastDate, date > lastDate {
            t += min(0.05, date.timeIntervalSince(lastDate))
        }
        if lastDate.map({ date > $0 }) ?? true { lastDate = date }
        return t
    }
}

/// The still: the yellow, the app icon's glass edge at 2.5x (Jesse, 2026-11-02), Jesse's
/// signature and the wordmark, each the launch screen's own picture in the launch screen's place,
/// so its first frame and the iPhone's launch picture are one.
private struct LaunchStill: View {
    /// The glass picture's corners, which keep their shape on any screen; its middle stretches.
    /// The same 90 pt as the 270 px cap insets in LaunchGlass.imageset (drawn at 62 pt corners by
    /// BP app references/launch-ball/make_still.py): change one, change both.
    private static let glassCaps = EdgeInsets(top: 90, leading: 90, bottom: 90, trailing: 90)
    /// The signature's bottom above the screen's, as on the launch screen.
    private static let footerLift: CGFloat = 64

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                // Plain yellow under the glass picture, filling its rounded corners (the screen's
                // own corners clip it).
                Rectangle()   // a shape, not `Color`: a Color here reached 120 pt above the screen (measured, 2026-11-08)
                    .fill(Hue.brandDisc)
                Image("LaunchGlass")
                    .resizable(capInsets: Self.glassCaps, resizingMode: .stretch)
                // "Made by Jesse" alone since 2026-11-14 (Jesse: "keep made by jesse", 2026-12-01).
                Image("LaunchFooter")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, Self.footerLift)
                // The wordmark with its shade, as one picture (`LaunchMotion.nameDown`).
                Image("LaunchName")
                    .position(LaunchMotion.nameCentre(in: proxy.size))
            }
        }
        .accessibilityHidden(true)
    }
}
