//
//  LoginView.swift
//  Block Party — Log in and Create account (BP app onboarding 27): white (launch-ready 30) with
//  the icon circle, a header, two labelled white boxes and the yellow glass Next right under them, as Instagram's
//  (launch-ready 30; Luma's look before, onboarding 34). No app icon (Jesse,
//  2026-11-02: "no logo icon i dont like it"). Onboarding shows them from the Welcome. Log in's
//  "Forgot password?" leads to three more in the same look: the email, the emailed code and a new
//  password (onboarding 40).
//

import SwiftUI

/// Which of the Welcome's two ways in is up, or which step of Log in's Forgot password. Named as DEBUG
/// `-onboarding-account` takes them.
enum OnboardingAccount: String, Codable {
    case create, logIn
    /// Forgot password (onboarding 40, Instagram's flow): the email, the emailed code, a new password.
    case forgot, code, newPassword
    /// A new account's emailed code (onboarding 60), after Create account, or after Log in for an account whose code
    /// was never typed. The same screen as Forgot password's code.
    case confirm

    var title: String {
        switch self {
        case .create: "Create account"
        case .logIn: "Log in"
        case .forgot: "Find your account"
        case .code, .confirm: "Enter the code"
        case .newPassword: "Make a new password"
        }
    }

    var button: String {
        switch self {
        case .logIn, .newPassword: "Log in"
        case .create, .code, .confirm: "Next"
        case .forgot: "Send code"
        }
    }

    /// The SF Symbol in the grey circle over the header (onboarding 34): a lock where a password is
    /// found or made, else email. Log in has no circle: Google's pill takes its room (onboarding 39).
    var symbol: String? {
        switch self {
        case .logIn: nil
        case .forgot, .newPassword: "lock"
        case .create, .code, .confirm: "envelope"
        }
    }

    /// The black BlockParty. name over the title in place of the circle: Create account (launch-ready 24) and the
    /// emailed code (launch-ready 30).
    var wordmark: Bool { self == .create || takesCode }

    /// Forgot password's steps.
    var resets: Bool { self == .forgot || self == .code || self == .newPassword }

    /// The emailed code's screen, Forgot password's or a new account's.
    var takesCode: Bool { self == .code || self == .confirm }

    /// Where the back chevron goes: Forgot password steps back through itself to Log in, the rest to
    /// the Welcome (nil), but a new account's code, which goes back where it came from (`AccountForm.codeFor`). The new password's goes to Log in too, dropping the code's sign-in (Jesse,
    /// 2026-11-19: "add", the mock's chevron).
    var back: OnboardingAccount? {
        switch self {
        case .forgot, .newPassword: .logIn
        case .code: .forgot
        default: nil
        }
    }
}

/// The pills that sign in with someone else's account.
enum SignInWay { case apple, google, facebook }

/// What's typed into Log in or Create account, and the server's answer.
@MainActor @Observable
final class AccountForm {
    /// Log in's box: an email, or a phone number where phone sign-in is on (onboarding 17).
    var email = "" { didSet { message = nil; signInLine = nil } }
    var password = "" { didSet { message = nil; signInLine = nil } }
    /// The emailed code, digits only, up to 6.
    var code = "" { didSet { message = nil } }
    private(set) var busy = false
    /// The number Log in just texted a code to (onboarding 17), however the box was edited while it went out.
    private(set) var textedPhone: String?
    /// "Send code again" went: its link says Sent while it waits.
    private(set) var resent = false
    /// A minute after each code to this email, Send code again is greyed out (onboarding-fixes 07).
    let resendWait = ResendWait()
    /// Create account or Log in, when its email still wants its code (onboarding 60): the code screen goes back
    /// there, and after Create account the code saves its password too.
    private(set) var codeFor: OnboardingAccount?
    /// The new password reached the server, so a retry after a failed profile read doesn't send it
    /// again (the server would call it the old one).
    private var passwordSaved = false
    /// The line under the boxes: why the server said no.
    private(set) var message: String?
    /// Create account's email already has a finished account: "You already have an account" is up, in place of a
    /// line and a shake (BP app onboarding 69).
    var taken = false
    /// Bumped on each no, for the Next bar's shake.
    private(set) var refusals = 0
    /// Continue with Apple or Google (onboardings 25, 39), on the Welcome and Log in: whose sheet is up, or whose
    /// answer is out.
    private(set) var asking: SignInWay?
    var signingIn: Bool { asking != nil }
    /// Why Apple, Google or the server said no, until a typed letter, another try or another screen.
    private(set) var signInLine: String?
    /// Bumped on each of those, for the pressed pill's shake.
    private(set) var appleRefusals = 0
    private(set) var googleRefusals = 0
    private(set) var facebookRefusals = 0
    /// Apple sends the name only on an Apple ID's first sign-in here, so it is kept for a retry this launch.
    private var appleName: String?

