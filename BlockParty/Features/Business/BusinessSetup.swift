//
//  BusinessSetup.swift
//  Block Party — the business setup (BP app docs/plans/business-accounts, ticket 03; screens 2, 4 and 5 of
//  `references/business-screens/mock.html`, Jesse's yes 2026-12-05 and 2026-12-06): Find your business, Confirm it's
//  yours, the code, then "You're all set" or "We'll check it". From sign-up it starts at Find; from a Place page's
//  "Is this your business?", at Confirm. Closing it before the proof leaves a normal account; once a code was
//  sent, the Claim waits for Jesse's check as a request does.
//

import SwiftUI

/// Where the setup is, and what each answer from the server moves it to.
@MainActor
@Observable
final class ClaimFlow {
    enum Step: Equatable { case find, match, confirm, code, linked, waiting }

    private(set) var step: Step
    /// It started at Find, so Confirm's back goes there.
    let fromFind: Bool
    var query = ""
    /// nil until the first answer for what's typed.
    private(set) var matches: [PlaceMatch]?
    private(set) var picked: PlaceMatch?
    /// The email's part before the @.
    var local = ""
    var code = ""
    private(set) var sentTo: String?
    private(set) var busy = false
    /// The server's no, in plain words, on the screen it happened on.
    private(set) var line: String?
    /// Bumped on a wrong code: the pill shakes.
    private(set) var wrongs = 0
    private let api: ClaimAPI

    init(api: ClaimAPI, start: OwnerModel.Setup) {
        self.api = api
        switch start {
        case .find:
            step = .find
            fromFind = true
        case .place(let place):
            step = .confirm
            picked = place
            fromFind = false
        }
    }

    /// The match for what's typed now; an empty box clears the list.
    func search() async {
        let typed = query.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else { matches = nil; return }
        do {
            let found = try await api.match(typed)
            guard !Task.isCancelled else { return }
            matches = found
            line = nil
        } catch {
            if !Task.isCancelled { line = "No connection. Try again." }
        }
    }

    /// A tap on a match: "Is this your business?", with its picture and name.
    func pick(_ place: PlaceMatch) {
        picked = place
        line = nil
        step = .match
    }

    /// Yes, it's mine: on to the proof.
    func confirm() {
        step = .confirm
    }

    /// No, or Confirm's back: to Find.
    func back() {
        line = nil
        step = .find
    }

    /// Send code: the Claim, then its code to the Place's own email. A Place whose code can't go waits for Jesse.
    func send() async {
        guard let picked, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await api.claim(picked, typed: fromFind ? query : nil)
            sentTo = try await api.sendCode(ClaimAPI.local(local))
            line = nil
            step = .code
        } catch {
            let text = (error as? SupabaseError)?.message ?? ""
            // The email couldn't go (no sender, a shared domain, five codes sent): the Claim waits for Jesse instead.
            if ["claim_email_failed", "claim email:", "claim_shared_domain", "claim_code_limit"].contains(where: text.contains) {
                step = .waiting
            } else {
                line = ClaimAPI.words(error)
            }
        }
    }

    /// "I don't have one", or a Place with no email of its own: the Claim waits for Jesse's check.
    func request() async {
        guard let picked, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await api.claim(picked, typed: fromFind ? query : nil)
            step = .waiting
        } catch {
            line = ClaimAPI.words(error)
        }
    }

    func check() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if try await api.check(code.filter(\.isNumber)) {
                step = .linked
            } else {
                line = "That code didn't work."
                wrongs += 1
            }
        } catch {
            line = ClaimAPI.words(error)
            wrongs += 1
        }
    }

    /// "I didn't get the code": another one.
    func resend() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            sentTo = try await api.sendCode(ClaimAPI.local(local))
            line = "Sent again."
        } catch {
            line = ClaimAPI.words(error)
        }
    }
}

/// The setup, full screen. `done` closes it; the owner's state is read again then.
struct BusinessSetup: View {
    @State private var flow: ClaimFlow
    let done: (_ seePage: PlaceMatch?) -> Void
    @Environment(SearchModel.self) private var search
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(api: ClaimAPI, start: OwnerModel.Setup, done: @escaping (_ seePage: PlaceMatch?) -> Void) {
        let flow = ClaimFlow(api: api, start: start)
        #if DEBUG
        // AXe can't type on the simulator: `-business-find <name>` fills Find's box (business-accounts 03).
        if let typed = LaunchFlags.value(.businessFind) { flow.query = typed }
        #endif
        _flow = State(initialValue: flow)
        self.done = done
    }

