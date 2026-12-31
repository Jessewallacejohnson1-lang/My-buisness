//
//  BusinessSetup.swift
//  Block Party — the business setup (BP app docs/plans/business-accounts, ticket 03; screens 2, 4 and 5 of
//  `references/business-screens/mock.html`, Jesse's yes 2026-12-05 and 2026-12-06): Find your business, Confirm it's
//  yours, the code, then "You're all set" or "We'll check it". From sign-up it starts at Find; from a Place page's
//  "Is this yours?", at Confirm. Closing it before the proof leaves a normal account; once a code was
//  sent, the Claim waits for Jesse's check as a request does.
//

import SwiftUI

/// Where the setup is, and what each answer from the server moves it to.
@MainActor
@Observable
final class ClaimFlow {
    enum Step: Hashable { case kind, find, match, confirm, code, linked, waiting, add(AddStep), checking, asked }
    /// Add your business, one question a screen (business-accounts 05 round 6, Airbnb's Create a listing with
    /// Instagram's and Nextdoor's questions). An Organizer skips the category and the street.
    enum AddStep: Hashable { case intro, kind, name, category, place, links }

    private(set) var step: Step
    /// It started at Find (or the kind before it), so Confirm's back goes there.
    let fromFind: Bool
    /// From sign-up, "Is it a business or an organization?" came first (business-accounts 27): its answer is Add's,
    /// and Find's back goes to it.
    let kindAsked: Bool
    /// A row on the kind question was tapped: until then its Next stays butter.
    private(set) var kindPicked = false
    var query = ""
    /// nil until the first answer for what's typed.
    private(set) var matches: [PlaceMatch]?
    /// The words `matches` answers, so back on Find they show at once with no second wait.
    private(set) var answered: String?
    private(set) var picked: PlaceMatch?
    /// The email's part before the @.
    var local = ""
    var code = ""
    private(set) var sentTo: String?
    /// A minute after each code, "I didn't get the code" is greyed out (BP app onboarding-fixes 07).
    let resendWait = ResendWait()
    /// "Add your business" (business-accounts 05): an Organizer's page, not a Place; its name, street and links.
    var addPage = false
    var addName = ""
    var addStreet = ""
    var addWebsite = ""
    var addInstagram = ""
    var addFacebook = ""
    /// Its category as Search names kinds (`SearchModel.categories`' key), from a tile or the search.
    var addCategory: String?
    /// Off for a home business: its page shows no street and no pin (Nextdoor's "Display this address").
    var addShowStreet = true
    /// The ending came from Add: it has no logo yet, so it shows the art space.
    private(set) var added = false
    /// The search the name came from: a new search fills it again.
    private var addFrom: String?
    private(set) var busy = false
    /// The server's no, in plain words, on the screen it happened on.
    private(set) var line: String?
    /// Send was refused for the request already open: "See your request" under the line opens You, where it waits
    /// (business-accounts 19).
    private(set) var pointsToRequest = false
    /// Bumped on a wrong code: the pill shakes.
    private(set) var wrongs = 0
    private let api: ClaimAPI

    init(api: ClaimAPI, start: OwnerModel.Setup) {
        self.api = api
        kindAsked = start == .kind
        switch start {
        case .kind:
            step = .kind
            fromFind = true
        case .find:
            step = .find
            fromFind = true
        case .place(let place):
            step = .confirm
            picked = place
            fromFind = false
        }
    }

    /// A row on "Is it a business or an organization?": Add won't ask it again.
    func pickKind(page: Bool) {
        addPage = page
        kindPicked = true
    }

    /// Next on the kind question: its name.
    func kindNext() {
        guard kindPicked else { return }
        step = .find
    }

    /// Find's back, when the kind was asked before it.
    func backToKind() {
        line = nil
        step = .kind
    }

    /// Find's question: by the kind picked, from sign-up (business-accounts 27).
    var findTitle: String {
        guard kindAsked else { return "What's the name?" }
        return addPage ? "What's the organization name?" : "What's the business name?"
    }

    /// The match for what's typed now; an empty box clears the list.
    func search() async {
        let typed = query.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else { matches = nil; answered = nil; return }
        do {
            let found = try await api.match(typed)
            guard !Task.isCancelled else { return }
            matches = found
            answered = typed
            line = nil
        } catch {
            guard !Task.isCancelled else { return }
            // No old matches rising in again under the new letters.
            matches = nil
            answered = nil
            line = "No connection. Try again."
        }
    }

    /// A tap on a match: "Is this yours?", with its picture and name.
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