    /// Log in's box holds a phone number: no password, and its Next texts a code (onboarding 17).
    var hasPhone: Bool { PhoneSignIn.isOn && PhoneNumber.looksLike(email) }

    func canSubmit(_ way: OnboardingAccount) -> Bool {
        switch way {
        case .logIn where hasPhone: true
        // An account made before the server asked for 8 (BP app data-audit 06) still logs in with its 6 or 7.
        case .logIn: Self.looksLikeEmail(email) && password.count >= 6
        case .create: Self.looksLikeEmail(email) && password.count >= Self.newPasswordLength
        case .forgot: Self.looksLikeEmail(email)
        case .code, .confirm: code.count == 6
        case .newPassword: password.count >= Self.newPasswordLength
        }
    }

    /// The server's `password_min_length` (BP app data-audit 06): a new password shorter than this never goes up.
    nonisolated static let newPasswordLength = 8

    var mail: String { email.trimmingCharacters(in: .whitespaces) }

    /// What the code box keeps of what's typed or pasted: a six-digit run when there is one ("Your code is 123456",
    /// even beside a date), else the digits in order ("123 456", a code being typed), up to 6 (onboarding-fixes 02).
    nonisolated static func codeDigits(_ text: String) -> String {
        let digit = { (c: Character) in c.isASCII && c.isNumber }
        if let code = text.split(whereSeparator: { !digit($0) }).first(where: { $0.count == 6 }) { return String(code) }
        return String(text.filter(digit).prefix(6))
    }

    /// The code box after an edit: a paste or Mail's code (several characters at once) that holds a whole code replaces
    /// what was typed, so "12" then a pasted "123456" is 123456; anything else keeps `codeDigits` of it all.
    nonisolated static func code(after old: String, typed: String) -> String {
        guard typed.count > old.count + 1 else { return codeDigits(typed) }
        let added = typed.difference(from: old).insertions.compactMap { change -> Character? in
            if case let .insert(_, character, _) = change { character } else { nil }
        }
        let pasted = codeDigits(String(added))
        return pasted.count == 6 ? pasted : codeDigits(typed)
    }

