//
//  FriendsFaces.swift
//  Block Party — the faces row at the Friends tab's top, in the Week's place (BP app docs/plans/friends, ticket 21;
//  mock https://claude.ai/artifact/RYBBKXewjfBoww1f1e7TNL, Jesse picked A on 2026-12-19). Instagram's story row:
//  with friends, Add then your friends; with none, your own contacts, each with the feed cards' share arrow, one tap
//  from Messages with the invite typed; contacts never allowed, a Contacts face and grey faces.
//
//  The contacts are read on the phone and never leave it: no server check is spent here.
//

import Contacts
import SwiftUI

/// Sizes from the mock (`references/friends-faces-row/mock.html`, 1 CSS px = 1 pt).
nonisolated enum FriendsFacesMetric {
    static let face: CGFloat = 64
    static let slot: CGFloat = 68
    static let gap: CGFloat = 14
    static let top: CGFloat = 12
    static let bottom: CGFloat = 10
    static let nameTop: CGFloat = 5
    /// The share arrow's black circle on a contact's face, its paper ring, and the arrow in it.
    static let badge: CGFloat = 24
    static let badgeRing: CGFloat = 2
    static let badgeOut: CGFloat = 2
    static let arrow = CGSize(width: 13, height: 11.5)
    /// Grey faces beside Contacts when contacts are off.
    static let ghosts = 4
    /// At most this many contacts: a sideways row, not the whole book.
    static let contactsShown = 20
}

/// Your contacts as the row shows them: those with a phone number (Messages needs one), a photo first, then A to Z,
/// a number saved twice once (`ContactCodes.invite`'s rule), `contactsShown` of them.
nonisolated enum FriendsFacesPick {
    static func contacts(_ all: [PhoneContact]) -> [PhoneContact] {
        var seen = Set<String>()
        return all.filter { $0.phone != nil }
            .sorted {
                if ($0.thumbnail != nil) != ($1.thumbnail != nil) { return $0.thumbnail != nil }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            .filter { seen.insert($0.phoneCodes.first ?? $0.id).inserted }
            .prefix(FriendsFacesMetric.contactsShown).map { $0 }
    }
}

struct FriendsFacesRow: View {
    /// Your friends, as the page lists them.
    let friends: [Neighbor]
    /// The friends read has landed: until then the row shows grey faces, never contacts that then swap for friends.
    let loaded: Bool
    /// Contacts read on this visit; nil until read, or when contacts aren't allowed.
    @State private var contacts: [PhoneContact]?
    /// Contacts allowed, the read still out: grey faces, not the Contacts face.
    @State private var reading = false

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: FriendsFacesMetric.gap) {
                if !loaded || reading {
                    ghosts(FriendsFacesMetric.ghosts + 1)
                } else if !friends.isEmpty {
                    NavigationLink(value: FriendsRoute.contacts) {
                        slot("Add") { roundGlyph("plus", size: 22) }
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Add friends")
                    ForEach(friends) { person in
                        NavigationLink(value: person) {
                            slot(person.firstName) { Avatar(avatarUrl: person.avatarUrl, size: FriendsFacesMetric.face, outlined: true) }
                        }
                        .buttonStyle(.press(.squish))
                        .accessibilityLabel(person.displayName)
                    }
                } else if let contacts, !contacts.isEmpty {
                    ForEach(contacts) { contact in
                        Button { FriendsInvitePresenter.messages(to: contact.phone) } label: {
                            slot(contact.name.split(separator: " ").first.map(String.init) ?? contact.name) {
                                ContactFace(contact: contact, size: FriendsFacesMetric.face)
                                    .overlay(FaceShape().strokeBorder(Hue.ink.opacity(0.16), lineWidth: FriendsMetric.ring))
                                    .overlay(alignment: .bottomTrailing) { badge }
                            }
                        }
                        .buttonStyle(.press(.squish))
                        .accessibilityLabel("Invite \(contact.name)")
                    }
                } else {
                    // Pushed, and only there does iPhone ask for contacts; said no, its page has Allow in Settings.
                    NavigationLink(value: FriendsRoute.contacts) {
                        slot("Contacts") { roundGlyph("person.crop.circle.badge.plus", size: 24) }
                    }
                    .buttonStyle(.press(.squish))
                    // A grey face acts like one: it opens Contacts too (the review, taste.md's alive line).
                    ForEach(0..<FriendsFacesMetric.ghosts, id: \.self) { _ in
                        NavigationLink(value: FriendsRoute.contacts) { slot(" ") { Circle().fill(Hue.ghostFace) } }
                            .buttonStyle(.press(.squish))
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.top, FriendsFacesMetric.top)
            .padding(.bottom, FriendsFacesMetric.bottom)
        }
        .contentMargins(.horizontal, FriendsMetric.side, for: .scrollContent)
        .visitTask { await read() }
    }

    /// Only once contacts are allowed (the row never asks), and only for someone with no friends, who sees them.
    private func read() async {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .notDetermined, .denied, .restricted:
            contacts = nil
        default:
            guard friends.isEmpty else { return }
            if contacts == nil { reading = true }
            let store = CNContactStore()
            let all = await Task.detached { ContactsMatch.read(store) }.value
            contacts = FriendsFacesPick.contacts(all)
            reading = false
        }
    }

    private func ghosts(_ count: Int) -> some View {
        ForEach(0..<count, id: \.self) { _ in
            slot(" ") { Circle().fill(Hue.ghostFace) }.accessibilityHidden(true)
        }
    }

    private func slot(_ word: String, @ViewBuilder face: () -> some View) -> some View {
        VStack(spacing: FriendsFacesMetric.nameTop) {
            face().frame(width: FriendsFacesMetric.face, height: FriendsFacesMetric.face)
            Text(word)
                .font(.sans(12))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
        }
        .frame(width: FriendsFacesMetric.slot)
        .contentShape(Rectangle())
    }

    private func roundGlyph(_ name: String, size: CGFloat) -> some View {
        Image(systemName: name)
            .font(.glyph(size, weight: .medium))
            .foregroundStyle(Hue.ink)
            .frame(width: FriendsFacesMetric.face, height: FriendsFacesMetric.face)
            .background(Circle().fill(Hue.fill))
    }

    /// The Town feed cards' share arrow (`Tabler/reddit-share`), white in a black circle ringed with the page.
    private var badge: some View {
        Image("Tabler/reddit-share")
            .resizable()
            .frame(width: FriendsFacesMetric.arrow.width, height: FriendsFacesMetric.arrow.height)
            .foregroundStyle(Hue.surface)
            .frame(width: FriendsFacesMetric.badge, height: FriendsFacesMetric.badge)
            .background(Circle().fill(Hue.ink))
            .overlay(Circle().strokeBorder(Hue.paper, lineWidth: FriendsFacesMetric.badgeRing))
            .offset(x: FriendsFacesMetric.badgeOut, y: FriendsFacesMetric.badgeOut)
            .accessibilityHidden(true)
    }
}