    /// "Not here? Add it": Add's intro, with Find's words as its name.
    func add() {
        let typed = query.trimmingCharacters(in: .whitespaces)
        if addName.isEmpty || addFrom != typed { addName = typed }
        addFrom = typed
        line = nil
        step = .add(.intro)
    }

    /// The questions after the intro, for the progress bar: an Organizer's page has no category or street, and a kind
    /// asked before Find isn't asked again.
    var addSteps: [AddStep] {
        let steps: [AddStep] = addPage ? [.kind, .name, .links] : [.kind, .name, .category, .place, .links]
        return kindAsked ? steps.filter { $0 != .kind } : steps
    }

    /// Next may go on from this question.
    func addReady(_ question: AddStep) -> Bool {
        switch question {
        case .name: addName.trimmingCharacters(in: .whitespaces).count >= 2
        case .category: addCategory != nil
        case .place: !addStreet.trimmingCharacters(in: .whitespaces).isEmpty
        case .intro, .kind, .links: true
        }
    }

    /// Next: the next question; on the links, Send.
    func addNext() async {
        guard case .add(let at) = step, addReady(at) else { return }
        if at == .links { await propose(); return }
        let order = [AddStep.intro] + addSteps
        guard let i = order.firstIndex(of: at), i + 1 < order.count else { return }
        line = nil
        step = .add(order[i + 1])
    }

    /// Back: the question before; from the intro, Find.
    func addBack() {
        let order = [AddStep.intro] + addSteps
        guard case .add(let at) = step, let i = order.firstIndex(of: at), i > 0 else { back(); return }
        line = nil
        step = .add(order[i - 1])
    }

    /// Send on Add: a name, and a street for a Place (an Organizer's page has none).
    var addAllowed: Bool {
        addReady(.name) && (addPage || addReady(.place))
    }

    /// Send on Add: the AI check reads it like a post (Jesse, 2026-12-07). Two yeses: its page is live and you run
    /// it, "You're all set". Two noes: why, here, to fix and send again. Else an agent looks: "We'll check it". A name
    /// BlockParty already has: that page's own "Is this yours?".
    func propose() async {
        guard addAllowed, !busy else { return }
        busy = true
        defer { busy = false }
        let name = addName.trimmingCharacters(in: .whitespaces)
        line = nil
        pointsToRequest = false
        step = .checking
        do {
            let id = try await api.propose(page: addPage, name: name, address: addPage ? "" : addStreet, website: addWebsite,
                                           instagram: addInstagram, facebook: addFacebook,
                                           category: addPage ? nil : addCategory, showStreet: addPage || addShowStreet)
            switch await api.checkAsk(id) {
            case .live(let target):
                picked = PlaceMatch(entryId: target, name: name, address: addPage ? nil : addStreet, logoUrl: nil,
                                    emailDomain: nil, page: addPage ? true : nil)
                added = true
                step = .linked
            case .declined(let why):
                line = why
                step = .add(.links)
            case .waiting:
                line = nil
                step = .asked
            }
        } catch {
            // Only the page with this very name: a near match could be someone else's business.
            if (error as? SupabaseError)?.message.contains("proposal_exists") == true,
               let found = try? await api.match(name).first(where: { Self.key($0.name) == Self.key(name) }) {
                pick(found)
            } else {
                line = ClaimAPI.words(error)
                // One open request an account: name the first, read now (its Send's answer may never have come back).
                if (error as? SupabaseError)?.message.contains("proposal_open") == true {
                    pointsToRequest = true
                    if let first = try? await api.asked() { line = "You already asked us to add \(first)." }
                }
                step = .add(.links)
            }
        }
    }

    #if DEBUG
    /// `-business-add <question>`: Add at that question, filled as the samples would be, since AXe can't type.
    func sample(_ at: String) {
        let order: [String: AddStep] = ["intro": .intro, "kind": .kind, "name": .name, "category": .category,
                                        "place": .place, "links": .links, "links-filled": .links, "links-paste": .links]
        guard let question = order[at] else { return }
        add()
        if addName.isEmpty { addName = "Joetown Winter Rock Festival" }
        if at == "links-filled" { addWebsite = "joetownwinterrock.com"; addInstagram = "instagram.com/joetownwinterrock" }
        if at == "links-paste" { UIPasteboard.general.string = "instagram.com/joetownwinterrock" }
        if question == .links || question == .place { addCategory = "bar"; addStreet = "25 College Ave N" }
        step = .add(question)
    }
    #endif

    /// A name as the server compares names: letters and digits, lowercased.
    static func key(_ name: String) -> String { name.lowercased().filter { $0.isLetter || $0.isNumber } }

