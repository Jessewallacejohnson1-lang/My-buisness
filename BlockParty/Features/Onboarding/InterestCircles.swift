//
//  InterestCircles.swift
//  Block Party — "What do you love doing?" as 12 photo circles on the blue day sky (BP app onboarding 48, 67, friends 10,
//  mock v5; Reference: Jesse's "Intrests ref" clip, BP app references/onboarding-interests/circles/). One tap
//  picks a circle's whole group: a white ring and a green check. On Next the words fade, the circles gather at
//  the middle and burst out, picked ones larger, in under a second; a tap skips it, Reduce Motion has none.
//

import SwiftUI

/// Mock v5's measures at 402 pt.
private enum Metric {
    /// The question's top, and the grid's, from the top of the screen; the question 28 pt in at the left, 20 from the
    /// right (BP app onboarding 76, the mock's `.sky .head`).
    static let headingTop: CGFloat = 104
    static let headingLeft: CGFloat = 28
    static let headingRight: CGFloat = 20
    static let gridTop: CGFloat = 186
    static let side: CGFloat = 24
    static let circle: CGFloat = 92
    static let labelGap: CGFloat = 8
    static let label: CGFloat = 16
    static let rowGap: CGFloat = 22
    /// A circle's row, centre to centre.
    static let pitch: CGFloat = circle + labelGap + label + rowGap
    /// A pick's white ring inside the circle, and its check: 26 pt, 2 pt of white round it, 5 pt past the top right.
    static let ring: CGFloat = 3
    static let check: CGFloat = 26
    static let checkOut: CGFloat = 5
}

/// The burst's four moments (guessed from the Reference, cut to under a second): at rest, grown as the words go,
/// gathered at the middle, gone off the screen.
enum InterestBurst { case rest, grow, gather, out }

struct InterestCircles: View {
    /// The interests saved: a circle saves its whole group.
    @Binding var picked: [String]
    /// Set by Next: the burst plays, then `done` moves on. A tap while it plays moves on at once.
    let bursting: Bool
    let done: () -> Void
    /// What the step keeps clear under the grid: the Next pill and its slot.
    let bottomClear: CGFloat
    /// The question has typed: its line and the circles come in, one after another (BP app onboarding 76).
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool

