//
//  OnboardingChrome.swift
//  Block Party — the pieces every onboarding question screen shares, in Luma's look (BP app
//  onboarding 34, mock v8): the pale grey canvas, the back chevron, the icon circle over the question,
//  the one Next pill, the grey field box. The Big art look (onboarding 43, mock v2) is arriving a step
//  at a time: its dashes track every step, and Profile, Birthday and Find your friends wear its colour, large drawing,
//  centred question and white boxes. `OnboardingFlow` owns where they sit; the steps draw none of them.
//  Edit Profile's interests take the same Next pill.
//

import SwiftUI

/// The Big art look's measures (BP app onboarding 43, mock v2 `.phone`, `.screen`, `.pic`).
enum BigArt {
    /// A step's colour is solid this far down the screen, and has faded into the canvas by `fadeEnd`.
    static let solid: CGFloat = 150
    static let fadeEnd: CGFloat = 440
    /// The drawing's row starts 104 pt down and is 128 pt tall.
    static let top: CGFloat = 104
    static let row: CGFloat = 128
    /// A phone under `shortScreen` tall (the iPhone SE's 667) has no home bar, and its typed pages start higher.
    static let shortScreen: CGFloat = 700
    /// The colour glides to the next step's, and a dash fills, over the mock's 420 ms out-quint.
    static let glide: Animation = Motion.outQuint(0.42)
}

/// Hinge's grey fade, behind Phone and its code (onboarding 44, 45).
struct OnboardingHingeFade: View {
    var body: some View {
        LinearGradient(stops: Hue.hingeFade.map { .init(color: $0.color, location: $0.y / 874) },
                       startPoint: .top, endPoint: .bottom)
            .accessibilityHidden(true)
    }
}

/// What lies behind every onboarding screen after the Welcome: the app's white (BP app backlog 46; Luma's pale grey,
/// mock v8 `--canvas`, before). A step in the Big art look passes its colour: solid for the top 150 pt, then fading
/// into the white by 440 pt.
struct OnboardingBackdrop: View {
    var tint: Color? = nil
    /// Interests' blue day sky over everything (onboarding 48, 67): fades in and out as the step comes and goes.
    var deep = false
    /// Follow 3's night over that (onboarding 50).
    var night = false
    /// Plain white over the rest as they come and go: Log in, Create account and Forgot password, the Name and Photo
    /// steps and the business page (BP app launch-ready 30; Hinge's grey fade before).
    var white = false
    /// The typed pages' black over everything (BP app onboarding 73): `typedTint`, the picked color or BP yellow, at
    /// 17% rising from 35% down the screen to the bottom.
    var typed = false
    var typedTint = Hue.brandDisc

