//
//  FriendMenu.swift
//  Block Party — the friend menu: Apple's own menu from the ••• on a friend's row, the ••• at the top right of anyone's
//  page, and the Friends button, as on a Place, a Group, a chat and your own post (BP app break-it 49, Jesse's pick A
//  on the Same feel page, 2026-12-25: "yes can you run all of them"). Its rows are the friend sheet's of 2026-10-13,
//  which it replaces: Unfollow (or Follow), then Unfriend for a friend, then Block and Report, the last two red.
//  Unfollow (follows 02) keeps the friendship and asks nothing. Unfriend and Block each ask once in Apple's list, opening
//  from the menu's own button (`friendMenuAsks`, BP app break-it 42). Report asks why on the app's root (`Report.swift`,
//  codebase-health-5 09), since the menu closes on a pick. Nobody is told.
//

import SwiftUI

/// The friend menu's rows, for a `Menu`'s content.
struct FriendMenu: View {
    let person: Neighbor
    @Environment(FriendsBook.self) private var book
    @Environment(RealLifeActions.self) private var actions
    @Environment(Reporter.self) private var reporter: Reporter?
    @Environment(\.friendAsker) private var asker

    var body: some View {
        let relation = book.relation(person)
        if relation != .blocked { followRow(friends: relation == .friends) }
        ForEach(FriendsBook.menuChoices(for: relation), id: \.self) { action in
            Button(role: action == .block ? .destructive : nil) {
                book.asking = FriendsBook.Question(action: action, person: person, asker: asker)
            } label: {
                Label(action == .block ? "Block \(person.firstName)" : "Unfriend \(person.firstName)",
                      systemImage: action == .block ? "hand.raised" : "person.fill.xmark")
            }
        }
        // `friend-report`: someone already blocked can be reported too.
        Button(role: .destructive) {
            reporter?.asking = .person(person) { try await CommunityAPI(.app).reportPerson(person.id, reason: $0) }
        } label: {
            Label("Report \(person.firstName)", systemImage: "flag")
        }
    }

    /// `friend-unfollow`: "Unfollow Sam", "Stay friends" under it, as Facebook's. Unfollowed, it offers Follow back.
    /// One tap, no question. Before a read (their page reads it), a friend counts as followed and anyone else not.
    private func followRow(friends: Bool) -> some View {
        let follow = FollowTarget(type: .profile, id: person.id)
        let following = actions.follow(follow, unread: friends).isFollowing
        // A menu row reads its first Text as the title, a second as the line under it, and the Image as its icon.
        return Button { actions.toggleFollow(follow, unread: friends) } label: {
            Text("\(following ? "Unfollow" : "Follow") \(person.firstName)")
            if following && friends { Text("Stay friends") }
            Image(systemName: following ? "person.badge.minus" : "person.badge.plus")
        }
    }
}

/// The friend menu's questions (`unfriend-confirm`, `block-confirm`) in Apple's list (BP app break-it 42), on the view
/// that `asker` names: a menu's button (`friendMenuAsks`), or with nil the app's root, for a menu with no button named.
private struct FriendQuestion: ViewModifier {
    let book: FriendsBook
    let asker: UUID?
    /// The last question, kept while it fades so its words don't change.
    @State private var asked: FriendsBook.Question?

    /// The question up now, when this view is the one that asks it.
    private var mine: FriendsBook.Question? { book.asking?.asker == asker ? book.asking : nil }

    func body(content: Content) -> some View {
        let question = mine ?? asked
        return content
            .confirmationDialog(question.map { "\($0.action == .block ? "Block" : "Unfriend") \($0.person.firstName)?" } ?? "",
                                isPresented: Binding(get: { mine != nil }, set: { if !$0 { book.asking = nil } }),
                                titleVisibility: .visible, presenting: mine) { question in
                Button(question.action == .block ? "Block" : "Unfriend", role: .destructive) {
                    book.act(question.action, question.person)
                }
                Button("Cancel", role: .cancel) {}
            } message: { question in
                if question.action == .block { Text("They won't be able to find you or add you. They won't be told.") }
            }
            .onChange(of: mine) { _, question in if let question { asked = question } }
    }
}

/// On a `Menu` of `FriendMenu` rows: its Unfriend and Block ask from this button.
private struct FriendMenuAsks: ViewModifier {
    @Environment(FriendsBook.self) private var book
    @State private var asker = UUID()

    func body(content: Content) -> some View {
        content
            .environment(\.friendAsker, asker)
            .modifier(FriendQuestion(book: book, asker: asker))
    }
}

extension EnvironmentValues {
    /// The friend menu's button, for the rows inside it: where their questions open from.
    @Entry var friendAsker: UUID?
}

/// `friend-limit`, `friend-name-needed` and a Block that didn't go through, which ask nothing, in Apple's alert, and
/// the friend menu's questions for a menu with no button named; on the app's root (follows 05).
private struct FriendSurfaces: ViewModifier {
    let book: FriendsBook
    /// Edit profile, from a friend request refused for want of a name.
    @State private var addingName = false
    /// The last refusal said, kept while its alert fades so its words don't change.
    @State private var said: FriendsBook.Problem = .limit

    func body(content: Content) -> some View {
        content
            .modifier(FriendQuestion(book: book, asker: nil))
            .alert((book.problem ?? said).title,
                   isPresented: Binding(get: { book.problem != nil },
                                        set: { if !$0 { book.problem = nil } }),
                   presenting: book.problem) { problem in
                if problem == .nameNeeded {
                    Button("Cancel", role: .cancel) {}
                    Button("Add name") { addingName = true }
                } else {
                    Button("OK", role: .cancel) {}
                }
            } message: { problem in
                if let message = problem.message { Text(message) }
            }
            .onChange(of: book.problem) { _, problem in if let problem { said = problem } }
            .sheet(isPresented: $addingName) { AddNameSheet() }
    }
}

extension View {
    func friendSurfaces(_ book: FriendsBook) -> some View {
        modifier(FriendSurfaces(book: book))
    }

    /// On a `Menu` of `FriendMenu` rows: "Unfriend Sam?" and "Block Sam?" open from its button.
    func friendMenuAsks() -> some View {
        modifier(FriendMenuAsks())
    }
}
