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
        AccountSheet(title: "No account found", words: Self.words(for: way), line: line) {
            // Allowed all along: a not-allowed bar tells VoiceOver "answer the question first". Mid-delete a tap does nothing.
            OnboardingNextBar(title: "Create account", glass: true) { if !deleting { create() } }
                .accessibilityIdentifier("no-account-create")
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
        }
        .interactiveDismissDisabled()
    }
}

/// Create account's email already has a finished account (BP app onboarding 69, mock A in `references/taken-email/`):
/// "No account found" turned around. It offers every way in and never says which one this account uses, so a stranger
/// who types the email learns only what the server already says. A swipe down closes it, to fix a mistyped email.
struct TakenEmailSheet: View {
    static let title = "You already have an account"
    static let words = "Log in the way you made it."

    /// Logs in with the email and password just typed.
    let password: () -> Void
    let apple: () -> Void
    let google: () -> Void
    let facebook: () -> Void
    let forgot: () -> Void

    var body: some View {
        AccountSheet(title: Self.title, words: Self.words) {
            OnboardingNextBar(title: "Log in with password", glass: true, action: password)
                .accessibilityIdentifier("taken-password")
            WayPill(title: "Continue with Apple", symbol: "apple.logo", action: apple)
                .accessibilityIdentifier("taken-apple")
            WayPill(title: "Continue with Google", logo: .googleG, action: google)
                .accessibilityIdentifier("taken-google")
            if FacebookSignIn.isOn {
                WayPill(title: "Continue with Facebook", logo: .facebookF, action: facebook)
            }
            OnboardingLink(title: "Forgot password?", action: forgot)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("taken-forgot")
        }
    }
}

/// A way in on an account sheet: clear glass, as "Log in another way", with the way's logo.
private struct WayPill: View {
    let title: String
    var symbol: String? = nil
    var logo: ImageResource? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let symbol {
                    Image(systemName: symbol).font(.glyph(19, weight: .medium)).frame(width: 19, height: 19)
                } else if let logo {
                    Image(logo).resizable().scaledToFit().frame(width: 22, height: 22).accessibilityHidden(true)
                }
                Text(title)
            }
            .font(.apple(17, weight: .semibold))
            .foregroundStyle(Hue.ink)
            .frame(maxWidth: .infinity, minHeight: OnboardingNextBar.height - 14)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .accessibilityLabel(title)
    }
}

/// Both account sheets' look (onboarding 68): the app icon over the title and the words, then the buttons 10 pt apart;
/// Apple's sheet, which iOS 26 draws in glass, as tall as what it holds.
private struct AccountSheet<Buttons: View>: View {
    let title: String
    let words: String
    var line: String? = nil
    @ViewBuilder let buttons: Buttons

    @State private var height: CGFloat = 360

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The words say the name; VoiceOver starts on the title.
            BlockPartyMark(side: 64)
                .accessibilityHidden(true)
                .padding(.bottom, 16)
            Text(title)
                .font(.apple(28, weight: .heavy))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)
            Text(words)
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
            VStack(spacing: 10) { buttons }
                .padding(.top, 26)
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.hidden)
        .environment(\.colorScheme, .light)
    }
}
