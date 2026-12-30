//
//  HeartPump.swift
//  Block Party — every heart button's like: a slight pump, and small hearts that float up.
//
//  The heart is the approved mock's "Slight" take (BP app references/heart-pump, Jesse's yes on
//  2026-12-01): the outline dips to 0.85, turns red and filled at the bottom of the dip, pumps to
//  1.15 and settles. In place of the ten lines that once burst out, two or three red hearts float
//  up from it (`HeartFloat`, BP app references/heart-float, Jesse's yes on 2026-12-28: "Hearts,
//  our pump"). Unlike has no pump and sends no hearts: the heart fades back to its outline.
//

import SwiftUI

/// The like's timeline, in milliseconds after the tap: pure numbers, so a test pins them.
nonisolated enum HeartPump {
    /// The pump has settled by 460 ms; the clock stops here.
    static let end: Double = 540
    /// The outline turns into the red filled heart at the bottom of the dip.
    static let fillAt: Double = 70

    enum Ease { case linear, easeInOut }

    struct Key {
        let ms: Double
        let value: Double
        var ease: Ease = .linear
    }

    /// The heart's size: dip, pump, a small settle.
    static let scaleKeys: [Key] = [
        Key(ms: 0, value: 1),
        Key(ms: 70, value: 0.85, ease: .easeInOut),
        Key(ms: 200, value: 1.15, ease: .easeInOut),
        Key(ms: 340, value: 0.98, ease: .easeInOut),
        Key(ms: 460, value: 1, ease: .easeInOut),
    ]

    static func scale(at ms: Double) -> Double { track(scaleKeys, at: ms) }

    /// 0 shows the outline, 1 the red filled heart.
    static func fill(at ms: Double) -> Double { ms >= fillAt ? 1 : 0 }

    static func track(_ keys: [Key], at ms: Double) -> Double {
        guard let first = keys.first, ms > first.ms else { return keys.first?.value ?? 0 }
        for (previous, key) in zip(keys, keys.dropFirst()) where ms <= key.ms {
            let u = key.ms == previous.ms ? 1 : (ms - previous.ms) / (key.ms - previous.ms)
            return previous.value + (key.value - previous.value) * eased(u, key.ease)
        }
        return keys[keys.count - 1].value
    }

    private static func eased(_ u: Double, _ ease: Ease) -> Double {
        switch ease {
        case .linear: u
        case .easeInOut: u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2
        }
    }
}

/// A heart button's mark: the outline in `tint`, red and filled once yours, pumping on a like
/// while small hearts float up from it. It plays when `hearted` turns true (a tap, or a double tap
/// on the photo above it) and fades back with no pump and no hearts when it turns false. Reduce
/// Motion fades both ways and sends no hearts.
struct HeartPumpGlyph: View {
    enum Look {
        /// The app's own drawn heart (`FeedActionGlyphView`): Town cards, Event pages, the map, the calendar.
        case drawn
        /// Tabler's plain heart on a post's row (post-card 01).
        case tabler
    }

    let hearted: Bool
    let size: CGFloat
    var look: Look = .drawn
    /// The outline's colour at rest.
    var tint: Color = Hue.ink

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The likes whose hearts are still in the air: a second like starts its own set and the first finishes.
    @State private var flights: [HeartFlight] = []
    /// Likes so far, so each takes the next of the clip's four.
    @State private var likes = 0