    var body: some View {
        ZStack {
            Hue.paper.ignoresSafeArea()
            Group {
                switch flow.step {
                case .find: find
                case .match: match
                case .confirm: confirm
                case .code: codeStep
                case .linked: ending(linked: true)
                case .waiting: ending(linked: false)
                }
            }
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                              removal: .opacity))
        }
        .animation(reduceMotion ? nil : Motion.outQuint(0.34), value: flow.step)
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: flow.line)
    }

    // MARK: - Find your business (screen 2)

    private var find: some View {
        VStack(alignment: .leading, spacing: 0) {
            topButton("chevron.left", label: "Close") { done(nil) }
            title("Find your business")
            OnboardingSearchField(prompt: "Your business's name", query: $flow.query)
                .padding(.top, 20)
            problem
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(flow.matches ?? []) { place in
                        Button { Haptics.selection(); flow.pick(place) } label: { MatchRow(place: place, item: item(place)) }
                            .buttonStyle(.press(.row))
                    }
                    if flow.matches?.isEmpty == true {
                        Text("No matches")
                            .font(.sans(16))
                            .foregroundStyle(Hue.inkSecondary)
                            .padding(.top, 20)
                    }
                }
                .padding(.top, 12)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, 20)
        // A new letter cancels the last read, so an older answer never lands over a newer one.
        .task(id: flow.query) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await flow.search()
        }
    }

    /// The Place as Search has it, for its logo.
    private func item(_ place: PlaceMatch) -> SearchItem? {
        search.items.first { $0.entryId == place.entryId }
    }

    // MARK: - Is this your business? (Jesse, 2026-12-06: "showing them there pfp and name they click yes and we veirfy")

    @ViewBuilder private var match: some View {
        if let place = flow.picked {
            VStack(spacing: 0) {
                topButton("chevron.left", label: "Back") { flow.back() }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
                logo(side: 120)
                Text(place.isPage ? "Is this your page?" : "Is this your business?")
                    .font(.display(28))
                    .foregroundStyle(Hue.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 26)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 2) {
                    Text(place.name).font(.sansSemibold(17)).foregroundStyle(Hue.ink)
                    if let line = place.address?.split(separator: ",").first {
                        Text(line).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .accessibilityElement(children: .combine)
                Spacer()
                pill("Yes, it's mine", allowed: true) { flow.confirm() }
                OnboardingLink(title: "No") { flow.back() }
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Confirm it's yours (screen 4)

    @ViewBuilder private var confirm: some View {
        if let place = flow.picked {
            VStack(alignment: .leading, spacing: 0) {
                if flow.fromFind {
                    topButton("chevron.left", label: "Back") { flow.back() }
                } else {
                    topButton("xmark", label: "Close") { done(nil) }
                }
                MatchRow(place: place, item: item(place))
                title("Confirm it's yours").padding(.top, 14)
                if let domain = place.emailDomain {
                    sub("We'll send a code to your email at \(domain).")
                    HStack(spacing: 0) {
                        TextField("", text: $flow.local, prompt: Text("you").foregroundStyle(Hue.inkSecondary))
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("Email, before @\(domain)")
                        Text("@\(domain)").foregroundStyle(Hue.inkSecondary).lineLimit(1).accessibilityHidden(true)
                    }
                    .font(.apple(16))
                    .onboardingField()
                    .padding(.top, 20)
                    problem
                    pill("Send code", allowed: !ClaimAPI.local(flow.local).isEmpty) { await flow.send() }
                        .padding(.top, 16)
                    OnboardingLink(title: "I don't have one") { Task { await flow.request() } }
                        .frame(maxWidth: .infinity)
                        .disabled(flow.busy)
                } else {
                    sub("We'll check that it's yours, then let you know.")
                    problem
                    pill("Send request", allowed: true) { await flow.request() }
                        .padding(.top, 24)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - The code (screen 4)

    private var codeStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            topButton("xmark", label: "Close") { done(nil) }
            title("Enter the confirmation code")
            sub("Enter the 6-digit code we sent to \(flow.sentTo ?? "your email").")
            TextField("", text: $flow.code, prompt: Text("Confirmation code").foregroundStyle(Hue.inkSecondary))
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .font(.apple(17))
                .onboardingField(focused: true)
                .padding(.top, 20)
            problem
            pill("Next", allowed: flow.code.filter(\.isNumber).count == 6) { await flow.check() }
                .padding(.top, 16)
            OnboardingLink(title: "I didn't get the code") { Task { await flow.resend() } }
                .frame(maxWidth: .infinity)
                .disabled(flow.busy)
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    // MARK: - The endings (screen 5)

    private func ending(linked: Bool) -> some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack(alignment: .bottomTrailing) {
                logo(side: 104)
                Image(systemName: linked ? "checkmark" : "clock")
                    .font(.glyph(15, weight: .bold))
                    .foregroundStyle(linked ? Hue.surface : Hue.ink)
                    .frame(width: 32, height: 32)
                    .background(linked ? Hue.open : Hue.onboardingField, in: Circle())
                    .overlay { Circle().strokeBorder(Hue.paper, lineWidth: 3) }
                    .offset(x: 2, y: -2)
                    .accessibilityHidden(true)
            }
            Text(linked ? "You're all set" : "We'll check it")
                .font(.display(28))
                .foregroundStyle(Hue.ink)
                .padding(.top, 26)
                .accessibilityAddTraits(.isHeader)
            Text(linked ? "You run \(flow.picked?.name ?? "your business")'s page." : "We'll check that it's yours, then let you know.")
                .font(.sans(16))
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            Spacer()
            pill(linked ? "See your page" : "Done", allowed: true) { done(linked ? flow.picked : nil) }
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 24)
        .sensoryFeedback(.success, trigger: flow.step == .linked)
    }

    @ViewBuilder private func logo(side: CGFloat) -> some View {
        if let place = flow.picked { MatchMark(place: place, item: item(place), side: side) }
    }

    // MARK: - Parts

    private func title(_ words: String) -> some View {
        Text(words)
            .font(.display(28))
            .foregroundStyle(Hue.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func sub(_ words: String) -> some View {
        Text(words)
            .font(.sans(16))
            .foregroundStyle(Hue.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
    }

    @ViewBuilder private var problem: some View {
        if let line = flow.line {
            Label { Text(line) } icon: { Image(systemName: "exclamationmark.circle.fill") }
                .font(.apple(15))
                .foregroundStyle(Hue.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .transition(.opacity)
        }
    }

    private func topButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button { Haptics.selection(); action() } label: {
            Image(systemName: symbol)
                .font(.glyph(20, weight: .medium))
                .foregroundStyle(Hue.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(label)
        .padding(.leading, -12)
        .padding(.top, 8)
    }

    /// The setup's black pill, Onboarding's Next: a spinner while the server answers, faded until it may go, a shake
    /// on a wrong code.
    private func pill(_ words: String, allowed: Bool, action: @escaping () async -> Void) -> some View {
        OnboardingNextBar(title: words, allowed: allowed, busy: flow.busy, refused: flow.wrongs, account: true) {
            Task { await action() }
        }
    }
}

/// A match as Search draws a place: its logo, its name, then its street. VoiceOver reads the name, then the street.
private struct MatchRow: View {
    let place: PlaceMatch
    let item: SearchItem?

    var body: some View {
        HStack(spacing: 14) {
            MatchMark(place: place, item: item, side: SearchMetric.avatar)
            VStack(alignment: .leading, spacing: 1) {
                Text(place.name).font(.sans(17)).foregroundStyle(Hue.ink)
                // Its street, as Search shows a place: the town is the same for all.
                if let street = place.address?.split(separator: ",").first {
                    Text(street).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 74)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A match's picture: a Place's logo as Search draws it, else its own picture (an Organizer page's), else its letter.
private struct MatchMark: View {
    let place: PlaceMatch
    let item: SearchItem?
    let side: CGFloat

    var body: some View {
        Group {
            if let item {
                PlaceMark(item: item, side: side)
            } else {
                Avatar(avatarUrl: place.logoUrl, size: side, blank: .initial(place.name, font: side * 0.4))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// After Birthday, 18 and up get a page of their own (Jesse, 2026-12-07, BP app launch-ready 27, built like Instagram's
/// Switch to professional): "Would you like to sign up for a business or organization account?" (his words,
/// business-accounts 03). Yes is the Next pill (the business setup, once the account is in) and No thanks the link under
/// it (on as a neighbour), both `OnboardingFlow`'s. Larger text scrolls it clear of them.
struct BusinessAsk: View {
    @AccessibilityFocusState.Binding var focused: Bool

    /// Jesse's drawing, as Birthday's cake (launch-ready 27, picture C): an image of this name in the asset catalog
    /// takes the art's spot. Until it's there, Apple's storefront stands in.
    static let drawing = "BusinessDrawing"
    static let artTop: CGFloat = 174

    var body: some View {
        ScrollView {
            OnboardingBigArt(question: "Would you like to sign up for a business or organization account?",
                             line: "Find its page and post as it.", focused: $focused) { art }
                .padding(.horizontal, FollowGridMetric.gutter)
                // The drawing's row 174 pt down, the mock's spot (launch-ready 27).
                .padding(.top, Self.artTop - 98)
        }
        // It scrolls only when larger text makes it taller.
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        // Between the top row (54 + 44 down) and Yes with No thanks under it.
        .padding(.top, 98)
        .padding(.bottom, OnboardingNextBar.height + 6 + 44)
        .ignoresSafeArea(.container, edges: .top)
    }

    @ViewBuilder private var art: some View {
        if UIImage(named: Self.drawing) != nil {
            Image(decorative: Self.drawing).resizable().scaledToFit().frame(height: BigArt.art)
        } else {
            Image(systemName: "storefront")
                .font(.glyph(80, weight: .light))   // artwork in the drawing's spot, not text
                .foregroundStyle(Hue.ink)
                .accessibilityHidden(true)
        }
    }
}
