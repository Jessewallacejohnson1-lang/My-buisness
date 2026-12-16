import SwiftUI

/// Log in's Continue with Apple or Google that found no finished account (BP app onboarding 68, mock
/// `references/log-in-no-account/`, Yubo's "We couldn't find your account"). Apple's sheet, which iOS 26 draws in glass,
/// as tall as what it holds; the app icon over the words, onboarding's yellow glass Create account, a clear glass
/// Log in another way. It closes only by its buttons: Log in another way waits for the empty account's delete.
struct NoAccountSheet: View {
    let way: SignInWay
    /// Log in another way is deleting the empty account.
    let deleting: Bool
    /// The delete had no answer: said under the words, and the sheet stays.
    let line: String?
    let create: () -> Void
    let another: () -> Void

    @State private var height: CGFloat = 360

    /// "This Apple ID has no BlockParty account. Made yours with email or Google? Log in that way."
    static func words(for way: SignInWay) -> String {
        let (this, others) = switch way {
        case .apple: ("Apple ID", "email or Google")
        case .google: ("Google account", "email or Apple")
        case .facebook: ("Facebook account", "email, Apple or Google")
        }
        return "This \(this) has no BlockParty account. Made yours with \(others)? Log in that way."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The words say the name; VoiceOver starts on the title.
            BlockPartyMark(side: 64)
                .accessibilityHidden(true)
                .padding(.bottom, 16)
            Text("No account found")
                .font(.apple(28, weight: .heavy))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 10)
            Text(Self.words(for: way))
                .font(.apple(17))
                .foregroundStyle(Hue.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let line {
                Text(line)
                    .font(.apple(15))
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            // Allowed all along: a not-allowed bar tells VoiceOver "answer the question first". Mid-delete a tap does nothing.
            OnboardingNextBar(title: "Create account", glass: true) { if !deleting { create() } }
                .accessibilityIdentifier("no-account-create")
                .padding(.top, 26)
            Button(action: another) {
                ZStack {
                    if deleting { ProgressView().tint(Hue.ink) } else { Text("Log in another way") }
                }
                .font(.apple(17, weight: .semibold))
                .foregroundStyle(Hue.ink)
                .frame(maxWidth: .infinity, minHeight: OnboardingNextBar.height - 14)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .disabled(deleting)
            .accessibilityLabel("Log in another way")
            .accessibilityIdentifier("no-account-another")
            .padding(.top, 10)
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled()
        .environment(\.colorScheme, .light)
    }
}
