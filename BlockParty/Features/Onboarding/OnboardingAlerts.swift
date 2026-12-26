//
//  OnboardingAlerts.swift
//  Block Party — onboarding's ask before Apple's alerts question, the last step on every way to Done (BP app
//  notifications 05; Jesse, 2026-12-07: "Let's add it to the onboarding though as well"). Instagram's sign-up page:
//  the words on top, the art in the middle, one button. The art is the bell page's yellow bell. Since BP app
//  onboarding 76 the question types itself at the left, as on every sign-up page, then the rest comes in.
//  Mock: https://claude.ai/artifact/G3wu7AmbCV9cF3zFVz268o (BP app references/onboarding-ask/).
//

import SwiftUI

/// The ask's spots at 402 x 874 pt (BP app onboarding 76, the mock's `.head` and `.ring`): the words at the left 150 pt
/// down, 32 in, as the business page's; the bell where Instagram's art sits (BP app references/onboarding-ask).
private enum AlertsAskMetric {
    static let top: CGFloat = 150
    static let side: CGFloat = 32
    /// The line under the question: Apple's 16 on a 22 pt line, 8 under it.
    static let lineGap: CGFloat = 8
    static let lineSize: CGFloat = 16
    static let lineRows: CGFloat = 22
    /// The art's middle (Instagram's runs 340 to 511 pt), and the bell's height: the art's 127 pt width.
    static let artMiddle: CGFloat = 426
    static let bell: CGFloat = 124
    /// The bell rings this long after it comes in (the mock's 0.35 s).
    static let ringAfter = 0.35
}

/// The ask: "Turn on notifications" types itself at the top left, then its line and the yellow bell come in and the
/// bell rings (onboarding 76). The flow lays the one Next under it, which brings Apple's question.
struct OnboardingAlertsAsk: View {
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ZStack(alignment: .top) {
            // The bell is decoration: at the accessibility text sizes it steps aside for the words.
            if !textSize.isAccessibilitySize && typed {
                RingingBell(height: AlertsAskMetric.bell, ringAfter: .seconds(AlertsAskMetric.ringAfter))
                    .padding(.top, AlertsAskMetric.artMiddle - AlertsAskMetric.bell / 2)
                    .frame(maxWidth: .infinity)
                    .transition(reduceMotion ? .opacity : .offset(y: TypedMetric.rise).combined(with: .opacity))
            }
            // One stack, so a question that wraps at a large text size pushes the line down.
            VStack(alignment: .leading, spacing: AlertsAskMetric.lineGap) {
                TypedWords(script: TypedScript.timed(TypedScript.question(OnboardingStep.alerts.question), lead: TypedScript.lead),
                           spoken: OnboardingStep.alerts.question, color: Hue.ink, typed: $typed, focused: $focused)
                Text("Find out right away when an Event you're going to moves or is canceled.")
                    .font(.apple(AlertsAskMetric.lineSize))
                    .lineHeight(.multiple(factor: AlertsAskMetric.lineRows / AlertsAskMetric.lineSize))
                    .foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .typedRest(typed)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AlertsAskMetric.side)
            .padding(.top, AlertsAskMetric.top)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .animation(reduceMotion ? nil : Motion.outQuint(TypedMetric.riseTime), value: typed)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(.container)
    }
}
