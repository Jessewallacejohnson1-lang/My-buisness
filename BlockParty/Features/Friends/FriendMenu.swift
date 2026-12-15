//
//  FriendMenu.swift
//  Block Party — the friend sheet (BP app docs/plans/friends, ticket 04), from the ••• on a
//  friend's row, the ••• at the top right of anyone's page, and the Friends button: their
//  photo, name and since when, then Unfollow, Unfriend and Block for a friend, Block for anyone
//  else, and Report for anyone (BP app launch-ready 38). Unfollow (follows 02) keeps the friendship and asks nothing: one tap, and the sheet
//  closes. Unfriend and Block each ask once in Apple's alert over the sheet; saying yes closes
//  the sheet and `FriendsBook` acts. Nobody is told.
//
//  Reference: Facebook's friend sheet (BP app references/friends/fb-requests-4.jpg, 375pt at
//  1:1): the photo 31pt under the sheet's top, 48pt, 13pt to a 20pt bold name over a 17pt
//  grey line, 18pt to a full-width hairline, then 40pt grey circles 16pt apart with a 17pt
//  title 13pt from the circle. Apple's sheet carries it at the height it measures, so it drags
//  down with the finger. Mock Jesse said yes to on 2026-10-13:
//  https://claude.ai/artifact/RUmoV1bdCGHEnFhh97kykH
//

import SwiftUI

extension FriendsMetric {
    static let menuHeadTop: CGFloat = 31
    static let menuFace: CGFloat = 48
    static let menuGap: CGFloat = 13
    static let menuHeadBottom: CGFloat = 18
    static let menuCircle: CGFloat = 40
    static let menuRow: CGFloat = 56
    /// Hairline to the first circle, last circle to the sheet's foot: 16, less the row's own 8.
    static let menuRowsPad: CGFloat = 8
}