    var body: some View {
        KeyframeAnimator(initialValue: HeartPump.end, trigger: hearted) { ms in
            let pumping = hearted && !reduceMotion && ms < HeartPump.end
            let fill = pumping ? HeartPump.fill(at: ms) : (hearted ? 1 : 0)
            ZStack {
                outline.opacity(1 - fill)
                filled.opacity(fill)
            }
            // A like swaps at the dip's bottom with no fade; an unlike fades back.
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : hearted ? nil : .easeOut(duration: 0.12),
                       value: hearted)
            .scaleEffect(pumping ? HeartPump.scale(at: ms) : 1)
        } keyframes: { _ in
            // A like runs the clock from 0; anything else lands at its end, still, so a tap
            // mid-pump stops it there.
            let pumps = hearted && !reduceMotion
            KeyframeTrack {
                MoveKeyframe(pumps ? 0 : HeartPump.end)
                LinearKeyframe(HeartPump.end, duration: pumps ? HeartPump.end / 1000 : 0.001)
            }
        }
        .frame(width: size, height: size)
        // The hearts float outside the pump, from the heart's middle, over what is above.
        .overlay { HeartFlights(flights: flights, size: size, look: look) }
        // The tap's spring (a post's count) stays out: the heart runs its own clock,
        // and only the fade above answers to `hearted`.
        .transaction { $0.animation = nil }
        .onChange(of: hearted) { _, liked in
            guard liked, !reduceMotion else { return }
            flights.append(HeartFlight(hearts: HeartFloat.like(after: likes), start: .now))
            likes += 1
        }
        // Once the newest set has landed every set has: they all end 787 ms after their tap.
        .task(id: likes) {
            guard let newest = flights.last else { return }
            let left = newest.start.addingTimeInterval(newest.end / 1000).timeIntervalSinceNow
            guard (try? await Task.sleep(for: .seconds(max(0, left) + 0.05))) != nil else { return }
            flights.removeAll { $0.start <= newest.start }
        }
        // Over the count beside it on a post's row, too.
        .zIndex(1)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var outline: some View {
        switch look {
        case .drawn: FeedActionGlyphView(glyph: .heart, size: size).foregroundStyle(tint)
        case .tabler: Image("Tabler/heart").resizable().frame(width: size, height: size).foregroundStyle(tint)
        }
    }

    private var filled: some View { Self.filled(look, size: size) }

    /// The red filled heart: the liked button's, and every floating heart's.
    @ViewBuilder static func filled(_ look: Look, size: CGFloat) -> some View {
        switch look {
        case .drawn: FeedActionGlyphView(glyph: .heart, size: size, filled: true).foregroundStyle(Hue.heart)
        case .tabler: Image("Tabler/heart-filled").resizable().frame(width: size, height: size).foregroundStyle(Hue.heart)
        }
    }
}

/// One like's floating hearts, and when it was tapped.
nonisolated struct HeartFlight {
    let hearts: [HeartFloat.Heart]
    let start: Date
    /// Milliseconds from the tap until its last heart is gone.
    var end: Double { HeartFloat.waitMs + HeartFloat.end(of: hearts) }
}

/// The floating hearts of every like still in the air, drawn from the button heart's middle. They reach
/// far past the heart's frame and take no touches; the clock stops once none is left.
private struct HeartFlights: View {
    let flights: [HeartFlight]
    let size: CGFloat
    let look: HeartPumpGlyph.Look

    var body: some View {
        // Room for the highest heart (4.17 widths up) at its full 1.36, and the widest (0.9 to a side).
        let box = CGSize(width: size * 4, height: size * 10)
        let unit = size * (look == .drawn ? HeartFloat.drawnRed : HeartFloat.tablerRed)
        TimelineView(.animation(paused: flights.isEmpty)) { timeline in
            Canvas { context, canvas in
                guard let heart = context.resolveSymbol(id: 0) else { return }
                let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                for flight in flights {
                    let ms = timeline.date.timeIntervalSince(flight.start) * 1000 - HeartFloat.waitMs
                    for one in flight.hearts {
                        guard let p = HeartFloat.point(of: one, at: ms) else { continue }
                        var c = context
                        c.translateBy(x: middle.x + p.dx * unit, y: middle.y + p.dy * unit)
                        c.rotate(by: .degrees(p.tilt))
                        c.scaleBy(x: p.size, y: p.size)
                        c.draw(heart, at: .zero)
                    }
                }
            } symbols: {
                HeartPumpGlyph.filled(look, size: size).tag(0)
            }
        }
        .frame(width: box.width, height: box.height)
        // A paused clock keeps its last frame: nothing shows once every heart has landed.
        .opacity(flights.isEmpty ? 0 : 1)
        .allowsHitTesting(false)
    }
}