    /// Find's greeting over its question, "Hi Sam,"; nil with no name, and the question stands alone (business-accounts 13).
    static func hello(_ name: String) -> String? { YouPage.firstName(name).map { "Hi \($0)," } }

    /// Where a match's name holds what was typed, for its semibold letters.
    static func typed(in name: String, _ typed: String) -> Range<String.Index>? {
        let typed = typed.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty ? nil : name.range(of: typed, options: [.caseInsensitive, .diacriticInsensitive])
    }

    /// Send code: the Claim, then its code to the Place's own email. A Place whose code can't go waits for Jesse.
    func send() async {
        guard let picked, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await api.claim(picked, typed: fromFind ? query : nil)
            sentTo = try await api.sendCode(ClaimAPI.local(local))
            resendWait.start()
            line = nil
            step = .code
        } catch {
            let text = (error as? SupabaseError)?.message ?? ""
            // The email couldn't go (no sender, a shared domain, five codes sent): the Claim waits for Jesse instead.
            if ["claim_email_failed", "claim email:", "claim_shared_domain", "claim_code_limit"].contains(where: text.contains) {
                step = .waiting
            } else {
                line = await refusal(error)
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
            line = await refusal(error)
        }
    }

    /// A Claim's no in plain words; refused for your open Add your business request, that request by its name
    /// (business-accounts 21), so You never shows both.
    private func refusal(_ error: Error) async -> String {
        if (error as? SupabaseError)?.message.contains("claim_proposal_open") == true,
           let name = try? await api.asked() {
            return "Your request to add \(name) is still waiting."
        }
        return ClaimAPI.words(error)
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

    /// Good news on the problem's line, so it wears no "!" (BP app backlog 20).
    static let sentAgain = "Sent again."

    /// "I didn't get the code": another one. A tap inside the minute sends nothing.
    func resend() async {
        guard !busy, !resendWait.waiting else { return }
        busy = true
        defer { busy = false }
        do {
            sentTo = try await api.sendCode(ClaimAPI.local(local))
            resendWait.start()
            line = Self.sentAgain
        } catch {
            line = ClaimAPI.words(error)
        }
    }
}

/// The setup, full screen. `done` closes it; the owner's state is read again then.
struct BusinessSetup: View {
    @State private var flow: ClaimFlow
    let done: (_ seePage: PlaceMatch?) -> Void
    /// "See your request" under a second Send's line: closes the setup and opens You (business-accounts 19).
    let seeRequest: () -> Void
    @Environment(SearchModel.self) private var search
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ProfileModel.self) private var profile
    /// When the loop after the last letter began; nil once the matches show.
    @State private var riding: Date?
    @FocusState private var naming: Bool
    @State private var swipe = StepSwipe()
    /// The step a swipe went back to, which comes in from the left.
    @State private var swipedTo: ClaimFlow.Step?

    /// The arrow's own step back, nil where the step's button closes the setup, or while the server is asked.
    private var stepBack: (() -> Void)? {
        guard !flow.busy else { return nil }
        switch flow.step {
        case .find where flow.kindAsked: return { naming = false; flow.backToKind() }
        case .match: return { flow.back() }
        case .confirm where flow.fromFind: return { flow.back() }
        case .add: return { flow.addBack() }
        default: return nil
        }
    }