    nonisolated static func looksLikeEmail(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespaces).wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil
    }

    /// Logs in or makes the account, then runs `then` (what comes next: the Town feed or the first
    /// question), which answers a line when it couldn't go on. A retry once the account is in only
    /// runs `then` again.
    func submit(_ way: OnboardingAccount, auth: AuthStore, then: () async -> String?) async {
        guard canSubmit(way), !busy, !signingIn else { return }
        busy = true
        defer { busy = false }
        signInLine = nil
        textedPhone = nil
        let refused: String?
        switch way {
        case .logIn where hasPhone:
            let digits = PhoneNumber.digits(email)
            #if DEBUG
            if PhoneSignIn.standsIn { textedPhone = digits; refused = nil; break }
            #endif
            refused = await auth.sendCode(to: PhoneNumber.sent(digits))
            textedPhone = refused == nil ? digits : nil
        case .logIn where !auth.hasAccount:
            codeFor = nil
            refused = await logIn(auth: auth)
        case .create where !auth.hasAccount:
            codeFor = nil
            #if DEBUG
            if LaunchFlags.has(.signUpTaken) { message = nil; taken = true; return }
            #endif
            let made = await auth.signUp(email: mail, password: password)
            if made.needsCode { askForCode(after: .create) }
            if made.error == AuthStore.Words.taken { message = nil; taken = true; return }
            refused = made.error
        case .logIn, .create:
            refused = nil
        case .confirm where !auth.hasAccount:
            let wrong = await auth.verifyEmailCode(email: mail, code: code)
            passwordSaved = false
            refused = wrong == nil && codeFor == .create ? await saveNewPassword(auth: auth) : wrong
        case .confirm where codeFor == .create && !passwordSaved:
            refused = await saveNewPassword(auth: auth)
        case .confirm:
            refused = nil
        case .forgot:
            refused = await auth.sendResetCode(email: mail)
            resent = false
            // Back here and sent again: the old code no longer works, so its box starts empty.
            if refused == nil { code = ""; resendWait.start() }
        case .code:
            refused = await auth.verifyEmailCode(email: mail, code: code)
            // The new password's box starts empty, not with the one that didn't work, and this
            // code's new password is still to be saved (a reset backed out of and done again).
            if refused == nil { password = ""; passwordSaved = false }
        case .newPassword where passwordSaved:
            refused = nil
        case .newPassword:
            refused = await auth.setPassword(password)
            passwordSaved = refused == nil
        }
        if let refused { return refuse(refused) }
        if let stuck = await then() { refuse(stuck) }
    }

    /// Log in's password, and for an account whose code was never typed, its code sent and asked for. A code sent to
    /// this email in the last minute still works, so the server's "not yet" goes to the code too.
    private func logIn(auth: AuthStore) async -> String? {
        let refused = await auth.signIn(email: mail, password: password)
        guard refused == AuthStore.Words.noCodeYet else { return refused }
        let sent = await auth.sendSignUpCode(email: mail, orRecent: true)
        guard sent == nil else { return sent }
        askForCode(after: .logIn)
        return nil
    }

    /// Enter the code again after a relaunch (`PendingCode`): its email, where it came from, and Create account's password.
    func resume(_ kept: PendingCode, password: String?) {
        email = kept.email
        codeFor = kept.codeFor
        if let password { self.password = password }
        code = ""
        resent = false
        resendWait.start(from: kept.sentAt)
    }

    /// A code just went, or went under a minute ago (the server's "not yet"): Send code again waits from now.
    private func askForCode(after way: OnboardingAccount) {
        codeFor = way
        code = ""
        resent = false
        resendWait.start()
    }

    /// After a new account's code: the password just typed becomes its own, so a password someone else gave this
    /// email first, before anyone proved it, stops working (GoTrue keeps the first sign-up's). The same one is fine.
    private func saveNewPassword(auth: AuthStore) async -> String? {
        let refused = await auth.setPassword(password)
        guard refused == nil || refused == AuthStore.Words.samePassword else { return refused }
        passwordSaved = true
        return nil
    }

    /// The code screen's "Send code again": a new account's, or Forgot password's. A tap inside the minute sends nothing.
    func resend(_ way: OnboardingAccount, auth: AuthStore) async {
        guard !busy, !resendWait.waiting else { return }
        busy = true
        defer { busy = false }
        let refused = way == .confirm ? await auth.sendSignUpCode(email: mail) : await auth.sendResetCode(email: mail)
        if let refused { return refuse(refused) }
        resent = true
        resendWait.start()
        AccessibilityNotification.Announcement("Code sent").post()
    }

    private func refuse(_ line: String) {
        message = line
        refusals += 1
        AccessibilityNotification.Announcement(line).post()
    }

    /// Continue with Apple or Google: `ask` puts its sheet up and signs in, then `then` is what comes next, given the
    /// person's name, and answers a line when it couldn't go on.
    func signIn(_ way: SignInWay, _ ask: () async -> AuthStore.SignInAnswer,
                then: (String?) async -> String?) async {
        guard !busy, !signingIn else { return }
        message = nil
        signInLine = nil
        asking = way
        defer { asking = nil }
        switch await ask() {
        case .cancelled: break
        case .refused(let line): refuse(way, line)
        case .signedIn(var name):
            if way == .apple { appleName = name ?? appleName; name = appleName }
            if let stuck = await then(name) { refuse(way, stuck) }
        }
    }

    /// Off the screen it was said on.
    func forgetSignInLine() { signInLine = nil }

    private func refuse(_ way: SignInWay, _ line: String) {
        signInLine = line
        switch way {
        case .apple: appleRefusals += 1
        case .google: googleRefusals += 1
        case .facebook: facebookRefusals += 1
        }
        AccessibilityNotification.Announcement(line).post()
    }
}

