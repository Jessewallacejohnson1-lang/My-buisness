//
//  StartGroupPages.swift
//  Block Party — the pages pushed inside Start a group's sheet (BP app docs/plans/start-a-group, ticket 12; mock
//  `references/start-a-group-lex/r2/` 2, 3 and 4, Jesse's yes 2026-12-16): Group photo, Kind (Edit group opens it too)
//  and Invite friends. Each hides Apple's bar and draws its own top, the glass back circle and the title, with nothing
//  at the right: the one yellow check, on the sheet's first page, makes the Group.
//

import SwiftUI
import PhotosUI

/// A pushed page's top: Apple's bar on a page pushed inside a sheet drops the page 20 pt as the push ends
/// (docs/rules/swift-traps.md), so the page draws the glass back circle, its title in the middle, and nothing at the right.
struct SheetPageTop: View {
    let title: String
    @Environment(\.dismiss) private var dismiss

    /// Music's sheet bar: 44 pt circles, 16 pt in and 16 pt under the sheet's top.
    static let circle: CGFloat = 44
    static let inset: CGFloat = 16

    var body: some View {
        ZStack {
            Text(title)
                .font(.display(18))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
                .padding(.horizontal, Self.circle + 12)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button {
                    Haptics.selection()
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.glyph(19, weight: .semibold))
                        .foregroundStyle(Hue.ink)
                        .frame(width: Self.circle, height: Self.circle)
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
                Spacer()
            }
        }
        .padding(.horizontal, Self.inset)
        .padding(.vertical, Self.inset)
    }
}

// MARK: - Kind

/// The Kind page's chips (mock 4): 20 in Hobbies, Sports and Community, up to two picked.
nonisolated enum GroupKind {
    struct Section: Hashable {
        let head: String
        let kinds: [String]
    }

    static let sections = [
        Section(head: "Hobbies", kinds: ["Crafts", "Book club", "Games", "Music", "Gardening", "Cooking", "Photos"]),
        Section(head: "Sports", kinds: ["Running", "Outdoors", "Biking", "Pickleball", "Fishing", "Golf", "Yoga"]),
        Section(head: "Community", kinds: ["Service", "Making friends", "Faith", "Parents", "Seniors", "Pets"]),
    ]
    static let all = sections.flatMap(\.kinds)
    static let most = 2

    /// A tap on a chip: a picked one drops, and a second picked moves up to first; another joins while fewer than two
    /// are picked.
    static func tap(_ kind: String, in picks: [String]) -> [String] {
        if picks.contains(kind) { return picks.filter { $0 != kind } }
        return picks.count < most ? picks + [kind] : picks
    }

    /// A Group's own Kinds that aren't chips (Veterans, Faith and service), kept at the end of Community.
    static func own(_ picks: [String]) -> [String] { picks.filter { !all.contains($0) } }

    /// The sections as shown for the words typed: only the chips whose name holds them, and no section left empty.
    static func shown(_ words: String, own: [String] = []) -> [Section] {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        return sections.compactMap { section in
            let kinds = (section.head == "Community" ? section.kinds + own : section.kinds)
                .filter { words.isEmpty || $0.localizedStandardContains(words) }
            return kinds.isEmpty ? nil : Section(head: section.head, kinds: kinds)
        }
    }
}

/// What is your group about? Search, the picks on top as ink tokens, and the chips by section (mock 4).
struct GroupKindPage: View {
    @Binding var kinds: [String]
    /// A Group's own Kinds that aren't chips (Edit group).
    var own: [String] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var words = ""

    enum Metric {
        static let side: CGFloat = 16
        static let chip: CGFloat = 36
        static let chipPad: CGFloat = 13
        static let gap: CGFloat = 8
        static let sectionTop: CGFloat = 26
        static let headGap: CGFloat = 12
        /// The picks' row keeps its height with none, so nothing under it moves.
        static let picked: CGFloat = 48
        static let dimmed = 0.4
    }