    private var slide: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(insertion: .move(edge: swipedTo == flow.step ? .leading : .trailing).combined(with: .opacity),
                           removal: swipe.on ? .move(edge: .trailing) : .opacity)
    }

    init(api: ClaimAPI, start: OwnerModel.Setup, seeRequest: @escaping () -> Void,
         done: @escaping (_ seePage: PlaceMatch?) -> Void) {
        let flow = ClaimFlow(api: api, start: start)
        #if DEBUG
        // AXe can't type on the simulator: `-business-find <name>` fills Find's box (business-accounts 03).
        if let typed = LaunchFlags.value(.businessFind) { flow.query = typed }
        if let at = LaunchFlags.value(.businessAdd) { flow.sample(at) }
        #endif
        _flow = State(initialValue: flow)
        self.done = done
        self.seeRequest = seeRequest
    }

    var body: some View {
        ZStack {
            // All white, not the app's paper (Jesse, 2026-12-07, business-accounts 05 round 6).
            Hue.surface.ignoresSafeArea()
            Group {
                switch flow.step {
                case .kind: kind
                case .find: find
                case .match: match
                case .confirm: confirm
                case .code: codeStep
                case .linked: ending(linked: true)
                case .waiting: ending(linked: false)
                case .add(let question): AddQuestion(flow: flow, question: question, seeRequest: seeRequest)
                case .checking: checking
                case .asked: asked
                }
            }
            // Each question is its own screen, so one Add question to the next slides too.
            .followsSwipe(swipe)
            .id(flow.step)
            .transition(slide)
            // A step on its way out drops behind the white, and is gone at once; swiped, it slides off over it.
            .zIndex(swipe.on ? 1 : 0)
        }
        .animation(reduceMotion ? nil : Motion.outQuint(0.34), value: flow.step)
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: flow.line)
        .swipesBack(swipe) {
            guard let stepBack else { return nil }
            return { stepBack(); swipedTo = flow.step }
        }
        .onChange(of: flow.step) { was, _ in if was == swipedTo { swipedTo = nil } }
        // No step before this one: the whole setup slides away, as its X, Close or Done closes it.
        .swipesAway(on: !flow.busy && stepBack == nil) { done(nil) }
    }

    // MARK: - Is it a business or an organization? (business-accounts 27, look A: Instagram's "What best describes you?")

    private var kind: some View {
        VStack(alignment: .leading, spacing: 0) {
            back("Close") { done(nil) }
            title("Is it a business or an organization?")
            VStack(spacing: 0) {
                kindRow("Business", "A shop, restaurant or service", page: false)
                kindRow("Organization", "A club, church, team or event", page: true)
            }
            .padding(.top, 24)
            Spacer()
            // The business question's light blue glass Next, faded until a row is ticked (BP app business-accounts 30).
            OnboardingNextBar(title: "Next", allowed: flow.kindPicked, glass: true, blue: true) { flow.kindNext() }
                .padding(.bottom, 8)
        }
        .padding(.horizontal, 20)
        // No box here: back from Find, Next holds its spot while Find's keyboard goes down.
        .ignoresSafeArea(.keyboard)
    }

    /// One answer: its words, then the tick on the right, a hairline under it (mock look A, 76 pt).
    private func kindRow(_ words: String, _ sub: String, page: Bool) -> some View {
        let on = flow.kindPicked && flow.addPage == page
        return Button { Haptics.selection(); flow.pickKind(page: page) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(words).font(.sansSemibold(18)).foregroundStyle(Hue.ink)
                    Text(sub).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                }
                Spacer(minLength: 0)
                ZStack {
                    Circle().strokeBorder(on ? Hue.ink : Hue.ink.opacity(0.3), lineWidth: 2)
                    if on { Circle().fill(Hue.ink).padding(7) }
                }
                .frame(width: 24, height: 24)
            }
            .frame(maxWidth: .infinity, minHeight: 76)
            .overlay(alignment: .bottom) { Hue.hairline.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.softRow(reach: CGSize(width: 8, height: 0))))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - What's the name? (screen 2; business-accounts 13, mock v3: Nextdoor's name step, the Town feed's loop)

    private var find: some View {
        VStack(alignment: .leading, spacing: 0) {
            if flow.kindAsked {
                back { naming = false; flow.backToKind() }
            } else {
                back("Close") { done(nil) }
            }
            // From sign-up, the question alone: the kind screen just asked (business-accounts 27).
            let hello = flow.kindAsked ? nil : ClaimFlow.hello(profile.displayName)
            if let hello {
                Text(hello)
                    .font(.sansSemibold(20))
                    .foregroundStyle(Hue.ink)
                    .padding(.top, 8)
            }
            title(flow.findTitle)
                .padding(.top, hello == nil ? 0 : 6)
            nameBox.padding(.top, 20)
            problem
            ScrollView {
                ZStack(alignment: .top) {
                    if riding == nil { matches }
                    // Kept in the tree and paused when unused, as the Town feed's is (swift-traps.md).
                    FindLoop(since: riding)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 22)
                }
                .padding(.top, 12)
                .padding(.horizontal, 20)
            }
            // Full width, so "Add it"'s blue shadow isn't cut at the screen's 20 pt margins (business-accounts 30).
            .padding(.horizontal, -20)
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, 20)
        .onAppear { naming = true }
        // After each letter the loop rides at least one lap and until the read answers; a new letter cancels the last
        // read, so an older answer never lands over a newer one, and starts the loop again.
        .task(id: flow.query) {
            let typed = flow.query.trimmingCharacters(in: .whitespaces)
            guard !typed.isEmpty else {
                riding = nil
                await flow.search()
                return
            }
            // Back from "Is this yours?": the matches for these words are already here.
            if riding == nil, flow.answered == typed { return }
            let began = Date.now
            riding = began
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await flow.search()
            try? await Task.sleep(for: .seconds(LoopRide.rest(afterReading: Date.now.timeIntervalSince(began))))
            guard !Task.isCancelled else { return }
            riding = nil
            if let found = flow.matches {
                AccessibilityNotification.Announcement(found.isEmpty ? "No matches" : found.count == 1 ? "1 match" : "\(found.count) matches").post()
            }
        }
    }

    /// One box, Add's "What's it called?" box at one line: 2 pt ink line, 14 pt corners, 64 pt, "Name" inside it.
    private var nameBox: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Name")
                    .font(.apple(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .accessibilityHidden(true)
                TextField("", text: $flow.query)
                    .font(.apple(20))
                    .foregroundStyle(Hue.ink)
                    .textContentType(.organizationName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .tint(Hue.ink)
                    .focused($naming)
                    .accessibilityLabel("Name")
            }
            if !flow.query.isEmpty {
                Button {
                    flow.query = ""
                    naming = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Hue.surface, Hue.searchClear)
                        .font(.glyph(20))
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle().inset(by: (30 - PageMetric.tapMin) / 2))
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel("Clear")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, minHeight: 64)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Hue.ink, lineWidth: 2))
        // The whole box takes the tap, not only the line of text.
        .contentShape(Rectangle())
        .onTapGesture { naming = true }
    }

    /// The matches, rising in one after another, then "Not here? Add it" (business-accounts 24).
    private var matches: some View {
        VStack(alignment: .leading, spacing: 0) {
            let found = flow.matches ?? []
            ForEach(Array(found.enumerated()), id: \.element.id) { index, place in
                Button { Haptics.selection(); flow.pick(place) } label: {
                    MatchRow(place: place, item: item(place), typed: flow.query, height: 62, circled: true)
                }
                .buttonStyle(.press(.softRow(reach: CGSize(width: 8, height: 0))))
                .modifier(Rise(index: index))
            }
            // Nothing found: "Not here?" and the big button, in place of "No matches" (business-accounts 05,
            // Jesse's pick 2A). With matches, one line after them: the owner looks at the matches first.
            if flow.matches?.isEmpty == true {
                VStack(spacing: 0) {
                    Text("Not here?")
                        .businessTitle()
                        .foregroundStyle(Hue.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Add it, and we'll make its page.")
                        .font(.sans(16))
                        .foregroundStyle(Hue.ink)
                        .padding(.top, 8)
                    pill("Add it", allowed: true) { flow.add() }
                        .padding(.top, 16)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 28)
            } else if flow.matches != nil {
                Button { Haptics.selection(); flow.add() } label: {
                    Text("\(Text("Not here?").foregroundStyle(Hue.inkSecondary)) \(Text("Add it").font(.sansSemibold(16)).foregroundStyle(Hue.ink))")
                        .font(.sans(16))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.softRow(reach: CGSize(width: 8, height: 0))))
                .padding(.top, 8)
                .accessibilityLabel("Not here? Add it")
                .modifier(Rise(index: found.count))
            }
        }
    }

    /// The Place as Search has it, for its logo.
    private func item(_ place: PlaceMatch) -> SearchItem? {
        search.items.first { $0.entryId == place.entryId }
    }

    // MARK: - Is this yours? (business-accounts 24; Jesse, 2026-12-06: "showing them there pfp and name they click yes and we veirfy")

    @ViewBuilder private var match: some View {
        if let place = flow.picked {
            VStack(spacing: 0) {
                back { flow.back() }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
                logo(side: 120)
                Text("Is this yours?")
                    .businessTitle()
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
                    back { flow.back() }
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
            OnboardingLink(title: "I didn't get the code", greyed: flow.resendWait.waiting) { Task { await flow.resend() } }
                .frame(maxWidth: .infinity)
                .disabled(flow.busy || flow.resendWait.waiting)
                .animation(.easeInOut(duration: 0.2), value: flow.resendWait.waiting)
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Checking it (business-accounts 05 round 6; Airbnb's "Switching to hosting")

    private var checking: some View {
        VStack(spacing: 0) {
            Spacer()
            ArtSpace(width: 240, height: 240)
            Text("Checking it")
                .businessTitle()
                .foregroundStyle(Hue.ink)
                .padding(.top, 26)
                .accessibilityAddTraits(.isHeader)
            Text("This takes a few seconds.")
                .font(.sans(16))
                .foregroundStyle(Hue.ink)
                .padding(.top, 8)
            // Three dots that keep moving, not a spinner (the app's rule: LoadingGuardTests).
            Image(systemName: "ellipsis")
                .font(.glyph(28, weight: .bold))
                .foregroundStyle(Hue.ink)
                .symbolEffect(.variableColor.iterative, options: .repeat(.continuous))
                .padding(.top, 28)
                .accessibilityLabel("Checking")
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    /// Sent: today's "We'll check it", a storefront in place of the logo it doesn't have yet.
    private var asked: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "storefront")
                    .font(.glyph(40, weight: .regular))
                    .foregroundStyle(Hue.ink)
                    .frame(width: 104, height: 104)
                    .background(Hue.onboardingField, in: Circle())
                badge(linked: false)
            }
            .accessibilityHidden(true)
            Text("We'll check it")
                .businessTitle()
                .foregroundStyle(Hue.ink)
                .padding(.top, 26)
                .accessibilityAddTraits(.isHeader)
            Text("We'll add its page, then link it to you.")
                .font(.sans(16))
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            Spacer()
            pill("Done", allowed: true) { done(nil) }
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 24)
    }

    // MARK: - The endings (screen 5)

    private func ending(linked: Bool) -> some View {
        VStack(spacing: 0) {
            Spacer()
            if linked && flow.added {
                // A page just made has no logo yet: the owner's art (round 6).
                ArtSpace(width: 240, height: 240)
            } else {
                ZStack(alignment: .bottomTrailing) {
                    logo(side: 104)
                    badge(linked: linked)
                }
            }
            Text(linked ? "You're all set" : "We'll check it")
                .businessTitle()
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

    /// The tick or the clock on an ending's picture.
    private func badge(linked: Bool) -> some View {
        Image(systemName: linked ? "checkmark" : "clock")
            .font(.glyph(15, weight: .bold))
            .foregroundStyle(linked ? Hue.surface : Hue.ink)
            .frame(width: 32, height: 32)
            .background(linked ? Hue.open : Hue.onboardingField, in: Circle())
            .overlay { Circle().strokeBorder(Hue.surface, lineWidth: 3) }
            .offset(x: 2, y: -2)
            .accessibilityHidden(true)
    }

    @ViewBuilder private func logo(side: CGFloat) -> some View {
        if let place = flow.picked { MatchMark(place: place, item: item(place), side: side) }
    }

    // MARK: - Parts

    private func title(_ words: String) -> some View {
        Text(words)
            .businessTitle()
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
            Group {
                if line == ClaimFlow.sentAgain { Text(line) }
                else { Label { Text(line) } icon: { Image(systemName: "exclamationmark.circle.fill") } }
            }
                .font(.apple(15))
                .foregroundStyle(Hue.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .transition(.opacity)
        }
    }

    /// Back's shared chevron at Back's one spot, at the top (break-it 39); the question stays where it was.
    private func back(_ label: String = "Back", action: @escaping () -> Void) -> some View {
        BackButton(label: label, action: action).topSpot()
    }

    /// Close's X, where Back sits.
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
        .topSpot()
    }

    /// The setup's button, the business question's light blue glass Yes (business-accounts 30): a spinner while the
    /// server answers, faded until it may go, a shake on a wrong code.
    private func pill(_ words: String, allowed: Bool, action: @escaping () async -> Void) -> some View {
        OnboardingNextBar(title: words, allowed: allowed, busy: flow.busy, refused: flow.wrongs, glass: true, blue: true) {
            Task { await action() }
        }
    }
}

/// A match as Search draws a place: its logo, its name, then its street. VoiceOver reads the name, then the street.
private struct MatchRow: View {
    let place: PlaceMatch
    let item: SearchItem?
    /// What was typed on Find: those letters are semibold in the name (business-accounts 13).
    var typed = ""
    /// Find's rows sit 62 pt apart, as mock v3's (business-accounts 13).
    var height: CGFloat = 74
    /// Find's list draws each picture in mock v3's circle; Confirm keeps Search's bare logo.
    var circled = false

    var body: some View {
        HStack(spacing: 14) {
            MatchMark(place: place, item: item, side: SearchMetric.avatar, circled: circled)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.sans(17)).foregroundStyle(Hue.ink)
                // Its street, as Search shows a place: the town is the same for all.
                if let street = place.address?.split(separator: ",").first {
                    Text(street).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(minHeight: height)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var name: AttributedString {
        var name = AttributedString(place.name)
        if let range = ClaimFlow.typed(in: place.name, typed), let marked = Range(range, in: name) {
            name[marked].font = .sansSemibold(17)
        }
        return name
    }
}

/// After each letter on Find: the Town feed's Refresh loop, started as a Town tab tap starts it, until the matches come.
private struct FindLoop: View {
    let since: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: since == nil)) { context in
            LoopLine(stroke: since.flatMap { since in
                let seconds = context.date.timeIntervalSince(since)
                return reduceMotion ? LoopRide.still(from: .tab, since: seconds, endsAfter: nil)
                                    : LoopRide.stroke(from: .tab, since: seconds, endsAfter: nil)
            })
        }
        .opacity(since == nil ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("Searching")
        .accessibilityHidden(since == nil)
    }
}

/// A match rising in: 8 pt up and in from clear, 40 ms after the one before it; still under Reduce Motion (mock v3).
private struct Rise: ViewModifier {
    let index: Int
    @State private var risen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shown = risen || reduceMotion
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 8)
            .onAppear {
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28).delay(Double(index) * 0.04)) { risen = true }
            }
    }
}