    var body: some View {
        ZStack(alignment: .top) {
            Hue.onboardingCanvas
            // One colour under a still mask, so a move between steps glides the colour alone.
            (tint ?? Hue.onboardingCanvas)
                .frame(height: BigArt.fadeEnd)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: BigArt.solid / BigArt.fadeEnd),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
            OnboardingDaySky(drifting: deep).opacity(deep ? 1 : 0)
            // Mock v5: the top colour to 32% down, then into the bottom one.
            sky(Hue.nightTop, Hue.nightBottom).opacity(night ? 1 : 0)
            // White in the dark too, as Hinge's fade was: these screens' words and boxes are the light ones.
            Hue.hingeWhite.opacity(white ? 1 : 0)
            // One colour under a still mask, so a pick glides the colour alone.
            ZStack {
                Hue.typedGround
                typedTint
                    .opacity(TypedMetric.fadeStrength)
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: TypedMetric.fadeFrom),
                                               .init(color: .black, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }
            .opacity(typed ? 1 : 0)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func sky(_ top: Color, _ bottom: Color) -> some View {
        LinearGradient(stops: [.init(color: top, location: 0), .init(color: top, location: 0.32),
                               .init(color: bottom, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// Interests' blue day sky (BP app onboarding 67, Jesse's sky A and motion 2, Drift with depth): a three-stop gradient
/// with one bank of real clouds low and to the right, 482 x 174 pt on a 402 pt screen, its left edge 40 pt off the
/// screen's, resting on the bottom edge; other widths scale it. The bank is two copies under opposite masks: the far top
/// drifts 12 pt each way over 70 s, the near bottom 26 pt over 44 s, eased in and out, from the centre, on under Follow 3's
/// night so nothing jumps as it fades. Reduce Motion, and any time the sky is gone, hold both still at the centre.
struct OnboardingDaySky: View {
    var drifting = true

    @State private var far: CGFloat = 0
    @State private var near: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let width: CGFloat = 402
    private static let clouds = CGSize(width: 482, height: 174)
    private static let left: CGFloat = -40
    /// Clouds: Thomas Bresson, Wikimedia Commons, CC BY 3.0 (credited on the Photo credits page).
    private static let image = "InterestClouds"

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / Self.width
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [Hue.daySkyTop, Hue.daySkyMiddle, Hue.daySkyBottom],
                               startPoint: .top, endPoint: .bottom)
                ZStack {
                    bank(scale: scale, from: 0.25, to: 0.6, far: true).offset(x: far * scale)
                    bank(scale: scale, from: 0.25, to: 0.6, far: false).offset(x: near * scale)
                }
                .offset(x: Self.left * scale)
            }
        }
        .allowsHitTesting(false)
        .onAppear { drift(drifting && !reduceMotion) }
        .onChange(of: drifting && !reduceMotion) { _, on in drift(on) }
    }

    /// From the centre out to one side, then side to side forever, eased at each end; or still at the centre.
    private func drift(_ on: Bool) {
        withTransaction(Transaction(animation: nil)) { far = 0; near = 0 }
        guard on else { return }
        sway($far, reach: 12, each: 70)
        sway($near, reach: 26, each: 44)
    }

    private func sway(_ layer: Binding<CGFloat>, reach: CGFloat, each: TimeInterval) {
        withAnimation(.easeOut(duration: each / 2)) { layer.wrappedValue = reach } completion: {
            withAnimation(.easeInOut(duration: each).repeatForever(autoreverses: true)) { layer.wrappedValue = -reach }
        }
    }

    /// The far copy shows the bank's top (solid to `from`, gone by `to`), the near one its bottom (the reverse).
    private func bank(scale: CGFloat, from: CGFloat, to: CGFloat, far: Bool) -> some View {
        Image(Self.image)
            .resizable()
            .frame(width: Self.clouds.width * scale, height: Self.clouds.height * scale)
            .mask {
                LinearGradient(stops: [.init(color: far ? .black : .clear, location: from),
                                       .init(color: far ? .clear : .black, location: to)],
                               startPoint: .top, endPoint: .bottom)
            }
    }
}

/// Where a scrolling step meets the top row: the colour behind it fading out over 16 pt.
struct OnboardingScrollEdge: View {
    var color = Hue.onboardingCanvas
    var top = FollowGridMetric.scrollTop
    var body: some View {
        LinearGradient(colors: [color, color.opacity(0)], startPoint: .top, endPoint: .bottom)
            .frame(height: 16)
            .padding(.top, top)
            .allowsHitTesting(false)
    }
}

/// The back chevron at the top left of every question step: Luma's thin ink chevron, 44 pt to tap,
/// sinking under the finger.
struct OnboardingBackChevron: View {
    /// White on Interests' deep backdrop (onboarding 48).
    var color = Hue.ink
    let action: () -> Void
    var body: some View {
        Button(action: { Haptics.selection(); action() }) {
            Image(systemName: "chevron.left")
                .font(.glyph(20, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Back")
    }
}

/// One dash for each step (BP app onboarding 43, mock v2 `.dash`; Posh's tracker): 4 pt tall, 4 pt
/// apart, ink on a track of ink at 14%. This step's dash fills from its start over 0.42 s as the step
/// arrives, and the next one empties on Back. Reduce Motion changes them at once.
struct OnboardingProgressBar: View {
    /// 1 to `total`.
    let index: Int
    let total: Int
    /// White on a white track at 28%, over Interests' deep backdrop (onboarding 48, mock v5 `.dash`).
    var deep = false

    static let height: CGFloat = 4
    static let gap: CGFloat = 4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Self.gap) {
            ForEach(1...max(total, 1), id: \.self) { dash in
                Capsule()
                    .fill(deep ? Hue.deepTrack : Hue.ink.opacity(0.14))
                    .overlay {
                        Capsule().fill(deep ? Color.white : Hue.ink)
                            .scaleEffect(x: dash <= index ? 1 : 0, anchor: .leading)
                    }
                    .clipShape(Capsule())
            }
        }
        .frame(height: Self.height)
        .animation(reduceMotion ? nil : BigArt.glide, value: index)
        .animation(reduceMotion ? nil : BigArt.glide, value: deep)
        .accessibilityElement()
        .accessibilityLabel("Step \(index) of \(total)")
    }
}

/// What sits over a question in Luma's look: a 52 pt grey circle holding a small grey SF Symbol where
/// the wordmark used to sit, then the question 18 pt under it, 24 pt semibold on a 30 pt line, and what goes under it.
/// Luma's 52 pt grey circle with a small SF Symbol, over a step's question (onboarding 34).
struct OnboardingIconCircle: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.glyph(24, weight: .regular))
            .foregroundStyle(Hue.onboardingIcon)
            .frame(width: OnboardingHeadingRow.height, height: OnboardingHeadingRow.height)
            .background(Hue.onboardingField, in: Circle())
            .accessibilityHidden(true)
    }
}

