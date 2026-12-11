//
//  TabPages.swift
//  Block Party — each tab stays built once visited, as UIKit's tab bar keeps its pages, so coming back
//  is instant and lands where you were (tab-lag, 2026-11-16: a rebuilt tab froze the switch about half
//  a second, measured with -tab-cycle -frame-gap-log).
//

import SwiftUI

extension EnvironmentValues {
    /// Whether this tab is the one on screen. A kept tab stays in the tree off screen, so
    /// `onAppear` and `onDisappear` no longer mark a visit: `onScreen` and `task(id: tabOnScreen)` do.
    @Entry var tabOnScreen = true
}

extension View {
    /// A tab's reads on every visit: each time it comes on screen, and again when `id` changes while it
    /// is. Leaving the tab calls the work off. A tab built before its first visit reads nothing till then.
    func visitTask(id: AnyHashable? = nil, _ work: @escaping @MainActor () async -> Void) -> some View {
        modifier(VisitTask(id: id, work: work))
    }
}

private struct VisitTask: ViewModifier {
    let id: AnyHashable?
    let work: @MainActor () async -> Void
    @Environment(\.tabOnScreen) private var tabOnScreen

    func body(content: Content) -> some View {
        content.task(id: [id, AnyHashable(tabOnScreen)]) {
            guard tabOnScreen else { return }
            await work()
        }
    }
}

extension View {
    /// A tab's page in the shell's stack: on screen, off to the side it slides to, or (Reduce Motion)
    /// faded out; off screen it takes no touch, no VoiceOver, and leaves the tab bar's size alone.
    func tabPage(_ page: Tab, current: Tab, leaving: Tab?, reduceMotion: Bool) -> some View {
        let shown = page == current
        let shift: CGFloat = reduceMotion || shown ? 0 : page.rawValue < current.rawValue ? -1 : 1
        let visible = shown || page == leaving
        return self
            // The screen's width, whatever the page would like: Search's first layout asks for 1094 pt (its
            // rows' full length), and the whole shell, tab bar too, was laid out that wide for a frame.
            // At least 320: the container is 0 wide for a pass at launch, and a page that narrow asks for
            // negative sizes.
            .containerRelativeFrame(.horizontal) { length, _ in max(length, 320) }
            .environment(\.tabOnScreen, shown)
            // A pure slide, as before: only Reduce Motion's crossfade animates the fade.
            .opacity(visible ? 1 : 0)
            .transaction(value: visible) { if !reduceMotion { $0.animation = nil } }
            .visualEffect { content, proxy in content.offset(x: proxy.size.width * shift) }
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
            .transformPreference(TabBarCompactKey.self) { if !shown { $0 = false } }
            .zIndex(shown ? 1 : 0)
    }

    /// Runs `appear` when this view is on screen in the tab on screen, and `disappear` when either
    /// stops: the visit `onAppear` and `onDisappear` used to mark while a tab was rebuilt each time.
    func onScreen(appear: @escaping () -> Void, disappear: @escaping () -> Void = {}) -> some View {
        modifier(OnScreen(appear: appear, disappear: disappear))
    }
}

private struct OnScreen: ViewModifier {
    let appear: () -> Void
    let disappear: () -> Void
    @Environment(\.tabOnScreen) private var tabOnScreen
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .onAppear { appeared = true }
            .onDisappear { appeared = false }
            .onChange(of: appeared && tabOnScreen, initial: true) { was, now in
                if now { appear() } else if was { disappear() }
            }
    }
}

/// A kept tab that the shell's own changes (the tab switch above all) leave alone: it is drawn again
/// only when `key` changes, or when a model its page reads changes (Observation tracks those reads
/// here). Without it every switch drew every tab again, since each page is made with new closures.
struct KeptTab<Content: View>: View, Equatable {
    let page: Tab
    /// The shell's own state the page is made from; the models it reads need no entry.
    let key: [AnyHashable?]
    @ViewBuilder let content: () -> Content

    static func == (a: Self, b: Self) -> Bool { a.page == b.page && a.key == b.key }

    var body: some View { content() }
}

/// The tab on screen, the tabs built so far (each stays once visited) and the one sliding off.
@MainActor @Observable
final class TabSelection {
    var tab: Tab { didSet { going = tab } }
    var visited: Set<Tab> = []
    /// The tab sliding off during a switch, shown until its slide ends.
    var leaving: Tab?
    /// The tabs this account's bar shows (`Tab.bar(business:)`): an Owner's has Insights, a neighbour's not.
    @ObservationIgnored var bar: [Tab] = Tab.bar(business: false)
    /// The tab on screen, or the one a tap went to while its first page is drawn: a later tap or route takes its
    /// place, and a slide still waiting for a page gives way.
    @ObservationIgnored var going: Tab

    init(_ tab: Tab) {
        self.tab = tab
        going = tab
    }

    /// Every tab's page is made: visited, or the one on screen.
    var allBuilt: Bool { bar.allSatisfy { visited.contains($0) || $0 == tab } }

    /// The next page to make before its first tap, in the bar's order (BP app tab-lag 05): none while a tab
    /// slides or waits for its page, since making one then would stall that slide.
    func nextEarly() -> Tab? {
        guard leaving == nil, going == tab else { return nil }
        return bar.first { !visited.contains($0) && $0 != tab }
    }
}

/// When a finger last touched the screen, from a recognizer on the window that sees every touch and takes part
/// in none: it never recognizes, cancels nothing and lets every other recognizer run. A tab's page is made early
/// only after a still second, so a flick that comes between two others doesn't land on it (BP app tab-lag 05).
@MainActor
final class LastTouch: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private(set) static var at: CFTimeInterval = 0
    private static var watching = false

    /// Starts watching the app's window, once.
    static func watch() {
        guard !watching, let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        watching = true
        window.addGestureRecognizer(LastTouch())
    }

    private init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { Self.at = CACurrentMediaTime() }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { Self.at = CACurrentMediaTime() }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        Self.at = CACurrentMediaTime()
        state = .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        Self.at = CACurrentMediaTime()
        state = .failed
    }

    nonisolated func gestureRecognizer(_ g: UIGestureRecognizer,
                                       shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

/// Runs its work once the screen has been drawn `frames` more times.
@MainActor
final class AfterFrames: NSObject {
    private var left: Int
    private let work: () -> Void

    static func run(_ frames: Int, _ work: @escaping () -> Void) {
        // The link keeps its target until it is invalidated.
        CADisplayLink(target: AfterFrames(frames, work), selector: #selector(tick)).add(to: .main, forMode: .common)
    }

    private init(_ frames: Int, _ work: @escaping () -> Void) {
        left = frames
        self.work = work
    }

    @objc private func tick(_ link: CADisplayLink) {
        left -= 1
        guard left <= 0 else { return }
        link.invalidate()
        work()
    }
}

/// Reads the selection in its own body, so only what it draws follows a switch.
struct ReadTab<Content: View>: View {
    let tabs: TabSelection
    @ViewBuilder let content: (TabSelection) -> Content

    init(_ tabs: TabSelection, @ViewBuilder content: @escaping (TabSelection) -> Content) {
        self.tabs = tabs
        self.content = content
    }

    var body: some View { content(tabs) }
}