/// A match's picture: a Place's logo as Search draws it, else its own picture (an Organizer page's), else its initials circle.
private struct MatchMark: View {
    let place: PlaceMatch
    let item: SearchItem?
    let side: CGFloat
    /// Find's list: a logo in the light fill's circle with no cast, every circle with mock v3's faint edge
    /// (Jesse, 2026-12-13). Confirm and the page's last step keep Search's bare logo.
    var circled = false

    @ObservedObject private var logos = POILogoCache.shared

    var body: some View {
        Group {
            if circled, let item, let logo = item.logo {
                SeatedLogo(logo: logo, disc: side)
                    .frame(width: side, height: side)
                    // Its initials circle when the logo can't load.
                    .background { if logos.failed.contains(logo.url) { InitialsCircle(name: item.name, size: side) } else { Hue.fill } }
                    .clipShape(Circle())
            } else if let item, item.logo != nil || place.picture == nil {
                PlaceMark(item: item, side: side)
            } else {
                // No Search logo but a picture: the match's picture by the one rule (a logo only in its photos, else
                // its photo; codebase-health-4 01), as a Town card's mark draws it.
                HostMarkDisc(picture: place.picture, name: place.name, size: side, ringColor: .clear)
            }
        }
        .frame(width: side, height: side)
        .overlay { if circled { Circle().strokeBorder(Hue.ink.opacity(0.08), lineWidth: 0.5) } }
        .accessibilityHidden(true)
    }
}