struct OnboardingHeading<Below: View>: View {
    /// nil on Log in, whose Google pill takes the circle's room (onboarding 39).
    let symbol: String?
    /// Create account shows the black BlockParty. name in the circle's row, 180 pt wide, its left edge
    /// on the question's (Jesse picked B, BP app launch-ready 24).
    var wordmark = false
    let question: String
    @AccessibilityFocusState.Binding var focused: Bool
    /// How far the question and what's under it draw below their spot: Enter the code's block drops to the middle
    /// (onboarding-fixes 10). One offset, so they move as one, and the measured column stays the same.
    var drop: CGFloat = 0
    /// Enter the code only: the question and what's under it move as one piece. Fixed for a screen's life.
    var moves = false
    @ViewBuilder var below: Below

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if wordmark {
                BlockPartyWordmark(height: 180 / BlockPartyWordmark.aspect)
                    .foregroundStyle(Hue.ink)
                    .frame(height: OnboardingHeadingRow.height)
                    .accessibilityHidden(true)   // like the circle it replaces: the title is the heading
            } else if let symbol {
                OnboardingIconCircle(symbol: symbol)
            }
            if moves {
                block
                    // One piece: what's under the question settles inside it before the whole moves, so a line set as
                    // the screen comes (Enter the code's email) doesn't slide on its own path.
                    .geometryGroup()
                    .offset(y: drop)
            } else {
                block
            }
        }
    }

    private var block: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Its words fade when they change (Contacts' "You're one of the first here"); what's under it doesn't.
            OnboardingQuestion(question)
                .contentTransition(.opacity)
                .accessibilityFocused($focused)
                // Enter the code's title is centred over its box (onboarding-fixes 11); every other step's stays left.
                .multilineTextAlignment(moves ? .center : .leading)
                .frame(maxWidth: moves ? .infinity : nil)
            below
        }
    }
}

/// The circle's (or the name's) row over a question.
enum OnboardingHeadingRow {
    static let height: CGFloat = 52
}

/// What sits over a question in the Big art look (BP app onboarding 43, mock v2 `.pic`, `.q`, `.sub`):
/// one drawing, centred in a 128 pt row, which pops in as the step arrives; 14 pt under it the question,
/// centred, 26 pt bold on a 31 pt line; then, on Under 13, its grey line, centred. Reduce Motion skips the pop.
struct OnboardingBigArt<Art: View>: View {
    let question: String
    var line: String? = nil
    /// The drawing's row: 4 pt taller than the drawing.
    var row: CGFloat = BigArt.row
    @AccessibilityFocusState.Binding var focused: Bool
    @ViewBuilder let art: Art

    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            art
                .frame(height: row)
                // The mock's pop, 480 ms out-quint after 60 ms: from 72%, 10 pt low and clear, to 105% and
                // solid in the first 80 ms, then easing down to rest.
                .keyframeAnimator(initialValue: BigArtPop(), trigger: arrived) { art, pop in
                    art.scaleEffect(pop.scale).offset(y: pop.drop).opacity(pop.opacity)
                } keyframes: { _ in
                    KeyframeTrack(\.scale) {
                        MoveKeyframe(0.72)
                        LinearKeyframe(0.72, duration: 0.06)
                        LinearKeyframe(1.05, duration: 0.08)
                        LinearKeyframe(1, duration: 0.4, timingCurve: .easeOut)
                    }
                    KeyframeTrack(\.drop) {
                        MoveKeyframe(10)
                        LinearKeyframe(10, duration: 0.06)
                        LinearKeyframe(0, duration: 0.08)
                    }
                    KeyframeTrack(\.opacity) {
                        MoveKeyframe(0)
                        LinearKeyframe(0, duration: 0.06)
                        LinearKeyframe(1, duration: 0.08)
                    }
                }
                .padding(.bottom, 14)
            Text(question)
                .appleFont(26, weight: .bold)   // SF's own line at 26 pt is the mock's 31
                .kerning(-0.52)                 // the mock's -.02em
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused)
            if let line {
                Text(line)
                    .font(.apple(15))
                    .lineSpacing(3)            // SF's 18 pt line at 15 pt, to the mock's 21
                    .foregroundStyle(Hue.bigArtWords)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 7.5)        // 6 pt under the question, and half that line's extra 3
                    .padding(.bottom, 1.5)
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear { if !reduceMotion { arrived = true } }
    }
}