    var body: some View {
        let shown = GroupKind.shown(words, own: own)
        VStack(spacing: 0) {
            SheetPageTop(title: "Kind")
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 6) {
                        Text("What is your group about?")
                            .font(.display(28))
                            .foregroundStyle(Hue.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Up to two")
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    FriendsSearchField(words: $words, capsule: true)
                        .padding(.horizontal, Metric.side)
                        .padding(.top, 20)
                    FlowLayout(spacing: Metric.gap) {
                        ForEach(kinds, id: \.self) { token($0) }
                    }
                    .padding(.horizontal, Metric.side)
                    .padding(.top, 12)
                    .frame(minHeight: Metric.picked, alignment: .top)
                    if shown.isEmpty {
                        Text("No results")
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .padding(.horizontal, Metric.side)
                            .padding(.top, Metric.sectionTop)
                    }
                    ForEach(shown, id: \.head) { section in
                        VStack(alignment: .leading, spacing: Metric.headGap) {
                            // The mock's head and chevron; every chip already shows, so the head does nothing.
                            HStack(spacing: 4) {
                                Text(section.head).font(.display(20)).foregroundStyle(Hue.ink)
                                Image(systemName: "chevron.right")
                                    .font(.glyph(15, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                            FlowLayout(spacing: Metric.gap) {
                                ForEach(section.kinds, id: \.self) { chip($0) }
                            }
                        }
                        .padding(.horizontal, Metric.side)
                        .padding(.top, Metric.sectionTop)
                    }
                }
                .padding(.bottom, 32)
                .animation(reduceMotion ? nil : Motion.snappy, value: kinds)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func tap(_ kind: String) {
        Haptics.selection()
        kinds = GroupKind.tap(kind, in: kinds)
    }

    /// A chip: grey, BP yellow lit once picked, dimmed while two others are.
    private func chip(_ kind: String) -> some View {
        let on = kinds.contains(kind)
        let waits = !on && kinds.count >= GroupKind.most
        return Button { tap(kind) } label: {
            Text(kind)
                .font(on ? .displaySemi(17) : .sans(17))
                .foregroundStyle(Hue.ink)
                .padding(.horizontal, Metric.chipPad)
                .frame(height: Metric.chip)
                .background {
                    if on {
                        // Near flat, as the mock's picked chip: lit, one small shadow (kit .chip.on).
                        YellowDiscStyle.lit(Capsule()).shadow(color: Hue.ink.opacity(0.08), radius: 1, y: 1)
                    } else {
                        Capsule().fill(Hue.groupedFill)
                    }
                }
                .opacity(waits ? Metric.dimmed : 1)
                // 44 pt to the finger: 4 pt above and below, within the 8 pt between rows.
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .padding(.vertical, -4)
        }
        .buttonStyle(.press(.squish))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A pick on top: ink, with an x that drops it.
    private func token(_ kind: String) -> some View {
        Button { tap(kind) } label: {
            HStack(spacing: 7) {
                Text(kind).font(.sans(17))
                Image(systemName: "xmark")
                    .font(.glyph(11, weight: .semibold))
                    .opacity(0.75)
            }
            .foregroundStyle(Hue.surface)
            .padding(.leading, 15)
            .padding(.trailing, 12)
            .frame(height: Metric.chip)
            .background(Hue.ink, in: Capsule())
            // 44 pt to the finger, as the chips.
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .padding(.vertical, -4)
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Remove \(kind)")
    }
}

// MARK: - Group photo

/// The town photos Group photo offers after Choose from Photos (mock 3's order): bundled from the round 2 mock's
/// `img/` on Jesse's yes (2026-12-16), each with what it shows.
nonisolated enum GroupPhoto {
    static let town: [(name: String, label: String)] = [
        ("group-farmers-market", "Farmers market"), ("group-festivals", "Festival"), ("group-live-music", "Live music"),
        ("group-millstream", "Millstream Park"), ("group-trails", "Trail"), ("group-books", "Library"),
        ("group-yoga", "Yoga"), ("group-breweries", "Brewery"),
    ]

    /// The middle square of a photo, the shape every picture shows in.
    static func square(_ image: UIImage) -> UIImage {
        let w = image.size.width, h = image.size.height
        let side = min(w, h)
        guard side > 0, w != h else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(at: CGPoint(x: (side - w) / 2, y: (side - h) / 2))
        }
    }
}

/// Group photo (mock 3): two big circles a row, Choose from Photos first, then the picked photo, then the town's.
struct GroupPhotoPage: View {
    /// The photo picked, from Photos or the town; shown second.
    let image: UIImage?
    /// The town photo picked, which leaves its own spot.
    let town: String?
    @Binding var pick: PhotosPickerItem?
    /// A town photo tapped, and its middle square.
    let chose: (String, UIImage) -> Void

    enum Metric {
        static let circle: CGFloat = 172
        static let gap: CGFloat = 18
        /// The picked one: a white gap, then an ink ring, outside the circle; Photos' check on its edge.
        static let gapRing: CGFloat = 3.5
        static let ring: CGFloat = 2.5
        static let check: CGFloat = 30
        static let checkGlyph: CGFloat = 16
        /// The check's middle on the circle's edge at 45 degrees: 64 pt right and down from the middle.
        static let checkOffset: CGFloat = 64
        static let libraryGlyph: CGFloat = 28
        /// The first row sits 16 pt under the bar, clear of its circles.
        static let top: CGFloat = 16
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetPageTop(title: "Group photo")
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(Metric.circle), spacing: Metric.gap), count: 2),
                          spacing: Metric.gap) {
                    PhotosPicker(selection: $pick, matching: .images, photoLibrary: .shared()) {
                        VStack(spacing: 10) {
                            Image(systemName: "photo")
                                .font(.glyph(Metric.libraryGlyph))
                            Text("Choose from\nPhotos")
                                .font(.displaySemi(17))
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(Hue.ink)
                        .frame(width: Metric.circle, height: Metric.circle)
                        .background(Hue.groupedFill, in: Circle())
                        .contentShape(Circle())
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Choose from Photos")
                    if let image {
                        PickedPhoto(image: image)
                            .accessibilityLabel("Picked photo")
                            .accessibilityAddTraits(.isSelected)
                    }
                    ForEach(GroupPhoto.town.filter { $0.name != town }, id: \.name) { photo in
                        Button {
                            Haptics.selection()
                            if let full = UIImage(named: "\(photo.name).jpg") { chose(photo.name, GroupPhoto.square(full)) }
                        } label: {
                            circle(UIImage(named: "\(photo.name).jpg"))
                        }
                        .buttonStyle(.press(.squish))
                        .accessibilityLabel(photo.label)
                    }
                }
                .padding(.top, Metric.top)
                .padding(.bottom, 40)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func circle(_ image: UIImage?) -> some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Hue.groupedFill
            }
        }
        .frame(width: Metric.circle, height: Metric.circle)
        .clipShape(Circle())
    }

    /// The picked photo, ringed, with the yellow check on its edge; a tap goes back with it.
    private struct PickedPhoto: View {
        let image: UIImage
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            Button {
                Haptics.selection()
                dismiss()
            } label: {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: Metric.circle, height: Metric.circle)
                    .clipShape(Circle())
                    .padding(Metric.gapRing)
                    .overlay { Circle().strokeBorder(Hue.ink, lineWidth: Metric.ring).padding(-Metric.ring) }
                    .padding(-Metric.gapRing)
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.glyph(Metric.checkGlyph, weight: .semibold))
                            .foregroundStyle(Hue.onBrandDisc)
                            .frame(width: Metric.check, height: Metric.check)
                            .background {
                                YellowDiscStyle.lit(Circle()).overlay { Circle().strokeBorder(Hue.paper, lineWidth: 2) }
                            }
                            .offset(x: Metric.checkOffset, y: Metric.checkOffset)
                    }
            }
            .buttonStyle(.press(.squish))
        }
    }
}