/// After Birthday, 18 and up get a page of their own (Jesse, 2026-12-07, BP app launch-ready 27, built like Instagram's
/// Switch to professional): "Would you like to sign up for a business or organization account?" (his words,
/// business-accounts 03). On white, the question in Apple's font bold over the Town's logos sliding by in rows (Jesse,
/// 2026-12-22, business-accounts 29, mock v4). Yes and No thanks are `OnboardingFlow`'s. Larger text scrolls it.
struct BusinessAsk: View {
    /// The question has typed: its line and the logos come in (BP app onboarding 76).
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool

    /// The question's top, from the screen's (mock v4's `.words`), 32 pt in, at the left as every sign-up page's
    /// (onboarding 76).
    static let wordsTop: CGFloat = 150
    static let wordsSide: CGFloat = 32
    static let question = "Would you like to sign up for a business or organization account?"
    /// Yes over No thanks, 12 pt apart, No thanks 38 pt above the bottom edge: 4 over the home indicator's 34.
    static let gap: CGFloat = 12
    static let footLift: CGFloat = 4
    /// The logo band: 350 pt tall, ending 22 pt above Yes (356 to 706 on a 402 x 874 phone, the mock's).
    static let bandHeight: CGFloat = 350
    static let bandGap: CGFloat = 22
    /// Two of the mock's rows (8 + 58 + 12 + 58): with less room the words scroll alone.
    static let bandFloor: CGFloat = 136
    /// Under the words: the two pills and what lies between them and the band.
    private static let pills = OnboardingNextBar.height * 2 + gap + footLift