/// Log in's spots (onboarding 39, BP app `references/google-sign-in/SPEC.md`): the title where the icon circle was,
/// 81 pt higher than under it, Apple's pill 147 pt down and Google's 56 under it (onboarding 25), "or" midway to the
/// boxes.
enum LogInMetric {
    static let titleTop: CGFloat = 99
    static let scrollTop: CGFloat = 82
    // 10 and 7, down from 19.4 and 11 when Apple's pill came (onboarding 25): Forgot password? clears the Log in
    // pill over the keyboard on a 402 pt phone.
    static let pillTop: CGFloat = 10
    static let orGap: CGFloat = 7
}

/// The boxes (onboarding 34): each a small grey label over a white box; the hint on Create account and the new
/// password, the server's no, then Next right under them, as Instagram's (launch-ready 30). Log in adds "Forgot
/// password?" under Next; Forgot password's steps take the email, the code or the new password (onboarding 40).
struct AccountFields: View {
    @Bindable var form: AccountForm
    let way: OnboardingAccount
    /// What Next says and whether it may go on (`OnboardingStore.nextBar`).
    let next: OnboardingNext
    let submit: () -> Void
    /// Log in's Continue with Apple and Continue with Google (onboardings 25, 39).
    var apple: () -> Void = {}
    var google: () -> Void = {}
    /// Log in's Continue with Facebook (BP app friends 09).
    var facebook: () -> Void = {}
    /// Log in's "Forgot password?".
    var forgot: () -> Void = {}
    /// The code screen's "Send code again".
    var resend: () -> Void = {}

    /// Log in takes a phone number too, and has one now.
    private var takesPhone: Bool { way == .logIn && PhoneSignIn.isOn }
    private var phoned: Bool { way == .logIn && form.hasPhone }