    @State private var burst = InterestBurst.rest
    @State private var width: CGFloat = 402

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                heading
                grid
                    .padding(.top, Metric.gridTop - Metric.headingTop - headingHeight)
            }
            .padding(.top, Metric.headingTop - FollowGridMetric.scrollTop)
            .frame(maxWidth: .infinity)
        }
        // Holds still where it fits (every phone from the 6.1"); a small phone scrolls it clear of the pill.
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .scrollDisabled(burst != .rest)
        // The burst flies past the edges; at rest a small phone's scroll stays under the dashes.
        .scrollClipDisabled(burst != .rest)
        .contentMargins(.bottom, bottomClear, for: .scrollContent)
        .padding(.top, FollowGridMetric.scrollTop)
        .ignoresSafeArea(.container, edges: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // A tap anywhere while it bursts moves on at once.
        .overlay {
            if burst != .rest {
                Color.clear.contentShape(Rectangle()).onTapGesture { done() }
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: bursting) { _, now in if now { play() } }
    }

    /// The question typed on its 34 pt line, then its line, Apple's 15 on 20 pt, 4 under it (the mock's).
    private static let lineGap: CGFloat = 4
    private static let lineSize: CGFloat = 15
    private static let lineRows: CGFloat = 20
    private var headingHeight: CGFloat { TypedMetric.line + Self.lineGap + Self.lineRows }

    private var heading: some View {
        VStack(alignment: .leading, spacing: Self.lineGap) {
            TypedWords(script: TypedScript.timed(TypedScript.question(OnboardingStep.interests.question), lead: TypedScript.lead),
                       spoken: OnboardingStep.interests.question, typed: $typed, focused: $focused)
            Text("You can change these later in your profile")
                .font(.apple(Self.lineSize))
                .lineHeight(.multiple(factor: Self.lineRows / Self.lineSize))
                .foregroundStyle(Color.white.opacity(0.88))
                .typedRest(typed)
        }
        .daySkyShadow()
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: headingHeight, alignment: .topLeading)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.leading, Metric.headingLeft)
        .padding(.trailing, Metric.headingRight)
        .opacity(burst == .rest ? 1 : 0)
    }

    private var column: CGFloat { (width - Metric.side * 2) / 3 }

    /// The circles all in one stack, each at its spot, so a picked one rides over every other in the burst.
    private var grid: some View {
        let rows = (Interests.circles.count + 2) / 3
        let cell = Metric.circle + Metric.labelGap + Metric.label
        return ZStack {
            ForEach(Array(Interests.circles.enumerated()), id: \.element.id) { index, circle in
                self.cell(circle, index: index, rows: rows)
                    .typedEntrance(typed, index: index)
                    .frame(width: column, height: cell)
                    .position(x: (CGFloat(index % 3) + 0.5) * column + shift(index),
                              y: CGFloat(index / 3) * Metric.pitch + cell / 2)
            }
        }
        .frame(height: CGFloat(rows) * Metric.pitch - Metric.rowGap)
        .padding(.horizontal, Metric.side)
    }

    /// The last row sits in the middle when it isn't full: an 11th circle once sat alone on 2 (onboarding 61); 12 fill four rows (friends 10).
    private func shift(_ index: Int) -> CGFloat {
        let count = Interests.circles.count, full = count / 3 * 3
        return index >= full ? CGFloat(3 - (count - full)) * column / 2 : 0
    }

    private func cell(_ circle: InterestPick, index: Int, rows: Int) -> some View {
        let on = circle.isOn(in: picked)
        let move = burstMove(index: index, rows: rows, on: on)
        return Button {
            Haptics.light()
            picked = Interests.toggled(circle, in: picked)
        } label: {
            VStack(spacing: Metric.labelGap) {
                InterestPhotoCircle(photo: Interests.photo(circle), on: on)
                    .scaleEffect(move.scale)
                    .offset(move.offset)
                Text(circle.label)
                    .font(.apple(13, weight: .medium))
                    .foregroundStyle(Color.white)
                    .daySkyShadow()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(height: Metric.label)
                    .opacity(burst == .rest ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CirclePress())
        .disabled(burst != .rest)
        .zIndex(on ? 1 : 0)
        .accessibilityLabel(circle.label)
        .accessibilityIdentifier("interest-chip")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Where a circle is in the burst, from where it rests: the grid's middle is (0, 0).
    private func burstMove(index: Int, rows: Int, on: Bool) -> (offset: CGSize, scale: CGFloat) {
        let x = CGFloat(index % 3 - 1) * column + shift(index)
        let y = (CGFloat(index / 3) - CGFloat(rows - 1) / 2) * Metric.pitch
        switch burst {
        case .rest: return (.zero, 1)
        case .grow: return (.zero, on ? 1.16 : 1.1)
        case .gather: return (CGSize(width: -x * 0.86, height: -y * 0.86), on ? 0.55 : 0.42)
        case .out:
            // Straight out from the middle, each turned a little its own way, off the screen.
            let turn = (Double((index * 37) % 21) - 10) * .pi / 180
            let angle = (x == 0 && y == 0 ? 0 : atan2(Double(y), Double(x))) + turn
            let reach: CGFloat = 560
            return (CGSize(width: -x + reach * CGFloat(cos(angle)), height: -y + reach * CGFloat(sin(angle))),
                    on ? 1.15 : 0.7)
        }
    }

    /// Grow 0.12 s as the words fade, gather 0.24 s, then out 0.3 s, speeding up so the circles leave the screen
    /// as it ends: 0.66 s, then on. Building Follow 3 holds the main thread about 0.3 s on BP Build (2026-11-21),
    /// which froze the circles mid-burst when the move started earlier. Reduce Motion never starts it.
    private func play() {
        withAnimation(.easeOut(duration: 0.12)) { burst = .grow } completion: {
            withAnimation(.easeIn(duration: 0.24)) { burst = .gather } completion: {
                withAnimation(.easeIn(duration: 0.3)) { burst = .out } completion: { done() }
            }
        }
    }
}

extension View {
    /// White words on Interests' day sky: a soft blue shadow, 1 pt down, 3 pt blur (onboarding 67), so a cloud behind
    /// them can't swallow them.
    func daySkyShadow() -> some View { shadow(color: Hue.daySkyShadow, radius: 1.5, x: 0, y: 1) }
}

/// The press squashes the circle alone, as the Reference's does, never its label. Follow 3's circles take it too.
struct CirclePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.environment(\.circlePressed, configuration.isPressed)
    }
}

extension EnvironmentValues {
    @Entry var circlePressed = false
}

/// One photo circle: 92 pt, with a 3 pt white ring, which fades in, and the green check at its top right once picked.
private struct InterestPhotoCircle: View {
    let photo: String
    let on: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.circlePressed) private var pressed

    var body: some View {
        ZStack {
            Hue.daySkyTop
            if let image = UIImage(named: photo) {
                Image(uiImage: image).resizable().scaledToFill()
            }
        }
        .frame(width: Metric.circle, height: Metric.circle)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.white, lineWidth: on ? Metric.ring : 0))
        .overlay(alignment: .topTrailing) {
            PickCheck(on: on, side: Metric.check, glyph: 12)
                .offset(x: Metric.checkOut, y: -Metric.checkOut)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: on)
        .press(.squish, down: pressed)
        .accessibilityHidden(true)
    }
}

/// A picked circle's green check in 2 pt of white, popping .6 to 112% and back over 0.26 s (Interests and Follow 3).
struct PickCheck: View {
    let on: Bool
    let side: CGFloat
    let glyph: CGFloat
    /// The 2 pt round it: white, or the ground's own colour where the check is cut out of it (a contact bubble's).
    var ring = Color.white

    @State private var pop: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().fill(Hue.pickCheck)
            Circle().strokeBorder(ring, lineWidth: 2)
            Image(systemName: "checkmark")
                .font(.glyph(glyph, weight: .bold))
                .foregroundStyle(Color.white)
        }
        .frame(width: side, height: side)
        .scaleEffect(on ? pop : 0.6)
        .opacity(on ? 1 : 0)
        .onChange(of: on) { _, now in
            guard now, !reduceMotion else { return }
            pop = 0.6
            withAnimation(.easeOut(duration: 0.156)) { pop = 1.12 } completion: {
                withAnimation(.easeOut(duration: 0.104)) { pop = 1 }
            }
        }
    }
}