    var body: some View {
        // The logos fill what the words leave, up to 350 pt, 22 pt over Yes. Where larger text or a small phone leaves
        // them under two rows, the words scroll alone.
        ViewThatFits(in: .vertical) {
            VStack(spacing: 0) {
                words
                Spacer(minLength: 0)
                QuestionLogoRows()
                    .frame(minHeight: Self.bandFloor, maxHeight: Self.bandHeight)
                    .padding(.bottom, Self.bandGap)
                    .typedRest(typed)
            }
            ScrollView { words }
                .scrollIndicators(.hidden)
        }
        .padding(.bottom, Self.pills)
        .ignoresSafeArea(.container, edges: .top)
    }

    /// The question types itself as on every sign-up page, then its line comes in, 8 pt under it (the mock's `.s`).
    private var words: some View {
        VStack(alignment: .leading, spacing: 8) {
            TypedWords(script: TypedScript.timed(TypedScript.question(Self.question), lead: TypedScript.lead),
                       spoken: Self.question, color: Hue.ink, typed: $typed, focused: $focused)
            Text("Find its page and post as it.")
                .font(.apple(16))
                .lineHeight(.multiple(factor: 22.0 / 16))
                .foregroundStyle(Hue.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .typedRest(typed)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, Self.wordsSide)
        .padding(.top, Self.wordsTop)
    }
}

extension View {
    /// The business question's title, Apple's font bold 30 pt, -0.4 pt apart (mock v4 `.t`): Business setup's and Add
    /// your business's titles wear it too (business-accounts 30).
    func businessTitle() -> some View { appleFont(30, weight: .bold).kerning(-0.4) }
}

/// The business question's logos (business-accounts 29, mock v4 look A): the Town's 40 best-known, 58 pt, bare and at
/// full strength, 5 rows of 8, 18 pt apart and 12 pt between rows, each row sliding sideways the other way from the one
/// above (one loop in 38 s, every third row 46 s), the band's top and bottom 22% fading to white. They show together
/// once all are in, as Search's wait for all. Reduce Motion holds them still; VoiceOver skips them.
struct QuestionLogoRows: View {
    static let side: CGFloat = 58
    static let pitch: CGFloat = 76
    static let perRow = 8