// MARK: - Invite friends

/// A picked friend's face with its x, and their first name under it: on the sheet (60 pt) and over Invite friends (64).
struct InvitedFace: View {
    let person: Neighbor
    let size: CGFloat
    let remove: () -> Void

    /// The x: a grey circle in a white ring, over the face's top right.
    static func removeSide(_ size: CGFloat) -> CGFloat { size < 62 ? 22 : 24 }

    var body: some View {
        VStack(spacing: 5) {
            Avatar(avatarUrl: person.avatarUrl, size: size)
                .overlay(alignment: .topTrailing) {
                    let side = Self.removeSide(size)
                    Button(action: remove) {
                        Image(systemName: "xmark")
                            .font(.glyph(side < 24 ? 10 : 11, weight: .bold))
                            .foregroundStyle(Hue.ink)
                            .frame(width: side, height: side)
                            .background(Hue.fill, in: Circle())
                            .overlay { Circle().strokeBorder(Hue.paper, lineWidth: 2).padding(-2) }
                            .contentShape(Circle().inset(by: (side - PageMetric.tapMin) / 2))
                    }
                    .buttonStyle(.press(.squish))
                    .offset(x: 4, y: -2)
                    .accessibilityLabel("Remove \(person.displayName)")
                }
            Text(person.displayName.split(separator: " ").first.map(String.init) ?? person.displayName)
                .font(.sans(13))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
                .frame(width: size + 8)
        }
    }
}

/// Invite friends (mock 2), a picker inside the sheet: the picked faces on top, search, and your friends in one grey
/// card with yellow selection circles. The invites go once the Group is made; Share link and Code wait on the Group page.
struct InviteFriendsView: View {
    @Binding var picked: Set<String>

    @Environment(FriendsBook.self) private var book
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var words = ""

    enum Metric {
        static let side: CGFloat = 16
        static let words: CGFloat = 32
        static let face: CGFloat = 64
        static let faceGap: CGFloat = 20
        static let row: CGFloat = 60
        static let rowFace: CGFloat = 40
        /// A row's line starts at the words: 16 in, a 40 pt face, 12 between.
        static let lineLead: CGFloat = 68
        static let select: CGFloat = 24
        static let corner: CGFloat = 26
    }

