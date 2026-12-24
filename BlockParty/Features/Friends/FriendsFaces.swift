//
//  FriendsFaces.swift
//  Block Party — the faces row at the Friends tab's top, in the Week's place (BP app docs/plans/friends, ticket 21;
//  mock https://claude.ai/artifact/RYBBKXewjfBoww1f1e7TNL, Jesse picked A on 2026-12-19). Instagram's story row:
//  with friends, Add then your friends; with none, your own contacts, each with a fat share arrow, one tap
//  from Messages with the invite typed; contacts never allowed, a Contacts face and grey faces.
//
//  Contacts already on BlockParty come first with Instagram's black plus: one press sends the friend request and the
//  plus turns to a check (friends 22, mock https://claude.ai/artifact/Y8kdRnfC7YLLUr86zz9XH5). Who is on BlockParty
//  comes from the match kept on the phone (`ContactsKept`): the row spends at most one check a day.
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
    static let arrow: CGFloat = 15.5
    /// The plus and the check in the badge: the mock's 9 pt strokes, 2.2 wide.
    static let mark: CGFloat = 10
    /// Grey faces beside Contacts when contacts are off.
    static let ghosts = 4
    /// At most this many contacts: a sideways row, not the whole book.
    static let contactsShown = 20
}

/// Your contacts as the row shows them, `contactsShown` of them, each a photo first, then A to Z: those the kept match
/// found on BlockParty first, each neighbour once; then those with a phone number (Messages needs one), a number saved
/// twice once (`ContactCodes.invite`'s rule).
enum FriendsFacesPick {
    struct Face: Identifiable, Equatable {
        let contact: PhoneContact
        /// Who the contact is on BlockParty; nil: the invite.
        let neighbor: Neighbor?
        var id: String { contact.id }
    }

    static func faces(_ all: [PhoneContact], found: [ContactsKept.Found] = []) -> [Face] {
        let byCode = Dictionary(found.map { ($0.code, $0.neighbor) }, uniquingKeysWith: { first, _ in first })
        var people = Set<String>(), numbers = Set<String>()
        var on: [Face] = [], off: [Face] = []
        for contact in all.sorted(by: {
            if ($0.thumbnail != nil) != ($1.thumbnail != nil) { return $0.thumbnail != nil }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }) {
            if let neighbor = (contact.emailCodes + contact.phoneCodes).lazy.compactMap({ byCode[$0] }).first {
                if people.insert(neighbor.id).inserted { on.append(Face(contact: contact, neighbor: neighbor)) }
            } else if contact.phone != nil, numbers.insert(contact.phoneCodes.first ?? contact.id).inserted {
                off.append(Face(contact: contact, neighbor: nil))
            }
        }
        return Array((on + off).prefix(FriendsFacesMetric.contactsShown))
    }

    /// The check's codes: the row's own contacts first, so a big book's cap never leaves them out.
    static func send(_ all: [PhoneContact]) -> (emails: [String], phones: [String]) {
        let shown = faces(all).map(\.contact)
        let ids = Set(shown.map(\.id))
        return ContactCodes.payload(shown + all.filter { !ids.contains($0.id) })
    }
}

struct FriendsFacesRow: View {
    /// Your friends, as the page lists them.
    let friends: [Neighbor]
    /// The friends read has landed: until then the row shows grey faces, never contacts that then swap for friends.
    let loaded: Bool
    @Environment(FriendsBook.self) private var book
    /// Contacts read on this visit, those on BlockParty first; nil until read, or when contacts aren't allowed.
    @State private var contacts: [FriendsFacesPick.Face]?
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
                    // Less anyone you blocked: never an invite either.
                    ForEach(contacts.filter { $0.neighbor.map { book.relation($0) != .blocked } ?? true }) { face($0) }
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

