//
//  BusinessAdd.swift
//  Block Party — Add your business, one question a screen (BP app docs/plans/business-accounts, ticket 05, round 6 of
//  `references/business-not-listed`, Jesse's yes 2026-12-07): Airbnb's Create a listing for the look, Instagram's
//  "What type are you?" and Nextdoor's name, category and address questions. Dashed art spaces wait for Jesse's art.
//

import MapKit
import SwiftUI

/// One of Add's questions: its back button, the question, then a progress bar over the black pill.
struct AddQuestion: View {
    @Bindable var flow: ClaimFlow
    let question: ClaimFlow.AddStep
    /// "See your request", under a second Send's line.
    var seeRequest: () -> Void = {}
    /// The links step's room: the scroll's height without the keyboard (the most it has been), and the height under
    /// its art, so the art can give up just enough on a short phone (business-accounts 22).
    @State private var room: CGFloat = 0
    @State private var underArt: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { Haptics.selection(); flow.addBack() } label: {
                Image(systemName: "chevron.left")
                    .font(.glyph(20, weight: .medium))
                    .foregroundStyle(Hue.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Back")
            .padding(.leading, -12)
            .padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = max(room, $0) }
        }
        .padding(.horizontal, 20)
        .safeAreaInset(edge: .bottom, spacing: 12) { foot }
    }

    @ViewBuilder private var content: some View {
        switch question {
        case .intro: intro
        case .kind: kind
        case .name: name
        case .category: AddCategory(flow: flow)
        case .place: AddPlace(flow: flow)
        case .links: links
        }
    }

    // MARK: - The foot: "you run it", the progress bar, the pill

    private var foot: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let line = flow.line {
                Label { Text(line) } icon: { Image(systemName: "exclamationmark.circle.fill") }
                    .font(.apple(15))
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, flow.pointsToRequest ? 0 : 12)
                if flow.pointsToRequest {
                    // Where the first request went: You's Your business row (business-accounts 19).
                    OnboardingLink(title: "See your request") { seeRequest() }  // the tab change ticks
                        .padding(.leading, -12)
                        .padding(.bottom, 4)
                }
            }
            if question == .links {
                // Nextdoor's line before its button: the page goes live at once, so the owner says it's theirs.
                Text("By sending, you say you run \(flow.addName.trimmingCharacters(in: .whitespaces)).")
                    .font(.apple(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            }
            if question != .intro {
                let steps = flow.addSteps
                let at = steps.firstIndex(of: question) ?? 0
                HStack(spacing: 6) {
                    ForEach(steps.indices, id: \.self) { i in
                        Capsule().fill(i <= at ? Hue.ink : Hue.hairline).frame(height: 4)
                    }
                }
                .padding(.bottom, 14)
                .accessibilityElement()
                .accessibilityLabel("Step \(at + 1) of \(steps.count)")
            }
            OnboardingNextBar(title: question == .intro ? "Get started" : question == .links ? "Send" : "Next",
                              allowed: flow.addReady(question), busy: flow.busy, account: true) {
                Task { await flow.addNext() }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .background(Hue.surface)
    }

    // MARK: - 0. Hi Jesse, let's add your business (Airbnb's intro, Nextdoor's "Hi Alex,")

    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let first = YouPage.firstName(Interests.displayName()) {
                Text("Hi \(first),")
                    .font(.sansSemibold(20))
                    .foregroundStyle(Hue.ink)
                    .padding(.top, 6)
            }
            AddTitle(words: "Let's add your business")
            VStack(spacing: 0) {
                introRow(1, "Tell us what it is", "Its name and its category.")
                Divider().overlay(Hue.hairline)
                introRow(2, "Show where it is", "Its street, for the map.")
                Divider().overlay(Hue.hairline)
                introRow(3, "Add its links", "Website, Instagram, Facebook.")
            }
            .padding(.top, 14)
        }
    }

    private func introRow(_ number: Int, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(number)  \(title)").font(.sansSemibold(17)).foregroundStyle(Hue.ink)
                Text(sub).font(.apple(14)).foregroundStyle(Hue.inkSecondary)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            ArtSpace(width: 72, height: 72)
        }
        .padding(.vertical, 16)
    }

    // MARK: - 1. What are you adding? (Instagram's "What type are you?", in Airbnb's picture cards)

    private var kind: some View {
        VStack(alignment: .leading, spacing: 12) {
            AddTitle(words: "What are you adding?")
            kindCard("Business", "A shop, café or service", page: false)
            kindCard("Organizer", "A festival, club or event series", page: true)
        }
    }

    private func kindCard(_ title: String, _ sub: String, page: Bool) -> some View {
        let on = flow.addPage == page
        return Button { Haptics.selection(); flow.addPage = page } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.sansSemibold(18)).foregroundStyle(Hue.ink)
                    Text(sub).font(.apple(14)).foregroundStyle(Hue.inkSecondary)
                }
                Spacer(minLength: 0)
                ArtSpace(width: 76, height: 76)
            }
            .padding(.leading, 18)
            .padding([.vertical, .trailing], 12)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(Hue.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(on ? Hue.ink : Hue.hairline, lineWidth: on ? 2 : 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: - 2. What's it called? (Airbnb's title box, Nextdoor's help line)

    private static let nameMost = 60

    private var name: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtSpace(width: nil, height: 150).padding(.top, 4)
            AddTitle(words: "What's it called?").padding(.top, 10)
            TextField("", text: $flow.addName, prompt: Text("Its name").foregroundStyle(Hue.inkSecondary), axis: .vertical)
                .lineLimit(1...3)
                .textContentType(.organizationName)
                .textInputAutocapitalization(.words)
                .font(.apple(20))
                .foregroundStyle(Hue.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Hue.ink, lineWidth: 2))
                .padding(.top, 18)
                .onChange(of: flow.addName) { _, typed in
                    if typed.count > Self.nameMost { flow.addName = String(typed.prefix(Self.nameMost)) }
                }
                .accessibilityLabel("Name")
            Text("\(flow.addName.count)/\(Self.nameMost)")
                .font(.apple(13))
                .foregroundStyle(Hue.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 8)
                .accessibilityHidden(true)
            Text("Work from home? Use your name and what you do, like \u{201C}Anita\u{2019}s Dog Walking\u{201D}.")
                .font(.apple(14))
                .foregroundStyle(Hue.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
    }

    // MARK: - 5. Add its links

    private var links: some View {
        // Board A's 304 pt art; on a phone shorter than the mock's it gives up just enough that the Facebook pill
        // keeps the mock's 34 pt over "By sending" (20 here, 12 of the foot's spacing, 2 left over).
        let art = room > 0 ? min(304, max(0, room - 6 - underArt - 2)) : 304
        return VStack(spacing: 0) {
            ArtSpace(width: nil, height: art).padding(.top, 6)
            VStack(spacing: 0) {
                // Board A's lines: the title on 42 pt, the line on 23.
                AddTitle(words: "Add its links", size: 34).multilineTextAlignment(.center).frame(minHeight: 42).padding(.top, 38)
                Text("Optional. Neighbors tap them on its page.")
                    .font(.apple(17))
                    .foregroundStyle(Hue.ink)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 23)
                    .padding(.top, 13)
                AddLinkPills(flow: flow).padding(.top, 26).padding(.bottom, 20)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { underArt = $0 }
        }
        .frame(maxWidth: .infinity)
    }
}