    var body: some View {
        let people = book.friends.filter { picked.contains($0.id) }
        VStack(spacing: 0) {
            SheetPageTop(title: "Invite friends")
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    if !people.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(alignment: .top, spacing: Metric.faceGap) {
                                ForEach(people) { person in
                                    InvitedFace(person: person, size: Metric.face) { toggle(person) }
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .padding(.horizontal, Metric.side)
                            .padding(.top, 6)
                        }
                        .padding(.bottom, 16)
                    }
                    FriendsSearchField(words: $words, capsule: true)
                        .padding(.horizontal, Metric.side)
                    if !book.loaded {
                        // Friends still on their way, or their read failed: say so, and read again on a tap.
                        if book.failed {
                            Button("Couldn't load your friends. Try again") { Task { await book.refresh() } }
                                .font(.sans(15))
                                .foregroundStyle(Hue.inkSecondary)
                                .padding(.horizontal, Metric.words)
                                .padding(.top, 12)
                        } else {
                            // Loading is a skeleton (LoadingGuardTests): three rows in the card's own shape.
                            VStack(spacing: 0) {
                                ForEach(0..<3, id: \.self) { _ in
                                    HStack(spacing: 12) {
                                        SkeletonCircle(diameter: Metric.rowFace)
                                        SkeletonLine(widthFraction: 0.5, height: 14)
                                    }
                                    .padding(.horizontal, Metric.side)
                                    .frame(height: Metric.row)
                                }
                            }
                            .background(Hue.groupedFill)
                            .clipShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
                            .padding(.horizontal, Metric.side)
                            .padding(.top, 38)
                            .shimmering()
                            .accessibilityHidden(true)
                        }
                    } else if book.friends.isEmpty {
                        footnote("Add friends on the Friends tab to invite them.")
                    } else if shown.isEmpty, !words.isEmpty {
                        footnote("No results")
                    } else if !shown.isEmpty {
                        Text("Friends")
                            .font(.displaySemi(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .padding(.horizontal, Metric.words)
                            .padding(.top, 22)
                            .padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                        LazyVStack(spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { index, person in
                                row(person, line: index > 0)
                            }
                        }
                        .background(Hue.groupedFill)
                        .clipShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
                        .padding(.horizontal, Metric.side)
                    }
                }
                .padding(.bottom, 32)
                .animation(reduceMotion ? nil : Motion.smooth, value: picked)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { if !book.loaded { await book.refresh() } }
    }

    private var shown: [Neighbor] {
        let w = words.trimmingCharacters(in: .whitespaces)
        return w.isEmpty ? book.friends : book.friends.filter { $0.displayName.localizedCaseInsensitiveContains(w) }
    }

    private func toggle(_ person: Neighbor) {
        Haptics.selection()
        if picked.contains(person.id) { picked.remove(person.id) } else { picked.insert(person.id) }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.sans(15))
            .foregroundStyle(Hue.inkSecondary)
            .padding(.horizontal, Metric.words)
            .padding(.top, 8)
    }

    private func row(_ person: Neighbor, line: Bool) -> some View {
        let on = picked.contains(person.id)
        return Button { toggle(person) } label: {
            HStack(spacing: 12) {
                Avatar(avatarUrl: person.avatarUrl, size: Metric.rowFace)
                VStack(alignment: .leading, spacing: 0) {
                    Text(person.displayName).font(.sans(17)).foregroundStyle(Hue.ink).lineLimit(1)
                    if let mutual = person.mutualLine {
                        Text(mutual).font(.sans(15)).foregroundStyle(Hue.inkSecondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                SelectCircle(on: on, side: Metric.select)
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.row)
            .overlay(alignment: .top) {
                // Apple's line in a card: it starts at the words.
                if line {
                    Hue.fieldRule.opacity(0.5)
                        .frame(height: 1 / displayScale)
                        .padding(.leading, Metric.lineLead)
                        .padding(.trailing, Metric.side)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .accessibilityLabel(person.displayName)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// iOS's selection circle in BP yellow: an empty ring, then the yellow lit with an ink check.
struct SelectCircle: View {
    let on: Bool
    let side: CGFloat

    var body: some View {
        ZStack {
            if on {
                YellowDiscStyle.lit(Circle())
                Image(systemName: "checkmark")
                    .font(.glyph(side * 0.5, weight: .bold))
                    .foregroundStyle(Hue.onBrandDisc)
            } else {
                Circle().strokeBorder(.tertiary, lineWidth: 1.5)
            }
        }
        .frame(width: side, height: side)
    }
}
