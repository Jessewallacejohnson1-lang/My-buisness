//
//  TownFirstVisit.swift
//  Block Party — Town's first-visit page (BP app intro-sheets 02, `references/town-first-visit/SPEC.md` round 5):
//  the first time Town opens after sign-up, Town goes dark and the day's real Event of the day stays lit where it
//  lies, pushed in a little, with "Event of the day" over it, a hand-drawn arrow, yellow lines at two corners, one
//  line about the scroll and Got it. Once, for an account made on this phone. Whatnot's "Tap on a show to start
//  shopping" is the Reference. Nothing types (Jesse, 2026-12-30: "no text type animation"), and the whole Event stays
//  bright on every phone ("we want the intier photo card bright").
//
//  Three parts: the rule for where things sit (`FirstVisitLayout`), what the poster and the page share
//  (`TownFirstVisit`), and the page (`TownFirstVisitPage`), which the shell lays over the tabs.
//

import SwiftUI

/// Where the lit Event and the line sit, from the Event's real frame on screen and the phone's size.
nonisolated struct FirstVisitLayout: Equatable {
    /// GUESSED, with no Reference (SPEC round 5): the push, the Event's top moving down, the room over the line.
    static let push: CGFloat = 0.92
    static let drop: CGFloat = 18
    static let gap: CGFloat = 24
    /// Under this the Event is too small to read, so nothing shows (GUESSED).
    static let smallest: CGFloat = 0.4
    /// "Event of the day", from its top to the lit Event's top.
    static let titleUp: CGFloat = 64
    /// The line's two lines at 21 pt, the gap under it, and Got it where sign-up's Next sits: 58 pt up.
    static let words: CGFloat = 42
    static let wordsGap: CGFloat = 18
    static let buttonUp: CGFloat = 58
    /// `OnboardingNextBar.height`.
    static let button: CGFloat = 48
    /// The rest of Town, at Whatnot's 19% of its light.
    static let dim = 0.81

    /// How far the Event is pushed in, about its top middle.
    let scale: CGFloat
    /// The Event as it shows: whole, and `gap` or more above the line.
    let lit: CGRect
    /// The line's top.
    let wordsTop: CGFloat

    /// Nil when nothing should show: no Event on screen, Town off its top (the title would sit under the clock), or
    /// an Event that would have to shrink past reading.
    init?(event: CGRect, screen: CGSize, safeTop: CGFloat, words: CGFloat = FirstVisitLayout.words) {
        guard event.width > 0, event.height > 0, event.minX >= 0, event.maxX <= screen.width else { return nil }
        let wordsTop = screen.height - Self.buttonUp - Self.button - Self.wordsGap - words
        let top = event.minY + Self.drop
        let scale = min(Self.push, (wordsTop - Self.gap - top) / event.height)
        guard scale >= Self.smallest, top - Self.titleUp >= safeTop else { return nil }
        self.scale = scale
        self.wordsTop = wordsTop
        lit = CGRect(x: event.midX - event.width * scale / 2, y: top, width: event.width * scale, height: event.height * scale)
    }

    /// The arrow, from under the title to the end of the Event's own chip, then its head. The agent's placeholder:
    /// Jesse draws the final one.
    var arrow: Path {
        let start = CGPoint(x: lit.midX + 44, y: lit.minY - 37)
        // The chip: 14 pt in, 30 tall, and about 150 pt to its end with "Event of the day" on it.
        let tip = CGPoint(x: lit.minX + 150 * scale, y: lit.minY + 29 * scale)
        let turn = CGPoint(x: start.x - 15, y: start.y + 26)
        var path = Path()
        path.move(to: start)
        path.addCurve(to: CGPoint(x: start.x - 6, y: start.y + 38), control1: CGPoint(x: start.x + 3, y: start.y + 14),
                      control2: CGPoint(x: start.x + 1, y: start.y + 28))
        path.addLine(to: turn)
        path.addCurve(to: tip, control1: CGPoint(x: turn.x - 8, y: turn.y + 15),
                      control2: CGPoint(x: turn.x - (start.x - tip.x) * 0.45, y: tip.y - 7))
        path.move(to: tip)
        path.addLine(to: CGPoint(x: tip.x + 13, y: tip.y - 10))
        path.move(to: tip)
        path.addLine(to: CGPoint(x: tip.x + 14, y: tip.y + 5))
        return path
    }

    /// The yellow lines at the Event's top left and bottom right corners. The agent's placeholder too.
    var sparks: Path {
        var path = Path()
        for (corner, way) in [(CGPoint(x: lit.minX, y: lit.minY), CGFloat(1)), (CGPoint(x: lit.maxX, y: lit.maxY), -1)] {
            for (from, by) in [(CGPoint(x: -9, y: 3), CGPoint(x: -12, y: -4)), (CGPoint(x: -6, y: -6), CGPoint(x: -9, y: -10)),
                               (CGPoint(x: 3, y: -9), CGPoint(x: -3, y: -13))] {
                let start = CGPoint(x: corner.x + from.x * way, y: corner.y + from.y * way)
                path.move(to: start)
                path.addLine(to: CGPoint(x: start.x + by.x * way, y: start.y + by.y * way))
            }
        }
        return path
    }
}