    @State private var urls: [URL] = []
    @State private var start = Date.now

    /// The one read of the places and the 40 logos: started as onboarding opens, so they are in by Birthday.
    private static var read: Task<[URL], Never>?

    static func readAhead() -> Task<[URL], Never> {
        if let read { return read }
        let task = Task { @MainActor in
            guard let pois = try? await CommunityAPI(.app).getPlaces() else {
                read = nil   // no signal: the question asks again
                return [URL]()
            }
            let urls = SearchModel.questionLogos(pois)
            POILogoCache.shared.prefetch(urls)
            return urls
        }
        read = task
        return task
    }
    @ObservedObject private var cache = POILogoCache.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var images: [UIImage] { urls.compactMap { cache.image(for: $0) } }
    private var ready: Bool { !urls.isEmpty && urls.allSatisfy { cache.image(for: $0) != nil || cache.failed.contains($0) } }

    var body: some View {
        let rows = ready ? stride(from: 0, to: images.count, by: Self.perRow).map { Array(images[$0..<min($0 + Self.perRow, images.count)]) } : []
        GeometryReader { box in
            TimelineView(.animation(paused: reduceMotion || rows.isEmpty)) { context in
                let t = reduceMotion ? 0 : context.date.timeIntervalSince(start)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(rows.indices, id: \.self) { index in
                        row(rows[index], index: index, t: t, width: box.size.width)
                    }
                }
                .padding(.top, 8)
                .frame(width: box.size.width, alignment: .topLeading)
            }
        }
        .clipped()
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.22),
                                   .init(color: .black, location: 0.78), .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .opacity(ready ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard urls.isEmpty else { return }
            urls = await Self.readAhead().value
            start = .now
        }
    }

    /// One row: its logos as many times over as it takes to fill the width as it moves, moved left at the mock's speed, or right from 35 pt
    /// in on an even row (the mock's 2nd and 4th).
    private func row(_ logos: [UIImage], index: Int, t: TimeInterval, width: CGFloat) -> some View {
        let copy = CGFloat(logos.count) * Self.pitch
        let copies = Int((width + 35) / copy) + 2
        // The mock moves half of four copies in a loop: 16 logos' width in 38 s, or 46 s.
        let speed = 2 * Double(Self.pitch * CGFloat(Self.perRow)) / (index % 3 == 2 ? 46 : 38)
        let moved = CGFloat((t * speed).truncatingRemainder(dividingBy: Double(copy)))
        let x = index % 2 == 1 ? -35 - copy + moved : -moved
        return HStack(spacing: Self.pitch - Self.side) {
            ForEach(0..<copies * logos.count, id: \.self) { i in
                Image(uiImage: logos[i % logos.count])
                    .resizable()
                    .scaledToFit()
                    .frame(width: Self.side, height: Self.side)
            }
        }
        .fixedSize()
        .offset(x: x)
        .frame(width: width, height: Self.side, alignment: .leading)
    }
}

private extension View {
    /// Back's spot inside the setup's 20 pt sides, the question 8 pt under it as before.
    func topSpot() -> some View { padding(.leading, PageMetric.backLead - 20).padding(.bottom, 8) }
}
