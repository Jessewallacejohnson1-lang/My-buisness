//
//  OnboardingPhone.swift
//  Block Party — phone sign-in's two steps (BP app onboarding 17): "What's your phone number?" and "Enter the code",
//  on Follow places' night sky (BP app onboarding 82, Jesse's "night sky", 2027-01-01; mock v3, BP app
//  `references/phone-sign-in-today/mock.html`). Each question types itself as the pages after it do, then its box,
//  Next and the number pad come in. One screen of its own, over onboarding's Welcome and Log in, and over Settings
//  to change your number.
//

import SwiftUI

/// Phone sign-in's one switch. Off, the app is as it was before it (Continue with email, Log in with an email,
/// no number in Settings): no texts go until Jesse's Twilio account is open, and nobody meets a code that never
/// comes. DEBUG `-phone-sign-in` shows it on.
nonisolated enum PhoneSignIn {
    private static let textsWork = false

    static var isOn: Bool { textsWork || LaunchFlags.has(.phoneSignIn) }

    #if DEBUG
    /// `-phone-sign-in stand-in`: no text goes and no code is checked (`PhoneForm.app`).
    static var standsIn: Bool { LaunchFlags.value(.phoneSignIn) == "stand-in" }
    #endif
}

/// Where a text may go (Jesse, 2026-11-23: two countries, so a bad day costs $10.58 and not $131). Both are +1
/// and ten digits, so only the flag differs.
nonisolated enum PhoneCountry: String, CaseIterable, Identifiable {
    case us, canada

    var id: String { rawValue }
    var flag: String { self == .us ? "🇺🇸" : "🇨🇦" }
    var name: String { self == .us ? "United States" : "Canada" }
    static let code = "+1"
}