/// 5's links as DICE's "Connect your music" pills (BP app business-accounts 22, board A): Website, Instagram and
/// Facebook, black 45 pt capsules of logos alone, 15 pt apart. A tapped pill opens in place into a box with the link
/// field and Apple's Paste; another pill closes it. A link in its field puts a green check beside its logo.
private struct AddLinkPills: View {
    @Bindable var flow: ClaimFlow
    @State private var open: Kind?
    @Namespace private var room

    enum Kind: CaseIterable { case website, instagram, facebook }

    var body: some View {
        VStack(spacing: 15) {
            ForEach(Kind.allCases, id: \.self) { kind in
                if open == kind { box(kind) } else { pill(kind) }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func text(_ kind: Kind) -> Binding<String> {
        switch kind {
        case .website: $flow.addWebsite
        case .instagram: $flow.addInstagram
        case .facebook: $flow.addFacebook
        }
    }

    private func name(_ kind: Kind) -> String {
        switch kind {
        case .website: "Website"
        case .instagram: "Instagram"
        case .facebook: "Facebook"
        }
    }

    /// Board A's grey hint in an open box.
    private func hint(_ kind: Kind) -> String {
        switch kind {
        case .website: "yourbusiness.com"
        case .instagram: "instagram.com/\u{2026}"
        case .facebook: "facebook.com/\u{2026}"
        }
    }

    /// Meta's own files, unchanged; the website's globe in the pill's ink.
    @ViewBuilder private func logo(_ kind: Kind, side: CGFloat, ink: Color) -> some View {
        switch kind {
        case .website: Image(systemName: "globe").resizable().scaledToFit().foregroundStyle(ink).frame(width: side, height: side)
        case .instagram: Image("InstagramGlyph").resizable().scaledToFit().frame(width: side, height: side)
        case .facebook: Image("FacebookLogo").resizable().scaledToFit().frame(width: side, height: side)
        }
    }

    private func pill(_ kind: Kind) -> some View {
        let done = !text(kind).wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty
        return Button {
            Haptics.selection()
            withAnimation(.snappy(duration: 0.3)) { open = kind }
        } label: {
            HStack(spacing: 8) {
                logo(kind, side: 24, ink: Hue.surface)  // words on an ink fill (BP app taste, dark-next-pill)
                    .matchedGeometryEffect(id: "\(kind)-logo", in: room)
                if done {
                    Image(systemName: "checkmark")
                        .font(.glyph(8, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 16, height: 16)
                        .background(Hue.now, in: Circle())
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 20)
            .frame(height: 45)
            .background { Capsule().fill(Hue.ink).matchedGeometryEffect(id: kind, in: room) }
            .contentShape(Capsule())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(name(kind))
        .accessibilityValue(done ? "Added" : "")
        .accessibilityHint("Opens a box for its link")
    }

    private func box(_ kind: Kind) -> some View {
        HStack(spacing: 10) {
            logo(kind, side: 17, ink: Hue.ink)
                .matchedGeometryEffect(id: "\(kind)-logo", in: room)
                .accessibilityHidden(true)
            TextField("", text: text(kind), prompt: Text(hint(kind)).foregroundStyle(Hue.inkSecondary))
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { withAnimation(.snappy(duration: 0.3)) { open = nil } }
                .font(.apple(16))
                .foregroundStyle(Hue.ink)
                .accessibilityLabel("\(name(kind)) link")
            PasteButton(payloadType: String.self) { strings in
                let link = (strings.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                Task { @MainActor in
                    guard !link.isEmpty else { return }
                    Haptics.success()
                    text(kind).wrappedValue = link
                    withAnimation(.snappy(duration: 0.3)) { open = nil }
                }
            }
            .buttonBorderShape(.capsule)
            .labelStyle(.titleOnly)
            .tint(Hue.ink)
        }
        .padding(.leading, 19)
        .padding(.trailing, 6)
        .frame(maxWidth: .infinity, minHeight: 45, maxHeight: 45)
        .background {
            Capsule().fill(Hue.onboardingField)
                .overlay(Capsule().strokeBorder(Hue.ink, lineWidth: 2))
                .matchedGeometryEffect(id: kind, in: room)
        }
    }
}

/// 3. What category is it? Airbnb's tiles for the eight most common, Nextdoor's "Search categories" for the rest.
private struct AddCategory: View {
    @Bindable var flow: ClaimFlow
    /// A kind picked from the search shows again on coming back to this question: its words stay in the box.
    @State private var typed: String

    init(flow: ClaimFlow) {
        self.flow = flow
        let picked = flow.addCategory
        _typed = State(initialValue: Self.tiles.contains { $0.key == picked } ? ""
                       : SearchModel.categories.first { $0.key == picked }?.word ?? "")
    }

    /// The tiles: their words, their symbol, and Search's key for the kind.
    static let tiles: [(word: String, symbol: String, key: String)] = [
        ("Café", "cup.and.saucer", "coffee_shop"), ("Restaurant", "fork.knife", "restaurant"),
        ("Bar or brewery", "mug", "bar"), ("Shop", "bag", "store"),
        ("Salon or beauty", "scissors", "beauty_salon"), ("Fitness", "dumbbell", "sport_or_fitness_facility"),
        ("Service", "wrench.and.screwdriver", "professional_service"), ("Home business", "house", "home_business"),
    ]

    private var found: [(key: String, word: String)] {
        let words = typed.trimmingCharacters(in: .whitespaces)
        return SearchModel.categories.filter { $0.word.localizedStandardContains(words) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AddTitle(words: "What category is it?")
            Text("Neighbors find it by this.")
                .font(.sans(16))
                .foregroundStyle(Hue.ink)
                .padding(.top, 8)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Hue.inkSecondary).accessibilityHidden(true)
                TextField("", text: $typed, prompt: Text("Search categories").foregroundStyle(Hue.inkSecondary))
                    .autocorrectionDisabled()
                    .accessibilityLabel("Search categories")
            }
            .font(.apple(16))
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(Hue.onboardingField, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.top, 16)
            if typed.trimmingCharacters(in: .whitespaces).isEmpty {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    ForEach(Self.tiles, id: \.key) { tile in
                        tileButton(tile.word, symbol: tile.symbol, key: tile.key)
                    }
                }
                .padding(.top, 12)
            } else if found.isEmpty {
                Text("No category fits. Pick Service.")
                    .font(.apple(14))
                    .foregroundStyle(Hue.inkSecondary)
                    .padding(.top, 14)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(found, id: \.key) { kind in
                        Button { Haptics.selection(); flow.addCategory = kind.key; typed = kind.word } label: {
                            HStack {
                                Text(kind.word).font(.apple(17)).foregroundStyle(Hue.ink)
                                Spacer()
                                if flow.addCategory == kind.key {
                                    Image(systemName: "checkmark").font(.glyph(15, weight: .bold)).foregroundStyle(Hue.ink)
                                }
                            }
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(.row))
                        .accessibilityAddTraits(flow.addCategory == kind.key ? .isSelected : [])
                        Divider().overlay(Hue.hairline)
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    private func tileButton(_ word: String, symbol: String, key: String) -> some View {
        let on = flow.addCategory == key
        return Button { Haptics.selection(); flow.addCategory = key } label: {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: symbol).font(.glyph(20, weight: .regular)).accessibilityHidden(true)
                Spacer(minLength: 0)
                Text(word).font(.apple(15, weight: .medium))
            }
            .foregroundStyle(Hue.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 66, maxHeight: 66, alignment: .leading)
            .background(Hue.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(on ? Hue.ink : Hue.hairline, lineWidth: on ? 2 : 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// 4. Where is it? Airbnb's map with Nextdoor's street suggestions and its "Display this address" switch. Apple's
/// suggestions only fill the typed street; Block Party's own pin comes from the AI check (US Census), and the map's
/// pin here is for the owner's eyes alone.
private struct AddPlace: View {
    @Bindable var flow: ClaimFlow
    @State private var hints = StreetHints()
    @State private var camera = MapCameraPosition.region(.init(center: MapSpots.center, latitudinalMeters: 1600,
                                                              longitudinalMeters: 1600))
    @State private var spot: CLLocationCoordinate2D?
    @FocusState private var typing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AddTitle(words: "Where is it?")
            ZStack(alignment: .top) {
                Map(position: $camera, interactionModes: [.pan, .zoom]) {
                    if let spot { Marker("", coordinate: spot).tint(Hue.ink) }
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .accessibilityHidden(true)
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: "mappin").foregroundStyle(Hue.inkSecondary).accessibilityHidden(true)
                        TextField("", text: $flow.addStreet, prompt: Text("Enter its street").foregroundStyle(Hue.inkSecondary))
                            .textContentType(.fullStreetAddress)
                            .focused($typing)
                            .submitLabel(.done)
                            .onSubmit { find(flow.addStreet, near: Town.display) }
                            .accessibilityLabel("Street address")
                    }
                    .font(.apple(16))
                    .padding(.horizontal, 18)
                    .frame(height: 52)
                    .background(Hue.surface, in: Capsule())
                    .shadow(color: Hue.ink.opacity(0.12), radius: 8, y: 4)
                    if typing && !hints.found.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(hints.found) { hint in
                                Button { Haptics.selection(); pick(hint) } label: {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(hint.title).font(.apple(16)).foregroundStyle(Hue.ink)
                                        Text(hint.subtitle).font(.apple(13)).foregroundStyle(Hue.inkSecondary)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                                    .padding(.horizontal, 18)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.press(.row))
                            }
                        }
                        .background(Hue.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: Hue.ink.opacity(0.12), radius: 8, y: 4)
                    }
                }
                .padding(16)
            }
            .frame(height: 380)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.top, 16)
            Toggle(isOn: $flow.addShowStreet) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show the street on its page").font(.apple(16, weight: .medium)).foregroundStyle(Hue.ink)
                    Text("Turn off if it's your home.").font(.apple(14)).foregroundStyle(Hue.inkSecondary)
                }
            }
            .tint(Hue.ink)
            .padding(.top, 14)
        }
        .onChange(of: flow.addStreet) { _, typed in hints.type(typed) }
        // Back on this question with a street: its pin again.
        .task { find(flow.addStreet, near: Town.display) }
    }

    /// A suggestion: its street fills the field, and the map goes there.
    private func pick(_ hint: StreetHints.Hint) {
        flow.addStreet = hint.title
        typing = false
        hints.type("")
        find(hint.title, near: hint.subtitle)
    }

    /// The map goes to a street and pins it, for the owner's eyes only.
    private func find(_ street: String, near: String) {
        guard !street.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        Task {
            let ask = MKLocalSearch.Request()
            ask.naturalLanguageQuery = "\(street), \(near)"
            ask.resultTypes = .address
            guard let item = try? await MKLocalSearch(request: ask).start().mapItems.first else { return }
            spot = item.location.coordinate
            camera = .region(.init(center: item.location.coordinate, latitudinalMeters: 600, longitudinalMeters: 600))
        }
    }
}

/// Apple's street suggestions near the Town, for the typed words.
@Observable
private final class StreetHints: NSObject, MKLocalSearchCompleterDelegate {
    struct Hint: Identifiable, Sendable { let title: String; let subtitle: String; var id: String { title + subtitle } }
    private(set) var found: [Hint] = []
    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
        completer.region = MKCoordinateRegion(center: MapSpots.center, latitudinalMeters: 20_000, longitudinalMeters: 20_000)
    }

    func type(_ words: String) {
        let words = words.trimmingCharacters(in: .whitespaces)
        if words.isEmpty { found = [] } else { completer.queryFragment = words }
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let hints = completer.results.prefix(4).map { Hint(title: $0.title, subtitle: $0.subtitle) }
        Task { @MainActor in self.found = hints }
    }
}

/// A question's title, Airbnb's big display words.
private struct AddTitle: View {
    let words: String
    /// 28 on every question; 34 on the links, as board A draws it (business-accounts 22).
    var size: CGFloat = 28
    var body: some View {
        Text(words)
            .font(.display(size))
            .foregroundStyle(Hue.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A space for Jesse's art: a dashed box at the size the art comes in (round 6). Nothing to read.
struct ArtSpace: View {
    let width: CGFloat?
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        shape.fill(Hue.onboardingField.opacity(0.5))
            .overlay(shape.strokeBorder(Hue.inkSecondary.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .accessibilityHidden(true)
    }
}
