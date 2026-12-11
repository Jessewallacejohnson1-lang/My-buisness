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
        VStack(alignment: .leading, spacing: 0) {
            ArtSpace(width: nil, height: 130).padding(.top, 4)
            AddTitle(words: "Add its links").padding(.top, 10)
            Text("Optional. Neighbors tap them on its page.")
                .font(.sans(16))
                .foregroundStyle(Hue.ink)
                .padding(.top, 8)
            linkField("Website", symbol: "globe", text: $flow.addWebsite).padding(.top, 6)
            linkField("Instagram", symbol: "camera", text: $flow.addInstagram)
            linkField("Facebook", symbol: "person.2", text: $flow.addFacebook)
        }
    }

    private func linkField(_ prompt: String, symbol: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.glyph(17, weight: .regular)).foregroundStyle(Hue.inkSecondary)
                .accessibilityHidden(true)
            TextField("", text: text, prompt: Text(prompt).foregroundStyle(Hue.inkSecondary))
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.apple(16))
                .accessibilityLabel(prompt)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(Hue.onboardingField, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.top, 12)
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
    var body: some View {
        Text(words)
            .font(.display(28))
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