/// The drawing's pop: at rest unless the keyframes above are playing.
private struct BigArtPop {
    var scale: CGFloat = 1
    var drop: CGFloat = 0
    var opacity: Double = 1
}

/// The grey line under a question (mock v8 `.sub`): 15 pt, 6 pt under it.
struct OnboardingSubline: View {
    let words: String
    let color: Color
    init(_ words: String, color: Color = Hue.inkSecondary) { self.words = words; self.color = color }
    var body: some View {
        Text(words)
            .font(.apple(15))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 6)
    }
}

/// The question alone: Apple's font, 24 pt semibold, 30 pt line, ink.
struct OnboardingQuestion: View {
    let words: String
    init(_ words: String) { self.words = words }
    var body: some View {
        Text(words)
            .appleFont(24, weight: .semibold)
            .lineSpacing(1.4)   // SF's 28.6 pt line at 24 pt, to the mock's 30
            .kerning(-0.36)     // the mock's -.015em
            .foregroundStyle(Hue.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The one primary button. Onboarding's is Apple's glass button with black words, butter while it can't go on yet and
/// BlockParty's yellow once it can, pressed as Apple presses its glass (BP app launch-ready 30, Jesse's blue "Get
/// started": "make it butter color before you can click next then lemon", "yes apples press"). Elsewhere it is Luma's
/// flat black pill: 48 pt, no raised edge; pressed, it squishes to 97% (`Press`, the 5 pt any width loses, 97% at this
/// width) and lifts to `Hue.nextPressed` over 80 ms, then springs back, with a light haptic on the press-down. Not
/// allowed, either shakes instead of acting, so it stays tappable: a disabled button could not shake.
struct OnboardingNextBar: View {
    let title: String
    /// What's still to pick or follow, so the title's number rolls the way it goes.
    var count = 0
    var allowed = true
    /// Log in or Create account is waiting on the server: a spinner for the words, taps ignored.
    var busy = false
    /// Bumped when the server said no (a wrong password): the bar shakes as on a tap too early.
    var refused = 0
    /// Onboarding's step is still sliding in: taps ignored, with no tick (BP app break-it 17).
    var sliding = SlideLock()
    /// Onboarding's yellow glass.
    var glass = false
    /// The glass in light blue with white words, at 35% until it can go on: Business setup's (BP app
    /// business-accounts 29).
    var blue = false
    /// Onboarding's glass in the color picked on "pick a color", from that page to Done (BP app onboarding 76); BP
    /// yellow with none.
    var color: OnboardingColor?
    let action: () -> Void

    private var tint: Color {
        if blue { return Hue.businessBlue }
        return allowed ? color?.hue ?? Hue.brandDisc : OnboardingColor.waiting(color)
    }

    /// The words: white on the blue and on the four deep colors, ink on the rest, and ink on the pale shade of a
    /// pill that can't go on yet (the mock's `.pill.wait`, BP app onboarding 76).
    private var ink: Color { blue ? Hue.businessBlueInk : allowed ? OnboardingColor.words(color) : Hue.onBrandDisc }

    static let height: CGFloat = 48

    @State private var shakes = 0

    var body: some View {
        Group {
            if glass {
                button
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .tint(tint)
                    .animation(.easeOut(duration: 0.2), value: allowed)
            } else {
                button.buttonStyle(NextBarStyle(allowed: allowed, height: Self.height))
            }
        }
        // The blue's two shadows (mock v4 `.yes`: 0 1 2 and 0 8 20; SwiftUI's radius is half CSS's blur).
        // Not ready, it has none, and the whole button, glass halo and words too, is at 35% (mock v3 `.pill.dis`,
        // business-accounts 30).
        .shadow(color: blue && allowed ? Hue.businessBlueShadowNear : .clear, radius: 1, y: 1)
        .shadow(color: blue && allowed ? Hue.businessBlueShadowFar : .clear, radius: 10, y: 8)
        .opacity(blue && !allowed ? 0.35 : 1)
        .animation(.easeOut(duration: 0.2), value: allowed)
        .noShake(shakes)
        .onChange(of: refused) { shakes += 1; Haptics.error() }
        .accessibilityIdentifier("onboarding-next")
        .accessibilityLabel(title)   // the spinner too
        .accessibilityHint(allowed ? "" : "Not yet: answer the question first")
    }

    private var button: some View {
        Button {
            if busy || !sliding.open() { return }
            if allowed {
                // Apple's glass gives no press of its own to hang the haptic on.
                if glass { Haptics.light() }
                action()
            } else { shakes += 1; Haptics.error() }
        } label: {
            if glass {
                // The glass draws round its label with its own margins: the label fills the width, and as much of the
                // 48 pt as those margins leave. Ink on either yellow (white on it is 1.26:1), white on the deep colors.
                words
                    .frame(maxWidth: .infinity, minHeight: Self.height - Self.glassMargins)
                    .foregroundStyle(ink)
                    .background { if blue { BlueSheen().padding(.vertical, -Self.glassMargins / 2).padding(.horizontal, -Self.glassSide) } }
            } else {
                words
            }
        }
    }

    /// One view around the branches: bare, the style's frame and capsule went round each branch, and a move between
    /// steps cross-faded two pills (onboarding 55's frames).
    private var words: some View {
        ZStack {
            if busy {
                ProgressView().tint(glass ? ink : allowed ? Hue.surface : Hue.nextOffWords)
            } else {
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    // "Follow 3 more" rolls to 2, and back up on an unfollow (onboarding 26): Apple's
                    // number roll, the bar holding still.
                    .contentTransition(.numericText(value: Double(count)))
                    .animation(.snappy, value: title)
                    .font(.apple(17, weight: .semibold))
            }
        }
    }

    /// What the glass button adds over and under its label (measured on the BP Build simulator).
    static let glassMargins: CGFloat = 14
    /// What it adds each side of its label.
    static let glassSide: CGFloat = 14
}

/// The blue glass's shine (business-accounts 29, mock v4 `.yes`): white over the top half fading out, and a line of light
/// inside the top, drawn inside the glass so it moves with Apple's press.
private struct BlueSheen: View {
    var body: some View {
        Capsule()
            .fill(LinearGradient(stops: [.init(color: Hue.businessBlueInk.opacity(0.22), location: 0),
                                         .init(color: Hue.businessBlueInk.opacity(0), location: 0.55)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay {
                Capsule().strokeBorder(LinearGradient(stops: [.init(color: Hue.businessBlueInk.opacity(0.45), location: 0),
                                                              .init(color: Hue.businessBlueInk.opacity(0), location: 0.12)],
                                                      startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }
            .allowsHitTesting(false)
    }
}

extension View {
    /// A pill's "no": 6 pt each way, settling over 0.3 s, each time `count` goes up.
    func noShake(_ count: Int) -> some View {
        keyframeAnimator(initialValue: CGFloat(0), trigger: count) { pill, x in
            pill.offset(x: x)
        } keyframes: { _ in
            LinearKeyframe(-6, duration: 0.06)
            LinearKeyframe(5, duration: 0.06)
            LinearKeyframe(-3, duration: 0.06)
            LinearKeyframe(1, duration: 0.06)
            LinearKeyframe(0, duration: 0.06)
        }
    }
}

/// A white 48 pt pill, the Welcome's and Log in's Google one: sinks to 97% and greys a touch under the finger.
struct OnboardingWhitePill: View {
    let title: String
    /// An SF Symbol; nil for a logo: Google's four-colour G (onboarding 39), or `logo`.
    var symbol: String? = nil
    /// The logo in place of Google's G: Facebook's (BP app friends 09).
    var logo: ImageResource? = nil
    /// A spinner in the icon's place, taps ignored.
    var busy = false
    /// Bumped on a no: it shakes as the Next pill does.
    var refused = 0
    /// The white boxes' thin grey edge, so it shows on Log in's white (BP app launch-ready 30).
    var edge = false
    /// The Welcome's: Apple's glass tinted dark grey, white words, Apple's own press (Jesse, 2026-12-11, onboarding 64).
    var glass = false
    /// The glass's tint: dark grey, or Facebook's blue on its own pill (BP app friends 13).
    var tint = Hue.welcomeGlass
    let action: () -> Void

    private var ink: Color { glass ? Hue.welcomeGlassInk : Hue.onBrandDisc }

    var body: some View {
        Button { if !busy { action() } } label: {
            HStack(spacing: 10) {
                icon.frame(width: 19, height: 19)
                Text(title).font(.apple(17, weight: .semibold))
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .overlay(Capsule().strokeBorder(Hue.whiteBoxEdge, lineWidth: edge ? 1 : 0))
            .contentShape(Capsule())
            .glassEffect(glass ? .regular.tint(tint).interactive() : .identity, in: Capsule())
        }
        .buttonStyle(WhitePillPress(white: !glass))
        .noShake(refused)
        .onChange(of: refused) { Haptics.error() }
        .accessibilityLabel(title)   // the spinner too
    }

    @ViewBuilder private var icon: some View {
        if busy {
            ProgressView().tint(ink)
        } else if let symbol {
            Image(systemName: symbol).font(.glyph(19, weight: .medium))
        } else {
            // 22 pt, 1.5 past the icon's spot on each side, so the words keep their place.
            Image(logo ?? .googleG).resizable().scaledToFit().frame(width: 22, height: 22).accessibilityHidden(true)
        }
    }
}

/// The squish, on a white pill that greys under the finger; a glass one leaves the press to Apple's glass.
private struct WhitePillPress: ButtonStyle {
    var white = true

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if white {
            configuration.label
                .animation(.easeOut(duration: Press.inSeconds)) {
                    $0.background(configuration.isPressed ? Hue.welcomePillDown : Hue.welcomePill, in: Capsule())
                }
                .press(.squish, down: configuration.isPressed)
        } else {
            configuration.label
        }
    }
}

private struct NextBarStyle: ButtonStyle {
    let allowed: Bool
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && allowed
        return configuration.label
            .foregroundStyle(words)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                Capsule()
                    .fill(fill(down: down))
                    .animation(.easeOut(duration: Press.inSeconds), value: down)
            }
            .contentShape(Capsule())
            .press(.squish, down: down)
            .animation(.easeOut(duration: 0.2), value: allowed)
            .onChange(of: down) { _, pressed in if pressed { Haptics.light() } }
    }

    private var words: Color { allowed ? Hue.surface : Hue.nextOffWords }

    private func fill(down: Bool) -> Color {
        allowed ? (down ? Hue.nextPressed : Hue.ink) : Hue.nextOff
    }
}

/// The Phone and Code steps' small black pill, Hinge's (BP app onboarding 44 and 45): 120 x 48, faded to 28% until
/// it may go, sinking to 97% as the mock's does. Tapped too early, Continue shakes.
struct OnboardingHingePill: View {
    let title: String
    let size: CGFloat
    let allowed: Bool
    let busy: Bool
    /// Bumped when the server said no: the pill shakes as on a tap too early.
    let refused: Int
    /// Verify faded answers nothing (the mock's).
    var shakesEarly = true
    let action: () -> Void

    @State private var shakes = 0

    var body: some View {
        Button {
            if busy { return }
            if allowed { action() } else if shakesEarly { shakes += 1; Haptics.error() }
        } label: {
            ZStack {
                if busy {
                    ProgressView().tint(Hue.hingeWhite)
                } else {
                    Text(title).appleFont(size, weight: .medium)
                }
            }
            .foregroundStyle(Hue.hingeWhite)
            .frame(minWidth: 120, minHeight: 48)
        }
        .buttonStyle(HingePillStyle(allowed: allowed && !busy))
        .opacity(allowed ? 1 : 0.28)
        .animation(.easeOut(duration: 0.16), value: allowed)
        .modifier(HingeShake(trigger: shakes, way: (-7, 6, -4, 2), seconds: 0.32))
        .onChange(of: refused) { shakes += 1 }
        .accessibilityIdentifier("phone-next")
        .accessibilityLabel(title)   // the spinner too
        .accessibilityHint(allowed ? "" : "Not yet: fill it in first")
    }
}

private struct HingePillStyle: ButtonStyle {
    let allowed: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && allowed
        return configuration.label
            .background {
                Capsule().fill(down ? Hue.hingePillDown : Hue.hingePill)
            }
            .contentShape(Capsule())
            .scaleEffect(down ? Press.shallowest : 1)
            .animation(down ? .easeOut(duration: Press.inSeconds) : Motion.outQuint(0.16), value: down)
            .onChange(of: down) { _, pressed in if pressed { Haptics.light() } }
    }
}

/// Luma's field: a soft grey box, 46 pt tall, 12 pt corners, the words 16 pt in. Focused, a 1.5 pt
/// ink line inside its edge (mock v8 `.field.on`). Grows with the text inside it. On a white screen (the account
/// screens, BP app launch-ready 30) it is white with a thin grey edge till typed in.
struct OnboardingFieldBox: ViewModifier {
    var focused = false
    var white = false
    static let height: CGFloat = 46
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
        content
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .leading)
            .background(white ? Hue.hingeWhite : Hue.onboardingField, in: shape)
            .whiteBoxEdge(shape, white: white, focused: focused)
    }
}

extension View {
    func onboardingField(focused: Bool = false, white: Bool = false) -> some View {
        modifier(OnboardingFieldBox(focused: focused, white: white))
    }

    /// A box's edge: 1.5 pt of ink while typed in; on white, else a 1 pt grey line so it shows (launch-ready 30).
    func whiteBoxEdge(_ shape: some InsettableShape, white: Bool = true, focused: Bool) -> some View {
        overlay(shape.strokeBorder(focused ? Hue.ink : Hue.whiteBoxEdge, lineWidth: focused ? 1.5 : white ? 1 : 0))
    }
}

/// The small grey label over a field, 6 pt above it (mock v8 `.flabel`). A Big art step passes its own grey.
struct OnboardingFieldLabel: View {
    let words: String
    let color: Color
    init(_ words: String, color: Color = Hue.inkSecondary) { self.words = words; self.color = color }
    var body: some View {
        Text(words)
            .font(.apple(13))
            .foregroundStyle(color)
            .padding(.bottom, 6)
    }
}

/// The Skip / Not now / I already have an account link under the Next bar: ink words that
/// sink to 95% and dim under the finger.
struct OnboardingLink: View {
    let title: String
    /// Grey words while it waits: Send code again's minute between codes (BP app onboarding-fixes 07).
    var greyed = false
    var size: CGFloat = 15
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.apple(size, weight: .semibold))
                .foregroundStyle(greyed ? Hue.inkSecondary : Hue.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
    }
}

/// The Photo step's Skip (onboarding 57, `references/profile-pic-tip/SPEC.md`): a 35 pt pill with a thin ring on the
/// black page (onboarding 76), 17 pt medium, in a 44 pt target; it squishes under the finger.
struct OnboardingSkipPill: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            // White on the black Photo page (BP app onboarding 76, the mock's `.skip`).
            // 17 semibold, 16 pt each side: the mock's `.skip` (BP app onboarding 76).
            Text("Skip")
                .font(.apple(17, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(minHeight: ProfilePicStep.skipHeight)
                .background(.white.opacity(0.14), in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5) }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        // Grows with large text as the step's title does, never into it.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The search box over Follow 3's places and Contacts' people: Luma's 40 pt grey box, no edge, `top`
/// under the question (16 pt; Contacts' pinned one sets its own room).
struct OnboardingSearchField: View {
    let prompt: String
    @Binding var query: String
    @FocusState private var searching: Bool

    static let height: CGFloat = 40

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(15, weight: .semibold))
                .foregroundStyle(Hue.inkSecondary)
            TextField(prompt, text: $query, prompt: Text(prompt).foregroundStyle(Hue.inkSecondary))
                .font(.apple(16))
                .foregroundStyle(Hue.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($searching)
        }
        .padding(.horizontal, 12)
        // 40 pt, growing with large text so its words aren't cut.
        .padding(.vertical, 6)
        .frame(minHeight: Self.height)
        .background(Hue.onboardingField, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        // The whole box takes the tap, not only the line of text.
        .contentShape(Rectangle())
        .onTapGesture { searching = true }
    }
}