/// What the Event of the day's poster and the page share: the poster says where it is, the page says when it is up.
@Observable
final class TownFirstVisit {
    /// The page is up, with the Event lit here.
    private(set) var layout: FirstVisitLayout?
    /// The poster reports its frame: from the first open until the page closes or gives up.
    @ObservationIgnored private(set) var watching: Bool
    @ObservationIgnored private var seen: (frame: CGRect, at: ContinuousClock.Instant)?
    /// The poster's picture is in (or it has none, or it failed): the page never lights an empty poster.
    @ObservationIgnored private var pictureIn = false

    init(watching: Bool = true) { self.watching = watching }

    /// The poster's frame on screen. Not while the page is up: its own push would move it.
    func saw(_ frame: CGRect) {
        guard watching, layout == nil else { return }
        seen = (frame, .now)
    }

    /// The poster's picture came in, or went: held still counts from here.
    func picture(in shown: Bool) {
        guard watching, layout == nil else { return }
        pictureIn = shown
        if shown, let seen { self.seen = (seen.frame, .now) }
    }

    /// Waits for the Event of the day to hold still on Town, then brings the page up. False when it never did: no
    /// Event of the day in this feed, a page or another tab over Town, or Town off its top.
    func watch(for wait: Duration = .seconds(8), still: Duration = .milliseconds(400), reduceMotion: Bool = false,
               ready: () -> Bool, layout make: (CGRect) -> FirstVisitLayout?) async -> Bool {
        let end = ContinuousClock.now + wait
        while ContinuousClock.now < end, !Task.isCancelled {
            if ready(), pictureIn, let seen, ContinuousClock.now - seen.at >= still, let made = make(seen.frame) {
                withAnimation(reduceMotion ? nil : Motion.smooth) { layout = made }
                return true
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    /// Got it, or it gave up: the Event springs back, and the poster reports nothing more.
    func close(reduceMotion: Bool = false) {
        watching = false
        seen = nil
        withAnimation(reduceMotion ? nil : Motion.card) { layout = nil }
    }
}

/// On the Event of the day's poster in the Town feed: it says where it is while the page may still come up, and is
/// pushed in while it is up. One chain whatever the state, so the poster is never built again.
struct FirstVisitPoster: ViewModifier {
    @Environment(TownFirstVisit.self) private var visit: TownFirstVisit?

    func body(content: Content) -> some View {
        let layout = visit?.layout
        // Read here, not in the closure: it runs off the main actor. A close sets both, so this is never stale.
        let watching = visit?.watching == true
        content
            .onGeometryChange(for: CGRect.self) { proxy in
                watching ? proxy.frame(in: .global) : .zero
            } action: { [visit] frame in
                if frame != .zero { visit?.saw(frame) }
            }
            .scaleEffect(layout?.scale ?? 1, anchor: .top)
            .offset(y: layout == nil ? 0 : FirstVisitLayout.drop)
    }
}

/// The page, over the tabs and their bar. It draws nothing until the Event of the day holds still on Town.
struct TownFirstVisitPage: View {
    let visit: TownFirstVisit
    /// Town is on screen at its root, the launch over, nothing over it.
    let ready: () -> Bool
    /// Town is the tab with no page pushed: a sheet may be over it. Town holds the clock again then.
    let onTown: () -> Bool
    /// The color picked in sign-up, for Got it.
    let color: OnboardingColor?
    /// Got it, or it gave up: the welcome drops.
    let done: () -> Void

    static let title = "Event of the day"
    static let line = "Scroll to find events, local news\nand neighbors' posts"

    /// The line's height at this text size, so the Event ends above it.
    @State private var words = FirstVisitLayout.words
    /// Got it is in the tree: after the dark has faded in, since glass ignores opacity (swift-traps).
    @State private var buttonUp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Measured before the page shows.
                lineText.hidden().padding(.horizontal, TypedMetric.side)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { words = $0 }
                if let layout = visit.layout {
                    page(layout, in: geo.size).transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .task { await run(on: geo.size) }
        }
        .ignoresSafeArea()
        // The typed pages' cap, so the line keeps to a few lines.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var lineText: some View {
        Text(Self.line)
            .font(.displaySemi(18))
            .lineHeight(.multiple(factor: 21.0 / 18))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func page(_ layout: FirstVisitLayout, in size: CGSize) -> some View {
        dark(layout, in: size)
            // Every touch is the page's: Town under it holds still.
            .contentShape(Rectangle())
            .overlay { layout.arrow.stroke(.white, style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round)) }
            .overlay { layout.sparks.stroke(Hue.brandDisc, style: StrokeStyle(lineWidth: 4, lineCap: .round)) }
            .overlay(alignment: .top) {
                Text(Self.title)
                    .font(.displaySemi(18))
                    .lineLimit(1)
                    .padding(.top, layout.lit.minY - FirstVisitLayout.titleUp)
                    .accessibilityAddTraits(.isHeader)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: FirstVisitLayout.wordsGap) {
                    lineText.padding(.horizontal, TypedMetric.side - TypedMetric.pillSide)
                    ZStack {
                        if buttonUp {
                            OnboardingNextBar(title: "Got it", glass: true, color: color, id: "town-first-visit-got-it",
                                              action: gotIt)
                                .transition(reduceMotion ? .opacity : .offset(y: TypedMetric.rise).combined(with: .opacity))
                        }
                    }
                    .frame(height: FirstVisitLayout.button)
                }
                .padding(.horizontal, TypedMetric.pillSide)
                .padding(.bottom, FirstVisitLayout.buttonUp)
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityIdentifier("town-first-visit")
    }

    /// Town at 19% of its light, plain black over its top bar and under the line, and the Event cut out of all of it:
    /// the black is under the Event, never over it.
    private func dark(_ layout: FirstVisitLayout, in size: CGSize) -> some View {
        let ground = Hue.typedGround
        let height = max(size.height, 1)
        let top = layout.lit.minY
        let foot = max(layout.wordsTop - 88, top)
        return ZStack(alignment: .topLeading) {
            ground.opacity(FirstVisitLayout.dim)
            LinearGradient(stops: [.init(color: ground, location: 0),
                                   .init(color: ground, location: (top - 34) / height),
                                   .init(color: ground.opacity(0), location: (top - 2) / height),
                                   .init(color: ground.opacity(0), location: foot / height),
                                   .init(color: ground, location: (foot + 84) / height),
                                   .init(color: ground, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            RoundedRectangle(cornerRadius: Radius.poster * layout.scale, style: .continuous)
                .frame(width: layout.lit.width, height: layout.lit.height)
                .offset(x: layout.lit.minX, y: layout.lit.minY)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
    }

    private func run(on screen: CGSize) async {
        let up = await visit.watch(reduceMotion: reduceMotion, ready: ready) {
            FirstVisitLayout(event: $0, screen: screen, safeTop: HelloDropView.safeTop, words: words)
        }
        guard up else {
            if !Task.isCancelled { leave() }
            return
        }
        // Over the black the clock inks itself white once Town lets go of it (`AppearanceStore.holdsClock`).
        AppearanceStore.shared.holdClock("town", false)
        try? await Task.sleep(for: .seconds(0.35))
        withAnimation(reduceMotion ? nil : Motion.outQuint(TypedMetric.riseTime)) { buttonUp = true }
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        // A link or an alert opened a page under it: it goes, and the page shows.
        while visit.layout != nil, !Task.isCancelled {
            if !ready() { leave() }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    /// Town is still under it.
    private func gotIt() { leave() }

    /// Down for good. Got it leaves at once, not with the fade: glass ignores opacity.
    private func leave() {
        let wasUp = visit.layout != nil
        // A sheet came over it: Town is still under, and holds the clock black again. A pushed page or another tab
        // took Town's hold with it.
        if wasUp, onTown() { AppearanceStore.shared.holdClock("town", true) }
        buttonUp = false
        visit.close(reduceMotion: reduceMotion)
        guard wasUp else { return done() }
        // The welcome drops once the Event is back in its place.
        Task {
            try? await Task.sleep(for: .seconds(0.4))
            done()
        }
    }
}

/// Town's first-visit page as onboarding owes it, handed to the shell (`OnboardingStore.firstVisitOwed`).
struct FirstVisitAsk {
    /// A sign-up finished on this phone, and the page has not shown: the poster says where it is.
    var owed = false
    /// Nothing is in its way (a business's setup has closed): the page waits for Town.
    var next = false
    /// The color picked in sign-up.
    var color: OnboardingColor?
    var seen: () -> Void = {}
}