    private enum Field { case email, password, code }
    @FocusState private var focus: Field?
    @State private var showPassword = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if way == .logIn { outsideFirst }
            if way == .forgot { OnboardingSubline("We'll email you a code.", color: Hue.hingeSub) }
            if way.takesCode {
                Text("We sent it to \(Text(form.mail).fontWeight(.semibold).foregroundStyle(Hue.ink)).")
                    .font(.apple(15))
                    .foregroundStyle(Hue.hingeSub)
                    .fixedSize(horizontal: false, vertical: true)
                    // Centred over the box, Next and Send code again, as its title is (onboarding-fixes 11).
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
            }
            VStack(alignment: .leading, spacing: 0) {
                if !way.takesCode && way != .newPassword {
                    box(takesPhone ? "Phone number or email" : "Email", .email,
                        top: way == .logIn ? LogInMetric.orGap : 24) {
                        TextField("", text: $form.email)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(way == .forgot || phoned ? .go : .next)
                            .accessibilityLabel(takesPhone ? "Phone number or email" : "Email")
                    }
                }
                if way.takesCode {
                    OnboardingCodeBox(code: $form.code, focused: focus == .code)
                        .focused($focus, equals: .code)
                        .padding(.top, 24)
                }
                if way != .forgot && !way.takesCode && !phoned {
                    box(way == .newPassword ? "New password" : "Password", .password) {
                        HStack(spacing: 0) {
                            Group {
                                if showPassword { TextField("", text: $form.password) } else { SecureField("", text: $form.password) }
                            }
                            .textContentType(way == .logIn ? .password : .newPassword)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .accessibilityLabel(way == .newPassword ? "New password" : "Password")
                            // Once there's something to show, as Instagram's.
                            if !form.password.isEmpty { eye }
                        }
                    }
                    .transition(.opacity)
                }
            }
            if way == .create || way == .newPassword {
                Text("\(AccountForm.newPasswordLength) or more characters")
                    .font(.apple(13))
                    .foregroundStyle(Hue.hingeSub)
                    .padding(.top, 12)
            }
            if let message = form.message ?? form.signInLine {
                Label { Text(message) } icon: { Image(systemName: "exclamationmark.circle.fill") }
                    .font(.apple(15))
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    // A wrong code's line sits centred with the rest of Enter the code (onboarding-fixes 11).
                    .multilineTextAlignment(way.takesCode ? .center : .leading)
                    .frame(maxWidth: way.takesCode ? .infinity : nil)
                    .padding(.top, 12)
                    .transition(.opacity.combined(with: .offset(y: 6)))
            }
            OnboardingNextBar(title: next.title, allowed: next.allowed, busy: form.busy, refused: form.refusals,
                              glass: true, action: submit)
                .disabled(form.signingIn)
                .padding(.top, 16)
            if way == .logIn, !phoned {
                link("Forgot password?", action: forgot).disabled(form.signingIn).transition(.opacity)
            }
            if way.takesCode {
                // Greyed out for a minute after each code (onboarding-fixes 07), saying Sent after a tap.
                let waiting = form.resendWait.waiting
                link(form.resent && waiting ? "Sent" : "Send code again", greyed: waiting, action: resend)
                    .disabled(waiting)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: waiting)
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: form.message ?? form.signInLine)
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: phoned)
        .onSubmit { if focus == .email && way != .forgot && !phoned { focus = .password } else { submit() } }
        .onAppear {
            focus = way.takesCode ? .code : way == .newPassword ? .password : .email
            Captcha.warm()  // the robot check's pass, made while they type
        }
    }

    /// ClassPass's order (onboardings 25, 39): Apple's pill, Google's, "or" on a hairline, then the boxes. A pill puts
    /// the keyboard away, so a refusal line has room above the Log in pill.
    private var outsideFirst: some View {
        VStack(spacing: LogInMetric.orGap) {
            VStack(spacing: 8) {
                OnboardingWhitePill(title: "Continue with Apple", symbol: "apple.logo", busy: form.asking == .apple,
                                    refused: form.appleRefusals, edge: true) { focus = nil; apple() }
                    .disabled(form.asking.map { $0 != .apple } ?? false)
                OnboardingWhitePill(title: "Continue with Google", busy: form.asking == .google,
                                    refused: form.googleRefusals, edge: true) { focus = nil; google() }
                    .disabled(form.asking.map { $0 != .google } ?? false)
                if FacebookSignIn.isOn {
                    // Facebook-blue glass, as on the Welcome (friends 13).
                    OnboardingWhitePill(title: "Continue with Facebook", logo: .facebookFWhite, busy: form.asking == .facebook,
                                        refused: form.facebookRefusals, glass: true,
                                        tint: Hue.facebookGlass) { focus = nil; facebook() }
                        .disabled(form.asking.map { $0 != .facebook } ?? false)
                }
            }
            .disabled(form.busy)
            HStack(spacing: 12) {
                hairline
                Text("or").font(.apple(13)).foregroundStyle(Hue.hingeSub)
                hairline
            }
            .accessibilityHidden(true)
        }
        .padding(.top, LogInMetric.pillTop)
    }

    private var hairline: some View { Hue.hingeSmall.opacity(0.4).frame(height: 1) }

    /// An ink link centred under Next, its words 16 pt under it (Instagram's Send code again, launch-ready 30's mock).
    private func link(_ title: String, greyed: Bool = false, action: @escaping () -> Void) -> some View {
        OnboardingLink(title: title, greyed: greyed, action: action)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)   // the link's 44 pt row puts its words 12 pt down
    }

    /// One box, Luma's: the small grey label 24 pt above it, a 46 pt white box with a thin grey edge, an ink line
    /// inside its edge while typing in it (mock v8 `.flabel`, `.field`; launch-ready 30).
    private func box<Input: View>(_ label: String, _ field: Field, top: CGFloat = 24,
                                  @ViewBuilder input: () -> Input) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            OnboardingFieldLabel(label, color: Hue.hingeSub)
                .accessibilityHidden(true)
            input()
                .font(.apple(17))
                .foregroundStyle(Hue.ink)
                .tint(Hue.ink)
                .focused($focus, equals: field)
                .onboardingField(focused: focus == field, white: true)
                .contentShape(Rectangle())
                .onTapGesture { focus = field }
        }
        .padding(.top, top)
    }

    /// Shows or hides the password, keeping the keyboard on it.
    private var eye: some View {
        Button {
            showPassword.toggle()
            focus = .password
        } label: {
            Image(systemName: showPassword ? "eye" : "eye.slash")
                .font(.glyph(17, weight: .medium))
                .foregroundStyle(Hue.hingeSub)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .padding(.trailing, -12)
        .accessibilityLabel(showPassword ? "Hide password" : "Show password")
    }
}