/// A +1 number, as typed, sent and shown.
nonisolated enum PhoneNumber {
    static let length = 10

    /// The ten digits in what was typed, pasted or filled in: "+1 (320) 555-0142" is 3205550142.
    static func digits(_ text: String) -> String {
        var digits = text.filter { $0.isASCII && $0.isNumber }
        if digits.count > length, digits.hasPrefix("1") { digits.removeFirst() }
        return String(digits.prefix(length))
    }

    /// "320 555 0142".
    static func spaced(_ digits: String) -> String {
        [digits.prefix(3), digits.dropFirst(3).prefix(3), digits.dropFirst(6)]
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// As the server takes it.
    static func sent(_ digits: String) -> String { PhoneCountry.code + digits }

    /// Ten digits, or eleven with the 1, and nothing an email has: Log in's one box holds a phone number.
    static func looksLike(_ text: String) -> Bool {
        let typed = text.trimmingCharacters(in: .whitespaces)
        let count = typed.filter(\.isNumber).count
        return typed.allSatisfy { $0.isASCII && ($0.isNumber || "+()-. ".contains($0)) }
            && (count == length || (count == length + 1 && digits(typed).count == length && typed.first { $0.isNumber } == "1"))
    }
}

/// What's typed on the two steps, and the server's answers.
@MainActor @Observable
final class PhoneForm: Identifiable {
    enum Stage { case number, code }

    /// The server, or a test's stand-in.
    struct Calls {
        var send: (String) async -> String?
        var verify: (_ code: String, _ phone: String) async -> AuthStore.CodeAnswer
        var signOut: () async -> Void
        /// When a number was last texted, nil for just now.
        var sentAt: (_ phone: String) -> Date? = { _ in nil }
    }

    static let codeLength = 6
    /// The box's shake, then it empties.
    static let shake: Duration = .milliseconds(340)

    /// Settings' change of number, not a sign-in.
    let changing: Bool
    var country = PhoneCountry.us
    var digits: String { didSet { if digits != oldValue { line = nil } } }
    var code = "" { didSet { if !code.isEmpty, code != oldValue { line = nil } } }
    private(set) var stage: Stage
    /// The step's question has typed itself: its box, Next and the number pad are in. Back shows the number whole.
    var typed = false
    private(set) var busy = false
    /// Why the server said no, in the small line's place until you type.
    private(set) var line: String?
    /// Bumped on each no, for Next's shake, and on each wrong code, for the box's.
    private(set) var refusals = 0
    private(set) var wrongs = 0
    /// Send code again went: its link says Sent while it waits. It is greyed out for a minute after each text.
    private(set) var resent = false
    let resendWait = ResendWait()
    /// The code that was right: what's left is what comes after it, and a retry sends no code again.
    private(set) var right: String?
    var checked: Bool { right != nil }
    /// A right code, and what comes next on its way: Next's wheel turns till the screen has gone.
    var goingOn: Bool { checked && busy }
    /// Back goes from the code to the number, to fix it. A number typed on Log in is fixed there, and a right code is
    /// spent: from those Back closes the screen.
    var stepsBack: Bool { stage == .code && !checked && !fromLogIn }

    private let fromLogIn: Bool
    private let calls: Calls
    /// The number this account has now, which a change can't be to.
    private let current: String?
    private var out: Task<Void, Never>?

    /// `texted`: Log in already texted this number, so it opens on the code.
    init(changing: Bool = false, texted digits: String? = nil, current: String? = nil, calls: Calls) {
        self.changing = changing
        self.digits = digits ?? ""
        self.current = current.map(PhoneNumber.digits)
        self.calls = calls
        fromLogIn = digits != nil
        stage = digits == nil ? .number : .code
        if let digits { wait(from: digits) }
    }

    /// Signing in or up, on the Welcome and Log in.
    static func signIn(texted digits: String? = nil) -> PhoneForm {
        let auth = AuthStore.shared
        return PhoneForm(texted: digits, calls: app(Calls(
            send: { await auth.sendCode(to: $0) },
            verify: { await auth.verifyCode($0, for: $1) },
            signOut: { await auth.signOut() },
            sentAt: { auth.texted[$0] })))
    }

    /// Settings' Phone number: the signed-in account's new one.
    static func change() -> PhoneForm {
        let auth = AuthStore.shared
        return PhoneForm(changing: true, current: auth.phone, calls: app(Calls(
            send: { await auth.sendChangeCode(to: $0) },
            verify: { await auth.verifyChangeCode($0, for: $1) },
            signOut: {},
            sentAt: { auth.texted["change " + $0] })))
    }

    /// The server, or under DEBUG `-phone-sign-in stand-in` answers a second later with nothing sent: 000 000 0000
    /// can't be texted, 000000 is a wrong code, any other goes on.
    private static func app(_ calls: Calls) -> Calls {
        #if DEBUG
        if PhoneSignIn.standsIn {
            return Calls(
                send: { try? await Task.sleep(for: .seconds(1)); return $0 == "+10000000000" ? AuthStore.Words.notTexted : nil },
                verify: { code, _ in try? await Task.sleep(for: .seconds(1)); return code == "000000" ? .wrong : .right },
                signOut: {})
        }
        #endif
        return calls
    }

    var canSend: Bool { digits.count == PhoneNumber.length }
    var canVerify: Bool { code.count == Self.codeLength }

    /// Next on the number: texts the code and goes on to its step. Short of ten digits Next shakes instead.
    @discardableResult
    func send() -> Task<Void, Never>? {
        guard canSend, !busy else { return nil }
        if digits == current { refuse(AuthStore.Words.samePhone); return nil }
        let number = digits
        return text(number) { [self] in
            // Typed on while it was out: the code went to the number sent.
            digits = number
            resent = false
            go(to: .code)
        }
    }

    /// Send code again: to the same number. A tap inside the minute sends nothing.
    @discardableResult
    func resend() -> Task<Void, Never>? {
        guard !busy, !checked, !resendWait.waiting else { return nil }
        return text(digits) { [self] in
            resent = true
            AccessibilityNotification.Announcement("Code sent").post()
        }
    }

    private func text(_ number: String, _ went: @escaping () -> Void) -> Task<Void, Never> {
        busy = true
        let task = Task {
            let refused = await calls.send(PhoneNumber.sent(number))
            guard !Task.isCancelled else { return }
            busy = false
            if let refused { return refuse(refused) }
            wait(from: number)
            went()
        }
        out = task
        return task
    }

    /// Send code again's minute, from when `number` was texted: Next on one just texted sends nothing (`AuthStore`).
    private func wait(from number: String) { resendWait.start(from: calls.sentAt(PhoneNumber.sent(number)) ?? .now) }

    /// Next on the code: checks it, then runs `done` (what comes next), which answers a line when it couldn't go on.
    @discardableResult
    func verify(_ done: @escaping () async -> String?) -> Task<Void, Never>? {
        guard canVerify, !busy else { return nil }
        busy = true
        let typed = code
        let task = Task {
            if !checked {
                let answer = await calls.verify(typed, PhoneNumber.sent(digits))
                // Left as the answer landed: nobody is signed in behind them.
                if Task.isCancelled {
                    if answer == .right { await calls.signOut() }
                    return
                }
                switch answer {
                case .right:
                    right = typed
                case .wrong:
                    return await wrong(typed)
                case .refused(let words):
                    busy = false
                    return refuse(words)
                }
            }
            let stuck = await done()
            guard !Task.isCancelled, let stuck else { return }
            busy = false
            refuse(stuck)
        }
        out = task
        return task
    }

    /// The chevron, and a swipe from the left edge: from the code to the number, kept. False when the screen closes.
    func back() -> Bool {
        guard stepsBack else { close(); return false }
        leave()
        go(to: .number)
        return true
    }

    /// Out of the screen. A right code whose next step never loaded (no signal) is signed out, so nobody is left half in.
    func close() {
        leave()
        if checked, !changing { Task { await calls.signOut() } }
    }

    /// What the server still has out answers nobody.
    private func leave() {
        out?.cancel()
        out = nil
        busy = false
    }

    private func go(to new: Stage) {
        typed = new == .number
        code = ""
        line = nil
        stage = new
    }

    /// The line says so at once; the box shakes, then empties.
    private func wrong(_ typed: String) async {
        busy = false
        wrongs += 1
        Haptics.error()
        say(AuthStore.Words.wrongCode)
        try? await Task.sleep(for: Self.shake)
        if code == typed { code = "" }
    }

    /// Next shakes, with its own buzz.
    private func refuse(_ words: String) {
        refusals += 1
        say(words)
    }

    private func say(_ words: String) {
        line = words
        AccessibilityNotification.Announcement(words).post()
    }
}

/// The mock's measures (BP app `references/phone-sign-in-today/mock.html`, at 402 x 874 pt).
private enum PhoneMetric {
    /// The question: Inter Tight SemiBold 33 on a 36 pt line, in two lines' room 122 pt down, a one-line question on
    /// the lower one, so both steps' boxes sit in one spot.
    static let size: CGFloat = 33
    static let line: CGFloat = 36
    static let top: CGFloat = 122
    /// SwiftUI sits a taller line's words lower than the mock's, measured.
    static let nudge: CGFloat = -3.8
    /// Before its first letter.
    static let lead = 0.25
    /// The boxes: 46 pt under it, 56 tall, 20 pt in, 8 pt between the flag's and the number's.
    static let gap: CGFloat = 46
    static let box: CGFloat = 56
    static let side: CGFloat = 20
    static let between: CGFloat = 8
    static let flag: CGFloat = 113
    static let digits: CGFloat = 22
    /// The small line under them, then the link's 44 pt row.
    static let under: CGFloat = 14
    /// Next, 12 pt over the number pad, and the line about texts 12 pt over Next.
    static let lift: CGFloat = 12
    /// The chevron's row, as onboarding's.
    static let back = CGPoint(x: 6, y: 54)
    /// On a phone too short for all that (the iPhone SE) the room over the question and over the boxes gives way, the
    /// chevron rises, and iOS 26 draws its keypad 20 pt higher than it says (measured).
    static let shortTop: CGFloat = 24
    static let shortGap: CGFloat = 14
    static let shortBack: CGFloat = 20
    static let shortKeypad: CGFloat = 20
}

/// The two steps on one screen: the night sky, the chevron and Next stay, the step between them changes.
struct PhoneSignInScreen: View {
    @Bindable var form: PhoneForm
    /// Onboarding's own, which moves the code off the number on the sky; Settings' cover has its own.
    var swipe = StepSwipe()
    /// Out: back to the Welcome, Log in or Settings.
    let close: () -> Void
    /// The code is right: on to what comes next, or a line when it couldn't.
    let done: () async -> String?

    private enum Field { case number, code }
    @FocusState private var typing: Field?
    @AccessibilityFocusState private var heading: Bool
    /// What the number's field holds; `form.digits` is the number.
    @State private var typed = ""
    @State private var screenHeight: CGFloat = 874
    @State private var whyOpen = false
    @State private var countryOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var short: Bool { screenHeight < BigArt.shortScreen }

    var body: some View {
        ZStack(alignment: .topLeading) {
            OnboardingBackdrop(night: true)
            VStack(spacing: 0) {
                ZStack {
                    switch form.stage {
                    case .number: numberStep.transition(.opacity)
                    case .code: codeStep.followsSwipe(swipe, when: form.stepsBack)
                        .transition(swipe.on ? .move(edge: .trailing) : .opacity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                // In the tree only once the question has typed: glass ignores opacity (swift-traps).
                if form.typed {
                    next.transition(reduceMotion ? .opacity : .offset(y: TypedMetric.rise).combined(with: .opacity))
                }
            }
            .padding(.bottom, short ? PhoneMetric.shortKeypad : 0)
            .contentShape(Rectangle())
            .onTapGesture { skip() }
            .ignoresSafeArea(.container, edges: .top)
            BackButton(ink: .white) { if !form.back() { typing = nil; close() } }
                .padding(.leading, PhoneMetric.back.x)
                .padding(.top, short ? PhoneMetric.shortBack : PhoneMetric.back.y)
                .ignoresSafeArea(.container, edges: .top)
                .accessibilitySortPriority(1)
        }
        .animation(.linear(duration: reduceMotion ? 0.2 : TypedScript.leave), value: form.stage)
        .animation(reduceMotion ? nil : Motion.outQuint(TypedMetric.riseTime), value: form.typed)
        // White words and a dark number pad, whatever the phone is set to.
        .environment(\.colorScheme, .dark)
        // Large text grows the words, never under Next, as on the typed pages.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear { focus(); Captcha.warm() }
        .onChange(of: form.stage) { focus() }
        .onChange(of: form.typed) { focus() }
        .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom } action: {
            screenHeight = $0
        }
        .sheet(isPresented: $countryOpen, onDismiss: focus) { countrySheet }
        .sheet(isPresented: $whyOpen, onDismiss: focus) { whySheet }
    }

    /// The number pad, once the question has typed; VoiceOver hears the question first.
    private func focus() {
        typed = form.digits
        guard form.typed else { typing = nil; return }
        if voiceOver { heading = true } else { typing = form.stage == .number ? .number : .code }
    }

    /// A tap anywhere shows the words and the rest at once.
    private func skip() {
        guard !form.typed else { return }
        withAnimation(.easeOut(duration: TypedScript.skip)) { form.typed = true }
    }

    // MARK: The number

    private var numberStep: some View {
        VStack(spacing: 0) {
            question("What’s your phone\nnumber?", spoken: "What’s your phone number?")
            VStack(spacing: 0) {
                HStack(spacing: PhoneMetric.between) {
                    countryBox
                    numberBox
                }
                .padding(.horizontal, PhoneMetric.side)
                small(Text("Only you see this."))
                if !form.changing {
                    OnboardingLink(title: "What if my number changes?", ink: .white) { whyOpen = true }
                        .padding(.top, 2)
                }
                Spacer(minLength: 4)
                Text("We'll text you a code. Message and data rates may apply.")
                    .font(.apple(13))
                    .foregroundStyle(Hue.nightSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PhoneMetric.side)
                    .padding(.bottom, PhoneMetric.lift)
            }
            .typedRest(form.typed)
        }
    }

    private var countryBox: some View {
        Button { countryOpen = true } label: {
            HStack(spacing: 0) {
                Text(form.country.flag).appleFont(20).fixedSize()
                Text(PhoneCountry.code).appleFont(15).lineLimit(1).fixedSize().padding(.leading, 10)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .font(.glyph(13, weight: .bold))
                    .foregroundStyle(Hue.nightMark)
            }
            .foregroundStyle(Hue.nightWords)
            .padding(.leading, 16)
            .padding(.trailing, 15)
            .frame(width: PhoneMetric.flag)
            .frame(minHeight: PhoneMetric.box)
            .nightBox(focused: false, fill: .clear)
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Country, \(form.country.name), \(PhoneCountry.code)")
    }

    /// The number in its groups, over a field you can't see: rewriting the field's own words as they were typed
    /// lost digits typed fast.
    private var numberBox: some View {
        HStack(spacing: 2) {
            Text(PhoneNumber.spaced(form.digits))
                .font(.displaySemi(PhoneMetric.digits))
                .monospacedDigit()
                .foregroundStyle(Hue.nightWords)
            if typing == .number { PhoneCaret() }
        }
        .accessibilityHidden(true)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, minHeight: PhoneMetric.box, alignment: .leading)
        .nightBox(focused: typing == .number)
        .overlay {
            TextField("", text: $typed)
                .textContentType(.telephoneNumber)
                .keyboardType(.numberPad)
                .focused($typing, equals: .number)
                .foregroundStyle(.clear)
                .tint(.clear)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Phone number")
                .onChange(of: typed) { _, now in
                    form.digits = PhoneNumber.digits(now)
                    if form.digits != now { typed = form.digits }
                }
        }
        .onTapGesture { typing = .number }
    }

    // MARK: The code

    private var codeStep: some View {
        VStack(spacing: 0) {
            question("Enter the code", spoken: "Enter the code")
            VStack(spacing: 0) {
                OnboardingCodeBox(code: $form.code, focused: typing == .code, night: true)
                    .focused($typing, equals: .code)
                    // A right code stays, and the number pad with it, till the next step loads.
                    .onChange(of: form.code) { if let right = form.right, form.code != right { form.code = right } }
                    .modifier(HingeShake(trigger: form.wrongs, way: (-8, 7, -4, 2), seconds: 0.34))
                small(Text("We texted it to \(Text(PhoneNumber.spaced(form.digits)).fontWeight(.semibold).foregroundStyle(Hue.nightWords))."))
                // Greyed out for a minute after each text, saying Sent after a tap, as Enter the code's for an email.
                let waiting = form.resendWait.waiting
                OnboardingLink(title: form.resent && waiting ? "Sent" : "Send code again", greyed: waiting, ink: .white,
                               grey: Hue.nightOff) { form.resend() }
                    .disabled(waiting || form.checked)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: waiting)
                    .padding(.top, 2)
            }
            .typedRest(form.typed)
        }
    }

    // MARK: Shared

    /// The room over the question, taken first and given up first, then its two lines' room, then the boxes' gap.
    private func question(_ words: String, spoken: String) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(minHeight: PhoneMetric.shortTop, maxHeight: PhoneMetric.top)
            TypedWords(script: TypedScript.timed(TypedScript.question(words), lead: PhoneMetric.lead), spoken: spoken,
                       color: Hue.nightWords, alignment: .center, size: PhoneMetric.size, line: PhoneMetric.line,
                       typed: $form.typed, focused: $heading)
                .frame(minHeight: PhoneMetric.line * 2, alignment: .bottom)
                .offset(y: PhoneMetric.nudge)
                .padding(.horizontal, PhoneMetric.side)
            Color.clear.frame(minHeight: PhoneMetric.shortGap, maxHeight: PhoneMetric.gap)
        }
        .layoutPriority(1)
    }

    /// The one line under the boxes: who sees it or where it went, or the server's no until you type.
    private func small(_ words: Text) -> some View {
        Group {
            if let no = form.line {
                // On one line where it fits, else a line for each sentence.
                ViewThatFits(in: .horizontal) {
                    refusal(no)
                    refusal(no.replacing(". ", with: ".\n", maxReplacements: 1))
                }
                .foregroundStyle(Hue.nightWords)
                .padding(.horizontal, PhoneMetric.side)
                .transition(.opacity)
            } else {
                words
                    .foregroundStyle(Hue.nightSoft)
                    .transition(.opacity)
            }
        }
        .font(.apple(15))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, PhoneMetric.under)
        .animation(.easeOut(duration: 0.16), value: form.line)
    }

    private func refusal(_ words: String) -> some View {
        Label { Text(words).multilineTextAlignment(.center) } icon: { Image(systemName: "exclamationmark.circle.fill") }
    }

    private var next: some View {
        let code = form.stage == .code
        return OnboardingNextBar(title: "Next", allowed: code ? form.canVerify : form.canSend, busy: form.busy,
                                 refused: form.refusals, glass: true, night: true, id: "phone-next") {
            if code { form.verify(done) } else { form.send() }
        }
        .padding(.horizontal, TypedMetric.pillSide)
        .padding(.bottom, PhoneMetric.lift)
    }

    // MARK: The two sheets, Apple's

    private var countrySheet: some View {
        sheet("Country", height: 170) {
            VStack(spacing: 0) {
                ForEach(PhoneCountry.allCases) { country in
                    Button {
                        Haptics.selection()
                        form.country = country
                        countryOpen = false
                    } label: {
                        HStack(spacing: 12) {
                            Text(country.flag)
                            Text(country.name)
                            Spacer(minLength: 8)
                            Text(PhoneCountry.code).foregroundStyle(Hue.nightMark)
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(Hue.brandDisc)
                                .opacity(form.country == country ? 1 : 0)
                        }
                        .font(.apple(17))
                        .foregroundStyle(Hue.nightWords)
                        .frame(minHeight: 46)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.softRow(reach: CGSize(width: 8, height: 0))))
                    .accessibilityAddTraits(form.country == country ? .isSelected : [])
                }
            }
        }
    }

    private var whySheet: some View {
        sheet("What if my number changes?", height: 186) {
            Text("Your number is how you log in. Got a new one? Log in with your old number, then change it in Settings.")
                .font(.apple(15))
                .foregroundStyle(Hue.nightSoft)
                .fixedSize(horizontal: false, vertical: true)
            OnboardingNextBar(title: "Got it", glass: true, night: true, id: "phone-why-close") { whyOpen = false }
                .padding(.top, 6)
        }
    }

    private func sheet<Content: View>(_ title: String, height: CGFloat, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .appleFont(19, weight: .semibold)
                .foregroundStyle(Hue.nightWords)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.horizontal, 22)
        .padding(.top, 33)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Hue.nightSheet)
        .environment(\.colorScheme, .dark)
    }
}

