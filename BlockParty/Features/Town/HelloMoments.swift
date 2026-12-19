//
//  HelloMoments.swift
//  Block Party — the green tick (the bell's row for your own Event or post with no picture), the Post button's
//  swell, and the confetti. Firsts and milestones left the app (BP app backlog 82, Jesse 2026-12-19: "i dont want it").
//

import CoreHaptics
import SwiftUI
import UIKit

// MARK: - The tick

/// The check's two strokes, in a unit square.
private struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.55))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}

/// A chunky green ball: its ring draws clockwise from 12 o'clock, it fills with a small pop,
/// then a black check strokes across. `stage` 0 shows nothing, 3 the finished tick.
struct HelloTick: View {
    let stage: Int
    static let size: CGFloat = 38

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: stage >= 1 ? 1 : 0)
                .stroke(Hue.now, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(2.5)
            Circle()
                .fill(Hue.now)
                // Lit from above and a darker rim below, so it reads as a ball, not a dot.
                .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.32), .clear],
                                                      startPoint: .top, endPoint: .center)))
                .overlay(Circle().strokeBorder(.black.opacity(0.14), lineWidth: 2))
                .scaleEffect(stage >= 2 ? 1 : 0.82)
                .opacity(stage >= 2 ? 1 : 0)
            CheckShape()
                .trim(from: 0, to: stage >= 3 ? 1 : 0)
                .stroke(Hue.ink.onLightCanvas, style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                .frame(width: 15, height: 11)
                .offset(y: 0.5)
        }
        .frame(width: Self.size, height: Self.size)
        .accessibilityHidden(true)
    }
}

/// Duolingo's feel: one smooth rise under the ring, then a crisp click as the check lands.
enum TickHaptics {
    private static var engine: CHHapticEngine?

    /// The Post button's check coming in (BP app backlog 64): one smooth swell and no click, soft (sharpness 0.15),
    /// rising from 0.3 to 0.75 and fading to nothing over 0.35 s (Jesse: "smooth"; values guessed, his yes).
    static func swell() {
        run(fallback: { Haptics.light() }) {
            let hum = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15),
            ], relativeTime: 0, duration: 0.35)
            let rise = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
                .init(relativeTime: 0, value: 0.3),
                .init(relativeTime: 0.21, value: 0.75),
                .init(relativeTime: 0.35, value: 0),
            ], relativeTime: 0)
            return try CHHapticPattern(events: [hum], parameterCurves: [rise])
        }
    }

    /// Plays a pattern on the one engine, made the first time; `fallback` when it can't.
    private static func run(fallback: @MainActor () -> Void, _ pattern: () throws -> CHHapticPattern) {
        guard !ProcessInfo.processInfo.isLowPowerModeEnabled,
              CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            if engine == nil {
                let made = try CHHapticEngine()
                made.isAutoShutdownEnabled = true
                engine = made
            }
            try engine?.start()
            try engine?.makePlayer(with: pattern()).start(atTime: CHHapticTimeImmediate)
        } catch {
            fallback()
        }
    }
}

// MARK: - Confetti

/// One burst of flat pieces falling across the screen, about 70% BP yellow and 30% black.
/// Touches pass through it. Each new `burst` value fires once.
struct HelloConfetti: UIViewRepresentable {
    let burst: Int
    /// A team's colours, in equal shares; empty for BP's yellow and black.
    var colors: [UInt32] = []
    /// One point the pieces fly out of, in this view's points: onboarding's Done island (24).
    /// nil: a line across the top of the screen.
    var from: CGPoint? = nil

    func makeUIView(context: Context) -> ConfettiView { ConfettiView() }

    func updateUIView(_ view: ConfettiView, context: Context) {
        view.from = from
        guard burst != view.fired else { return }
        view.fired = burst
        if burst > 0 { view.fire(colors.map { UIColor(Color(hex: $0)) }) }
    }

    final class ConfettiView: UIView {
        var fired = 0
        var from: CGPoint? { didSet { setNeedsLayout() } }
        private let emitter = CAEmitterLayer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            emitter.birthRate = 0
            layer.addSublayer(emitter)
        }

        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            emitter.frame = bounds
            if let from {
                emitter.emitterShape = .point
                emitter.emitterPosition = from
                emitter.emitterSize = .zero
            } else {
                emitter.emitterShape = .line
                emitter.emitterPosition = CGPoint(x: bounds.midX, y: -20)
                emitter.emitterSize = CGSize(width: bounds.width, height: 1)
            }
        }

        func fire(_ team: [UIColor] = []) {
            let yellow = UIColor(Hue.brandDisc)
            let ink = UIColor(Hue.ink.onLightCanvas)
            // 7 yellow to 3 black, by birth rate; a team's colours share 10 evenly.
            let shares: [(UIColor, Int)] = team.isEmpty ? [(yellow, 7), (ink, 3)]
                : team.map { ($0, max(1, 10 / team.count)) }
            emitter.emitterCells = shares.flatMap { color, share in
                [Self.piece(round: false), Self.piece(round: true)].map { image in
                    let cell = CAEmitterCell()
                    cell.contents = image.cgImage
                    cell.contentsScale = image.scale
                    cell.color = color.cgColor
                    cell.birthRate = Float(share) * 25
                    cell.lifetime = 5
                    cell.velocity = 170
                    cell.velocityRange = 90
                    // From a point, out both sides and down (the half turn under it); from the top
                    // line, a narrow fan.
                    cell.emissionLongitude = from == nil ? .pi : .pi / 2
                    cell.emissionRange = from == nil ? .pi / 5 : .pi / 2
                    cell.yAcceleration = 260
                    cell.spin = 3.5
                    cell.spinRange = 5
                    cell.scale = 1
                    cell.scaleRange = 0.3
                    return cell
                }
            }
            emitter.beginTime = CACurrentMediaTime()
            emitter.birthRate = 1
            // About 1.5 s of falling from a short release, ~180 pieces.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { [weak self] in
                self?.emitter.birthRate = 0
            }
        }

        /// A white piece the cell tints: a 7 × 11 pt strip, or a 6 pt dot.
        private static func piece(round: Bool) -> UIImage {
            let size = round ? CGSize(width: 6, height: 6) : CGSize(width: 7, height: 11)
            return UIGraphicsImageRenderer(size: size).image { _ in
                UIColor.white.setFill()
                let rect = CGRect(origin: .zero, size: size)
                (round ? UIBezierPath(ovalIn: rect) : UIBezierPath(rect: rect)).fill()
            }
        }
    }
}
