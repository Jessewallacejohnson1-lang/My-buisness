//
//  PrivateGroup.swift
//  Block Party — private Groups (BP app docs/plans/start-a-group, ticket 03; Figma frame 7 Jesse said yes to on
//  2026-11-21): to anyone not in one, its name, photo, member count and About, a Members only box and Ask to join;
//  its Admin (its starter, until ticket 04) says yes or no to each ask from Requests, the Friends tab's request rows.
//

import SwiftUI

/// A private Group's rules, for every screen that shows one. Who asked lives in `GroupsModel`.
extension TownGroup {
    /// A private Group you aren't in, weren't invited to and didn't start: Ask to join in Join's place.
    func locked(member: Bool) -> Bool {
        isPrivate && !member && invitedBy == nil && requests == nil
    }

    /// What coming back takes, for a Group that asks before you leave (start-a-group 09): one still waiting on its
    /// checks needs a new invite, a private one its Admin's yes. nil for a Group you can walk back into.
    var leaveWarning: String? {
        if status == .pending { return "To come back, you'll need a new invite." }
        return isPrivate ? "To come back, you'll have to ask to join again." : nil
    }

    /// A tap on Leave asks first: your own Group (hand it over or close it), or one you can't walk back into.
    var asksToLeave: Bool { isAdmin || leaveWarning != nil }
}

/// "Leave this group?" in Apple's list, from the button or row that asked, as Leave this chat? asks (BP app break-it
/// 42). Your own Group says to hand it over or close it: that only tells, so it stays Apple's alert.
struct LeaveGroupQuestion: ViewModifier {
    let group: TownGroup
    @Binding var asking: Bool
    /// Edit group, where there is one to open: the Group page.
    var edit: (() -> Void)? = nil
    let leave: () -> Void

    func body(content: Content) -> some View {
        content
            .alert("You're the Admin", isPresented: asked(admin: true)) {
                if let edit { Button("Edit group", action: edit) }
                Button(edit == nil ? "OK" : "Cancel", role: .cancel) {}
            } message: {
                Text("To leave, hand the group to a member or close it.")
            }
            .confirmationDialog("Leave this group?", isPresented: asked(admin: false), titleVisibility: .visible) {
                Button("Leave", role: .destructive, action: leave)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(group.leaveWarning ?? "")
            }
    }

    private func asked(admin: Bool) -> Binding<Bool> {
        Binding { asking && group.isAdmin == admin } set: { if !$0 { asking = false } }
    }
}

/// The Members only box, mock frame 7: a lock, "Members only", and why.
struct MembersOnlyBox: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock")
                .font(.glyph(28, weight: .light))
                .foregroundStyle(Hue.ink)
                .padding(.bottom, 4)
            Text("Members only")
                .font(.sansSemibold(17))
                .foregroundStyle(Hue.ink)
            Text("Join to see the calendar and who's in.")
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .background(Hue.fill, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// The Admin's asks, oldest first: each person's face and name, Confirm and Delete (the Friends tab's request
/// buttons). An answer leaves the list at once; a failed one comes back with a shake.
struct JoinRequestsPage: View {
    let group: TownGroup
    /// The count on the Group page's Requests row, kept in step.
    @Binding var waiting: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(GroupsModel.self) private var groups
    @State private var people: [Neighbor]?
    @State private var failed = false
    @State private var failures: [String: Int] = [:]

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if let people {
                        if people.isEmpty {
                            PageNote(title: "No requests right now").fillsPage()
                        }
                        ForEach(people) { row($0) }
                    } else if failed {
                        PageNote.failed { await load() }
                            .fillsPage()
                    } else {
                        LoadingRows()
                    }
                }
                .padding(.top, PageMetric.bar + FriendsMetric.resultsTop)
                .animation(reduceMotion ? nil : Motion.smooth, value: people?.map(\.id))
            }
            FriendsTitleBar(title: "Requests", titleUnder: true).accessibilitySortPriority(1)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            let read = try await groups.requests(group.id)
            people = read
            waiting = read.count
        } catch {
            failed = people == nil
        }
    }

    private func row(_ person: Neighbor) -> some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            Avatar(avatarUrl: person.avatarUrl, size: FriendsMetric.requestFace, outlined: true)
            VStack(alignment: .leading, spacing: FriendsMetric.buttonTop) {
                Text(person.displayName)
                    .font(.sansSemibold(17))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                HStack(spacing: FriendsMetric.buttonGap) {
                    button("Confirm", ink: true, person: person) { answer(person, yes: true) }
                    button("Delete", ink: false, person: person) { answer(person, yes: false) }
                }
                .turnBackShake(failures: failures[person.id] ?? 0, shakes: !reduceMotion)
            }
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.vertical, FriendsMetric.requestPad)
        .transition(.opacity)
    }

    private func button(_ title: String, ink: Bool, person: Neighbor, action: @escaping () -> Void) -> some View {
        RelationButtons.rowButton(title, ink: ink, label: "\(title), \(person.displayName)", action: action)
    }

    private func answer(_ person: Neighbor, yes: Bool) {
        guard let at = people?.firstIndex(of: person) else { return }
        people?.remove(at: at)
        waiting = max(0, waiting - 1)
        Haptics.selection()
        Task {
            do {
                // The Group page's member count and You's dot come from the read after it.
                try await groups.answer(group.id, user: person.id, yes: yes)
                if yes { Haptics.success() }
            } catch {
                Log.network("JoinRequestsPage: answer \(yes) for \(person.id) failed: \(error)")
                people?.insert(person, at: min(at, people?.count ?? 0))
                waiting += 1
                failures[person.id, default: 0] += 1
            }
        }
    }
}