/// A 6-digit code, Luma's code box (mock v8 `.codebox`): six slots 22 pt apart in a 56 pt box, the digits typed, a dot
/// for each still to come, and a caret on the next. A field you can't see takes the typing, so iOS offers the code from
/// Mail or Messages over the keyboard. Enter the code's, ink on white (launch-ready 30), and the texted code's, white on
/// the night sky (BP app onboarding 82).
struct OnboardingCodeBox: View {
    @Binding var code: String
    /// The caller's `.focused` is on it.
    let focused: Bool
    var night = false

    /// The unseen field's caret, held after the last digit as the drawn one is.
    @State private var caret: TextSelection?

    var body: some View {
        if night {
            slots(ink: Hue.nightWords, dot: Hue.nightSlot, caret: Hue.brandDisc)
                .font(.displaySemi(26))
                .nightBox(focused: focused)
                .overlay { field }
                .frame(maxWidth: .infinity)
        } else {
            let shape = RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
            slots(ink: Hue.ink, dot: Hue.codeSlot, caret: Hue.ink)
                .font(.apple(26, weight: .semibold))
                .background(Hue.hingeWhite, in: shape)
                .whiteBoxEdge(shape, focused: focused)
                .overlay { field }
                .frame(maxWidth: .infinity)
        }
    }

    private func slots(ink: Color, dot: Color, caret: Color) -> some View {
        let digits = Array(code)
        return HStack(spacing: 22) {
            ForEach(0..<6, id: \.self) { i in
                ZStack {
                    if i < digits.count {
                        // At its own width: a 26 pt 6, 0 or 8 is wider than the 16 pt slot, which cut its edge
                        // (onboarding-fixes 13); the slots stay 22 pt apart.
                        Text(String(digits[i])).foregroundStyle(ink).fixedSize()
                    } else if i == digits.count, focused {
                        Capsule().fill(caret).frame(width: 2, height: 28)
                            .phaseAnimator([1.0, 0.0]) { $0.opacity($1) } animation: { _ in .linear(duration: 0.01).delay(0.53) }
                    } else {
                        Text("·").foregroundStyle(dot)
                    }
                }
                .frame(width: 16)
            }
        }
        .monospacedDigit()
        // The field over it reads the code out.
        .accessibilityHidden(true)
        // The box hugs the slots, 18 pt each side (242 pt, about 60% of a 402 pt phone), in the middle of the screen
        // (onboarding-fixes 04, Jesse's pick on the mock).
        .padding(.horizontal, 18)
        .frame(minHeight: 56)
    }

    private var field: some View {
        TextField("", text: $code, selection: $caret)
            .textContentType(.oneTimeCode)
            .keyboardType(.numberPad)
            .foregroundStyle(.clear)
            .tint(.clear)
            // The whole box is the field, so a touch and hold anywhere on it gets Paste (onboarding-fixes 02): a
            // text field is as tall as its font's line, so its unseen font is the box's height, not the digits'.
            .font(.glyph(44))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel("Code")
            .onChange(of: code) { old, typed in
                let kept = AccountForm.code(after: old, typed: typed)
                if kept != typed { code = kept }
            }
            // A tap on the box mustn't move where the next digit goes; Select and Select All still select.
            .onChange(of: caret) { _, now in
                guard case let .selection(range)? = now?.indices, range.isEmpty,
                      range.lowerBound != code.endIndex else { return }
                caret = TextSelection(insertionPoint: code.endIndex)
            }
    }
}