struct FriendMenu: View {
    let person: Neighbor
    /// Where you stood when the sheet opened: an Unfriend shouldn't rewrite the sheet as it
    /// slides away.
    @State private var relation: Neighbor.Relation
    @Environment(FriendsBook.self) private var book
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.dismiss) private var dismiss
    /// The question up, and the last one asked, kept while the alert fades so its words don't change.
    @State private var asking: FriendsBook.Action?
    @State private var asked = FriendsBook.Action.block
    @State private var height: CGFloat = 240
    /// Report's reasons up; then the answer: true sent, false failed. `lastSent` keeps the alert's words while it fades.
    @State private var reportAsked = false
    @State private var sent: Bool?
    @State private var lastSent = true
    /// A report on its way: a second pick waits, so a slow network can't send it twice.
    @State private var sending = false

    init(person: Neighbor, relation: Neighbor.Relation) {
        self.person = person
        _relation = State(initialValue: relation)
    }

    /// `friend-menu`: "Friends since October 2026" (this month for a friendship made since the
    /// last read); anyone else, "Neighbor since".
    private var line: String? {
        guard relation == .friends else { return person.sinceLine }
        return ProfileModel.since(from: person.friendsSince ?? Date.now.formatted(.iso8601)).map { "Friends since \($0)" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: FriendsMetric.menuGap) {
                Avatar(avatarUrl: person.avatarUrl, size: FriendsMetric.menuFace, outlined: true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(person.displayName)
                        .font(.display(20))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                    if let line {
                        Text(line)
                            .font(.sans(17))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, FriendsMetric.side)
            .padding(.top, FriendsMetric.menuHeadTop)
            .padding(.bottom, FriendsMetric.menuHeadBottom)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Rectangle().fill(Hue.hairline).frame(height: FriendsMetric.hairline)
            VStack(spacing: 0) {
                if relation != .blocked { followRow }
                ForEach(FriendsBook.menuChoices(for: relation), id: \.self) { row($0) }
                reportRow
            }
            .padding(.vertical, FriendsMetric.menuRowsPad)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Hue.surface)
        .task { if relation != .blocked { await actions.refreshFollow(follow) } }
        .onAppear { book.menuOnScreen = true }
        .onDisappear { book.menuOnScreen = false }
        // `unfriend-confirm` and `block-confirm`, in Apple's alert.
        .alert(asked == .block ? "Block \(person.firstName)?" : "Unfriend \(person.firstName)?",
               isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
               presenting: asking) { action in
            Button(action == .block ? "Block" : "Unfriend", role: .destructive) {
                book.act(action, person)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: { action in
            if action == .block { Text("They won't be able to find you or add you. They won't be told.") }
        }
    }

    private var follow: FollowTarget { FollowTarget(type: .profile, id: person.id) }

    /// `friend-unfollow`: "Unfollow Sam", "Stay friends" under it, as Facebook's. Unfollowed, it
    /// offers Follow back. One tap, no question.
    private var followRow: some View {
        let following = actions.follow(follow, unread: true).isFollowing
        return Button {
            actions.toggleFollow(follow, unread: true)
            dismiss()
        } label: {
            HStack(spacing: FriendsMetric.menuGap) {
                Image(systemName: following ? "person.fill.badge.minus" : "person.fill.badge.plus")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: FriendsMetric.menuCircle, height: FriendsMetric.menuCircle)
                    .background(Hue.fill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(following ? "Unfollow" : "Follow") \(person.firstName)")
                        .font(.sans(17))
                        .foregroundStyle(Hue.ink)
                    if following && relation == .friends {
                        Text("Stay friends")
                            .font(.sans(13))
                            .foregroundStyle(Hue.inkSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.menuRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .onAppear { actions.followOpened(follow) }
        .onDisappear { actions.followClosed(follow) }
    }

    /// `friend-report` (BP app launch-ready 38, mock https://claude.ai/artifact/9SxntgFmZbA4xTV1ggGSDc): "Report Sam",
    /// last and in ink as the rows above (Jesse's pick). The chat's six reasons in Apple's dialog over the sheet, then the
    /// chat's thanks with Block one tap away; OK closes the sheet. Someone already blocked can be reported too.
    private var reportRow: some View {
        Button { reportAsked = true } label: {
            HStack(spacing: FriendsMetric.menuGap) {
                Image(systemName: "exclamationmark.bubble.fill")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: FriendsMetric.menuCircle, height: FriendsMetric.menuCircle)
                    .background(Hue.fill, in: Circle())
                    .accessibilityHidden(true)
                Text("Report \(person.firstName)")
                    .font(.sans(17))
                    .foregroundStyle(Hue.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.menuRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .confirmationDialog("Why are you reporting \(person.firstName)?", isPresented: $reportAsked,
                            titleVisibility: .visible) {
            ForEach(ReportReason.allCases.filter(\.hides)) { reason in
                Button(reason.label) { report(reason) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert(lastSent ? "Thanks for telling us" : "Couldn't send the report",
               isPresented: Binding(get: { sent != nil }, set: { if !$0 { sent = nil } }),
               presenting: sent) { ok in
            if ok && relation != .blocked {
                Button("Block \(person.firstName)", role: .destructive) {
                    book.act(.block, person)
                    dismiss()
                }
            }
            Button("OK", role: .cancel) { if ok { dismiss() } }
        } message: { ok in
            Text(ok ? "We'll look at it. Nobody is told you reported it." : FeedStateCopy.retryMessage)
        }
    }

    private func report(_ reason: ReportReason) {
        guard !sending else { return }
        sending = true
        Task {
            defer { sending = false }
            let ok: Bool
            do {
                try await CommunityAPI(.app).reportPerson(person.id, reason: reason)
                ok = true
            } catch {
                Log.network("FriendMenu.report: \(error)")
                ok = false
            }
            lastSent = ok
            sent = ok
        }
    }

    /// One choice: Facebook's grey circle and title, the whole row to the finger.
    private func row(_ action: FriendsBook.Action) -> some View {
        Button {
            asked = action
            asking = action
        } label: {
            HStack(spacing: FriendsMetric.menuGap) {
                Image(systemName: action == .block ? "hand.raised.fill" : "person.fill.xmark")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: FriendsMetric.menuCircle, height: FriendsMetric.menuCircle)
                    .background(Hue.fill, in: Circle())
                    .accessibilityHidden(true)
                Text(action == .block ? "Block \(person.firstName)" : "Unfriend \(person.firstName)")
                    .font(.sans(17))
                    .foregroundStyle(Hue.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.menuRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
    }
}

/// The friend sheet, from a friend's •••, anyone's page and the Friends button (ticket 04), and
/// `friend-limit`, `friend-name-needed` and a Block that didn't go through, in Apple's alert, on
/// the app's root (follows 05).
private struct FriendSurfaces: ViewModifier {
    let book: FriendsBook
    let actions: RealLifeActions
    /// Edit profile, from a friend request refused for want of a name.
    @State private var addingName = false
    /// The last refusal said, kept while its alert fades so its words don't change.
    @State private var said: FriendsBook.Problem = .limit

    func body(content: Content) -> some View {
        content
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
            .sheet(item: Binding(get: { book.menu }, set: { book.menu = $0 })) { person in
                FriendMenu(person: person, relation: book.relation(person))
                    .environment(book)
                    .environment(actions)
            }
            .onChange(of: book.problem) { _, problem in if let problem { said = problem } }
            .sheet(isPresented: $addingName) { AddNameSheet() }
    }
}

extension View {
    func friendSurfaces(_ book: FriendsBook, actions: RealLifeActions) -> some View {
        modifier(FriendSurfaces(book: book, actions: actions))
    }
}