extension View {
    /// A box on the night sky: faint white, a thin edge, white and thicker while typed in.
    func nightBox(focused: Bool, fill: Color = Hue.nightBox) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.nightBox, style: .continuous)
        return background(fill, in: shape)
            .overlay(shape.strokeBorder(focused ? Hue.nightWords : Hue.nightBoxEdge, lineWidth: focused ? 1.5 : 1))
            .contentShape(shape)
    }
}

/// The blinking caret where the number's next digit goes (the mock's 2 x 24).
private struct PhoneCaret: View {
    @State private var shown = Date()

    var body: some View {
        // Not a phase animator: its delay held the caret back half a second as the digits moved it.
        TimelineView(.periodic(from: .now, by: 0.5)) { tick in
            Capsule().fill(Hue.brandDisc).frame(width: 2, height: 24)
                .opacity(Int(tick.date.timeIntervalSince(shown) * 2) % 2 == 0 ? 1 : 0)
        }
    }
}

/// A sideways shake, in points: a wrong code's box, and a refused link's row. Reduce Motion skips it.
struct HingeShake: ViewModifier {
    let trigger: Int
    let way: (CGFloat, CGFloat, CGFloat, CGFloat)
    let seconds: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: reduceMotion ? 0 : trigger) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            LinearKeyframe(way.0, duration: seconds / 5)
            LinearKeyframe(way.1, duration: seconds / 5)
            LinearKeyframe(way.2, duration: seconds / 5)
            LinearKeyframe(way.3, duration: seconds / 5)
            LinearKeyframe(0, duration: seconds / 5)
        }
    }
}
