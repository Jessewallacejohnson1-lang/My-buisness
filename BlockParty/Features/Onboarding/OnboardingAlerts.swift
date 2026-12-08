//
//  OnboardingAlerts.swift
//  Block Party — onboarding's ask before Apple's alerts question, the last step on every way to Done (BP app
//  notifications 05; Jesse, 2026-12-07: "Let's add it to the onboarding though as well"). Instagram's sign-up page,
//  laid out the same: the words on top, the art in the middle, one button. The art is the bell page's yellow bell.
//  Mock: https://claude.ai/artifact/G3wu7AmbCV9cF3zFVz268o (BP app references/onboarding-ask/).
//

import SwiftUI

/// Instagram's "Turn on notifications" page, measured from the screen's top (BP app references/onboarding-ask,
/// `instagram-ask.jpg`; Jesse: "match the spacing with Instagram's").
private enum AlertsAskMetric {
    /// The title's baseline. The line's first baseline sits 30 pt under it (198), its rows 17 pt apart.
    static let titleBaseline: CGFloat = 168
    static let lineGap: CGFloat = 8.5
    static let lineRows: CGFloat = 17
    /// The words' sides: Instagram's line runs 36 pt in from each.
    static let side: CGFloat = 36
    /// The art's middle (Instagram's runs 340 to 511 pt), and the bell's height: the art's 127 pt width.
    static let artMiddle: CGFloat = 426
    static let bell: CGFloat = 124
}

/// The ask: "Turn on notifications" and its line on top, the yellow bell ringing in the middle. The flow lays the one
/// Next under it, which brings Apple's question.
struct OnboardingAlertsAsk: View {
    @AccessibilityFocusState.Binding var focused: Bool

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ZStack(alignment: .top) {
            // The screen's top, which the baselines and the bell are measured from.
            Color.clear.frame(height: 0)
            // The bell is decoration: at the accessibility text sizes it steps aside for the words.
            if !textSize.isAccessibilitySize {
                // It rings once the pop-in has landed, at 0.65 s, as the mock does.
                RingingBell(height: AlertsAskMetric.bell, ringAfter: .seconds(0.65))
                    .scaleEffect(shown || reduceMotion ? 1 : 0.6)
                    .opacity(shown ? 1 : 0)
                    .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.62).delay(0.1),
                               value: shown)
                    .padding(.top, AlertsAskMetric.artMiddle - AlertsAskMetric.bell / 2)
            }
            // One stack, so a title that wraps at a large text size pushes the line down.
            VStack(spacing: AlertsAskMetric.lineGap) {
                Text(OnboardingStep.alerts.question)
                    .appleFont(26, weight: .bold)
                    .foregroundStyle(Hue.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($focused)
                Text("Find out right away when an Event you're going to moves or is canceled.")
                    .font(.apple(15))
                    .lineHeight(.multiple(factor: AlertsAskMetric.lineRows / 15))
                    .foregroundStyle(Hue.bigArtWords)
            }
            .baseline(at: AlertsAskMetric.titleBaseline)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .opacity(shown ? 1 : 0)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : Motion.outQuint(0.46).delay(0.06), value: shown)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, AlertsAskMetric.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(.container)
        .onAppear { shown = true }
    }
}

private extension View {
    /// This view's first baseline `y` pt down the screen.
    func baseline(at y: CGFloat) -> some View {
        fixedSize(horizontal: false, vertical: true)
            .alignmentGuide(.top) { $0[.firstTextBaseline] - y }
    }
}