    /// A contact's face: on BlockParty, the plus that sends a friend request, then a check (a press on a check, or on
    /// someone who asked you, opens their page); else the invite arrow, a press texting the invite.
    @ViewBuilder private func face(_ face: FriendsFacesPick.Face) -> some View {
        let contact = face.contact
        let first = contact.name.split(separator: " ").first.map(String.init) ?? contact.name
        if let neighbor = face.neighbor {
            let relation = book.relation(neighbor)
            let photo = slot(first) {
                Group {
                    if neighbor.avatarUrl != nil {
                        Avatar(avatarUrl: neighbor.avatarUrl, size: FriendsFacesMetric.face)
                    } else {
                        ContactFace(contact: contact, size: FriendsFacesMetric.face)
                    }
                }
                .overlay(FaceShape().strokeBorder(Hue.ink.opacity(0.16), lineWidth: FriendsMetric.ring))
                .overlay(alignment: .bottomTrailing) { badge(relation == .stranger || relation == .received ? "plus" : "checkmark") }
            }
            Group {
                if relation == .stranger {
                    Button { book.act(.add, neighbor) } label: { photo }
                        .accessibilityLabel("Add \(contact.name) as a friend")
                } else {
                    NavigationLink(value: neighbor) { photo }
                        .accessibilityLabel(relation == .sent ? "\(contact.name), request sent"
                                            : relation == .received ? "\(contact.name) asked to be your friend" : contact.name)
                }
            }
            .buttonStyle(.press(.squish))
            // Kept, so tomorrow's first visit doesn't show a request you already sent as a plus.
            .onChange(of: relation) { _, now in
                if let account { ContactsKept.note([neighbor.id: now], account: account) }
            }
        } else {
            Button { FriendsInvitePresenter.messages(to: contact.phone) } label: {
                slot(first) {
                    ContactFace(contact: contact, size: FriendsFacesMetric.face)
                        .overlay(FaceShape().strokeBorder(Hue.ink.opacity(0.16), lineWidth: FriendsMetric.ring))
                        .overlay(alignment: .bottomTrailing) { badge(nil) }
                }
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Invite \(contact.name)")
        }
    }

    /// Whose match the row keeps and reads; nil without a session.
    private var account: String? { try? Supabase.app.userID }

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
            // A quiet account can't ask (`match_contacts` wants a real one): everyone gets the invite.
            guard let account, Supabase.app.mode.samples || AuthStore.shared.hasAccount else {
                contacts = FriendsFacesPick.faces(all)
                reading = false
                return
            }
            // The kept match shows at once; with none kept, grey faces until the check answers, so no face swaps
            // under a finger.
            if let kept = ContactsKept.read(account) {
                contacts = FriendsFacesPick.faces(all, found: kept.found)
                reading = false
            }
            let send = FriendsFacesPick.send(all)
            let found = await ContactsKept.forRow(account) {
                guard !(send.emails.isEmpty && send.phones.isEmpty) else { return [] }
                // Its own task, so leaving the tab mid-check doesn't drop an answer the server has counted: it's kept.
                return try await Task { try await CommunityAPI(.app).matchContacts(emails: send.emails, phones: send.phones) }.value
            }
            contacts = FriendsFacesPick.faces(all, found: found)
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

    /// Phosphor Bold's fat share arrow (`Tabler/share-fat`; BP app post-card 10, Jesse 2026-12-23: "Yes, change it",
    /// mock `references/faces-arrow/`), white in a black circle ringed with the page; for a
    /// contact on BlockParty, `symbol` in its place (Instagram's plus, then a check).
    private func badge(_ symbol: String?) -> some View {
        Group {
            if let symbol {
                Image(systemName: symbol)
                    .font(.glyph(FriendsFacesMetric.mark, weight: .heavy))
                    .contentTransition(.symbolEffect(.replace))
            } else {
                Image("Tabler/share-fat")
                    .resizable()
                    .frame(width: FriendsFacesMetric.arrow, height: FriendsFacesMetric.arrow)
            }
        }
        .foregroundStyle(Hue.surface)
        .frame(width: FriendsFacesMetric.badge, height: FriendsFacesMetric.badge)
        .background(Circle().fill(Hue.ink))
        .overlay(Circle().strokeBorder(Hue.paper, lineWidth: FriendsFacesMetric.badgeRing))
        .offset(x: FriendsFacesMetric.badgeOut, y: FriendsFacesMetric.badgeOut)
        .accessibilityHidden(true)
    }
}
