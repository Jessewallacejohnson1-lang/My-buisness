//
//  OnboardingDone.swift
//  Block Party — onboarding's last moment (BP app docs/plans/onboarding, tickets 24 and 65): a glass
//  pill drops from the top around "Jesse…", grows into "WELCOME TO BLOCKPARTY!!!!" while confetti
//  falls from it and the phone buzzes, then goes back up. The daily hello pill's glass, size and spot
//  (Jesse, 2026-12-12: "no more black i only want the glass look"; mock references/onboarding-glass-pill).
//

import SwiftUI

struct OnboardingDone: View {
    /// The neighbour's name, as onboarding has it.
    let name: String?
    /// The pill went back up.
    let ended: () -> Void

    private enum Beat { case shut, hey, welcome }

    @State private var beat = Beat.shut
    /// It has said the welcome: from then on, its words.
    @State private var welcomed = false
    /// The finger's pull, back to 0 with a spring when it lifts or iOS takes the touch.
    @GestureState(resetTransaction: Transaction(animation: Motion.card)) private var dragY: CGFloat = 0
    @State private var burst = 0
    @State private var run: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The hello pill's words: 24 pt either side.
    static let side: CGFloat = 24
    static let opensAfter: Duration = .seconds(0.42)
    /// "Jesse…" holds as long as the hello pill's hello.
    static let holdHey = HelloDropView.holdHello
    /// 10 s with VoiceOver on, as the hello pill's message, so there's time to hear it.
    static var holdWelcome: Duration { UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(2.6) }
    /// Growing from the name to the welcome: about 4.6% past its size and back, the first mock's overshoot.
    static let grow: Animation = .spring(duration: 0.55, bounce: 0.3)

    /// The first pill: the first name and dots; no name, the dots after "Hey" (never "neighbor": Jesse, 2026-11-15).
    var hey: String { "\(YouPage.firstName(name) ?? "Hey")…" }
    static let welcome = "WELCOME TO BLOCKPARTY!!!!"

    /// The hello pill's spot: 6 pt into the safe area under a Dynamic Island, 8 pt under the status bar otherwise.
    private var top: CGFloat {
        let safe = HelloDropView.safeTop
        return safe > 50 ? safe - HelloDropView.aboveSafeTop : safe + 8
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                HelloConfetti(burst: burst, from: CGPoint(x: geo.size.width / 2, y: top + HelloDropView.height / 2))
                    .allowsHitTesting(false)
                pill
                    .padding(.top, top)
                    // Reduce Motion: it fades in place, as the hello pill does.
                    .offset(y: dragY + (beat == .shut && !reduceMotion ? -(top + HelloDropView.height + 20) : 0))
                    .opacity(reduceMotion && beat == .shut ? 0 : 1)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        .ignoresSafeArea()
        .task {
            try? await Task.sleep(for: Self.opensAfter)
            run = Task { await play() }
        }
    }

    private var pill: some View {
        ZStack {
            // Going back up, the pill keeps the words it last said.
            if welcomed {
                Text(Self.welcome)
                    .transition(words)
            } else {
                Text(hey)
                    .transition(words)
            }
        }
        .font(.apple(20, weight: .bold))   // Apple's font, as all of onboarding (Luma's look, onboarding 34)
        .foregroundStyle(Hue.ink.onLightCanvas)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, Self.side)
        .frame(height: HelloDropView.height)
        // The hello pill's glass on its white layer, so it can't flip dark over a dark photo.
        .background {
            Capsule()
                .fill(Hue.surface.onLightCanvas.opacity(HelloDropView.underlay))
                .glassEffect(.regular, in: Capsule())
        }
        .shadow(color: .black.opacity(0.12), radius: 14, y: 8)   // the hello pill's
        .padding(.horizontal, HelloDropView.side)
        .contentShape(Capsule())
        .onTapGesture { end() }
        .gesture(
            // In the screen's points: the pill moves with the finger, so its own would shift under it.
            DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .updating($dragY) { value, pull, _ in
                    // Up follows the finger; down only stretches a little, as the hello pill.
                    let y = value.translation.height
                    pull = y < 0 ? y : y / 6
                }
                .onEnded { value in
                    // Let go raised at all: away, as the mock's.
                    if value.translation.height < -12 { end() }
                }
        )
        .allowsHitTesting(beat != .shut)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Welcome to Block Party")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { end() }
    }

    /// The words come in a hair small and settle, and leave at once, so two never show together.
    private var words: AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)).animation(.easeOut(duration: 0.26).delay(0.12)),
                    removal: .opacity.animation(.easeOut(duration: 0.12)))
    }

    private func play() async {
        // One announcement for both, so the second never cuts the first off.
        AccessibilityNotification.Announcement("\(YouPage.firstName(name) ?? "Hey"). Welcome to Block Party.").post()
        withAnimation(reduceMotion ? Motion.smooth : Motion.sheet) { beat = .hey }
        try? await Task.sleep(for: Self.holdHey)
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : Self.grow) { beat = .welcome; welcomed = true }
        if !reduceMotion { burst += 1 }
        Haptics.success()
        try? await Task.sleep(for: Self.holdWelcome)
        guard !Task.isCancelled else { return }
        end()
    }

    /// Up the way it came; at once from a tap or a flick, mid-spring too.
    private func end() {
        run?.cancel()
        guard beat != .shut else { return }
        withAnimation(reduceMotion ? Motion.smooth : Motion.sheet) {
            beat = .shut
        } completion: {
            ended()
        }
    }
}
