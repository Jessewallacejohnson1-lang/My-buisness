//
//  HeartPump.swift
//  Block Party — every heart button's like: a slight pump and a burst of lines.
//
//  The approved mock's "Slight" take (BP app references/heart-pump, Jesse's yes on 2026-12-01):
//  the outline dips to 0.85, turns red and filled at the bottom of the dip, pumps to 1.15 and
//  settles, while ten lines burst out and die away as the lines in Jesse's clip do (measured
//  from its 61 frames at 60 fps). Unlike has no pump: the heart fades back to its outline.
//  Every number here is the mock's (`mock.src.html`, TAKES.slight and RAYS).
//

import SwiftUI

/// The like's timeline, in milliseconds after the tap: pure numbers, so a test pins them.
nonisolated enum HeartPump {
    /// The last line is gone by 533 ms.
    static let end: Double = 540
    /// The outline turns into the red filled heart at the bottom of the dip.
    static let fillAt: Double = 70
    /// The lines are drawn for a 20 pt heart; a heart of another size scales them with it.
    static let raysDrawnFor: CGFloat = 20
    /// Ten lines, 36° apart from straight up, long and short by turns.
    static let rayCount = 10

    enum Ease { case linear, easeOut, easeInOut }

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

    enum RayKind {
        /// The long lines, at 0°, 72°…: red.
        case long
        /// The short lines between them: pink.
        case short
    }

    /// Where a line runs, from its inner end to its outer end, in points from the heart's middle.
    struct Ray: Equatable {
        var inner: Double
        var outer: Double
        var width: Double
        var opacity: Double
    }

    private static func reach(_ kind: RayKind) -> [(ms: Double, inner: Double, outer: Double)] {
        switch kind {
        case .long: [(133, 9, 17), (283, 14.5, 22), (433, 20.5, 22.5), (533, 21.5, 22.5)]
        case .short: [(133, 11, 15), (283, 15.5, 19.5), (433, 19.5, 20.5), (533, 20, 20.5)]
        }
    }

    private static func widths(_ kind: RayKind) -> [Key] {
        switch kind {
        case .long: [Key(ms: 133, value: 2.1), Key(ms: 433, value: 1.8), Key(ms: 533, value: 0.9)]
        case .short: [Key(ms: 133, value: 1.6), Key(ms: 433, value: 1.4), Key(ms: 533, value: 0.7)]
        }
    }

    /// The lines show as the heart passes its full size (133 ms, as in the clip) and fade out by 533.
    static let rayOpacityKeys: [Key] = [
        Key(ms: 0, value: 0), Key(ms: 132, value: 0), Key(ms: 133, value: 1),
        Key(ms: 450, value: 1), Key(ms: 533, value: 0),
    ]

    static func scale(at ms: Double) -> Double { track(scaleKeys, at: ms) }

    /// 0 shows the outline, 1 the red filled heart.
    static func fill(at ms: Double) -> Double { ms >= fillAt ? 1 : 0 }

    /// A line of `kind` at `ms`, for a 20 pt heart. The first stretch eases out: the lines shoot out,
    /// then slow as they thin to dots.
    static func ray(_ kind: RayKind, at ms: Double) -> Ray {
        let points = reach(kind)
        func keys(_ value: (Double, Double, Double) -> Double) -> [Key] {
            points.enumerated().map { i, p in
                Key(ms: p.ms, value: value(p.ms, p.inner, p.outer), ease: i == 1 ? .easeOut : .linear)
            }
        }
        return Ray(inner: track(keys { _, inner, _ in inner }, at: ms),
                   outer: track(keys { _, _, outer in outer }, at: ms),
                   width: track(widths(kind), at: ms),
                   opacity: track(rayOpacityKeys, at: ms))
    }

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
        case .easeOut: 1 - pow(1 - u, 3)
        case .easeInOut: u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2
        }
    }
}

/// A heart button's mark: the outline in `tint`, red and filled once yours, pumping on a like.
/// It plays when `hearted` turns true (a tap, or a double tap on the photo above it) and fades
/// back with no pump when it turns false. Reduce Motion fades both ways.
struct HeartPumpGlyph: View {
    enum Look {
        /// The app's own drawn heart (`FeedActionGlyphView`): Town cards, Event pages, the map, the calendar.
        case drawn
        /// The plain heart on a post's row: Phosphor Bold's (BP app post-card 08), in Tabler's catalog folder.
        case tabler
    }

    let hearted: Bool
    let size: CGFloat
    var look: Look = .drawn
    /// The outline's colour at rest.
    var tint: Color = Hue.ink

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .overlay {
                if pumping { HeartBurst(ms: ms, scale: size / HeartPump.raysDrawnFor) }
            }
        } keyframes: { _ in
            // A like runs the clock from 0; anything else lands at its end, still, so a tap
            // mid-pump stops it there.
            let pumps = hearted && !reduceMotion
            KeyframeTrack {
                MoveKeyframe(pumps ? 0 : HeartPump.end)
                LinearKeyframe(HeartPump.end, duration: pumps ? HeartPump.end / 1000 : 0.001)
            }
        }
        // The tap's spring (a post's count) stays out: the heart runs its own clock,
        // and only the fade above answers to `hearted`.
        .transaction { $0.animation = nil }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var outline: some View {
        switch look {
        case .drawn: FeedActionGlyphView(glyph: .heart, size: size).foregroundStyle(tint)
        case .tabler: Image("Tabler/heart").resizable().frame(width: size, height: size).foregroundStyle(tint)
        }
    }

    @ViewBuilder private var filled: some View {
        switch look {
        case .drawn: FeedActionGlyphView(glyph: .heart, size: size, filled: true).foregroundStyle(Hue.heart)
        case .tabler: Image("Tabler/heart-filled").resizable().frame(width: size, height: size).foregroundStyle(Hue.heart)
        }
    }
}

/// The ten lines around a liking heart, at `ms` into the like. They reach past the heart's own
/// frame and take no touches.
private struct HeartBurst: View {
    let ms: Double
    let scale: CGFloat

    var body: some View {
        let side = 2 * 24 * scale
        Canvas { context, canvas in
            let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            for i in 0..<HeartPump.rayCount {
                let kind: HeartPump.RayKind = i.isMultiple(of: 2) ? .long : .short
                let ray = HeartPump.ray(kind, at: ms)
                guard ray.opacity > 0 else { continue }
                let angle = Double(i) * 2 * .pi / Double(HeartPump.rayCount)
                let width = ray.width * scale
                // Round caps add half the width at each end, so the line's ends sit where the mock's do.
                let inner = ray.inner * scale + width / 2
                let outer = max(inner + 0.01, ray.outer * scale - width / 2)
                var line = Path()
                line.move(to: CGPoint(x: middle.x + sin(angle) * inner, y: middle.y - cos(angle) * inner))
                line.addLine(to: CGPoint(x: middle.x + sin(angle) * outer, y: middle.y - cos(angle) * outer))
                context.opacity = ray.opacity
                context.stroke(line, with: .color(kind == .long ? Hue.heartBurst : Hue.heartBurstPink),
                               style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
    }
}
