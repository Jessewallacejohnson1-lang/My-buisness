//
//  GroupCards.swift
//  Block Party — what a Group page reads of its people (BP app docs/plans/start-a-group, tickets 10 and 13): the faces
//  `get_group_faces` sends, the next get-together, and Invite friends, the sheet the yellow Invite opens: the Group,
//  your friends with one-tap Invite, then its link and code. The Clubhouse cards left with start-a-group 13.
//

import SwiftUI

/// One face on a Group page: a member, as `get_group_faces` sends them, or under a Groups tab card (`get_groups`).
nonisolated struct GroupFace: Identifiable, Hashable, Decodable, Sendable {
    let userId: String
    var displayName: String? = nil
    var avatarUrl: String? = nil
    /// Your friend: `get_groups`' faces say so (friends 17); `get_group_faces`' don't.
    var friend: Bool? = nil

    var id: String { userId }
}

/// `get_group_faces`, for those inside the Group. A face that won't decode is left out.
nonisolated struct GroupFaces: Equatable, Decodable, Sendable {
    /// Up to 6 members, friends first; you may be among them, and the page leaves you out (it shows "You").
    var members: [GroupFace] = []
    /// Your friends already in the Group, whom Invite friends leaves out.
    var friendsIn: [String] = []
    /// Up to 6 invited who haven't joined, oldest first: the Admin's alone (start-a-group 11).
    var invited: [GroupFace] = []
    /// The Admin's id; nil for a Group from the town's list.
    var admin: String? = nil

    init(members: [GroupFace] = [], friendsIn: [String] = [], invited: [GroupFace] = [], admin: String? = nil) {
        self.members = members
        self.friendsIn = friendsIn
        self.invited = invited
        self.admin = admin
    }

    private struct Lenient<T: Decodable>: Decodable {
        let value: T?
        init(from decoder: Decoder) { value = try? T(from: decoder) }
    }
    private enum Keys: String, CodingKey { case members, friendsIn, invited, admin }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let faces = { (key: Keys) in
            (try? c.decodeIfPresent([Lenient<GroupFace>].self, forKey: key))?.compactMap(\.value) ?? []
        }
        members = faces(.members)
        invited = faces(.invited)
        friendsIn = ((try? c.decodeIfPresent([String].self, forKey: .friendsIn)) ?? []).map { $0.lowercased() }
        admin = (try? c.decodeIfPresent(String.self, forKey: .admin))?.lowercased()
    }
}

/// The page's rules, pure so the tests drive them.
enum GroupCards {
    /// The get-together next: the first still to come that isn't away (another town's, as the hello leaves out).
    static func next(_ meetings: [TownGroup.Meeting], now: Date) -> TownGroup.Meeting? {
        meetings.filter { $0.away != true && YouCalendar.stillToCome($0, now: now) }
            .min { ($0.day, $0.time ?? "") < ($1.day, $1.time ?? "") }
    }
}

/// Invite friends (frame 7), the members' pill's sheet: the Group's picture, name and kind, your friends each with a
/// one-tap Invite that turns into Invited, then Share link, Copy link and Code under a line, as they are now.
struct GroupInviteSheet: View {
    let group: TownGroup
    let members: Int
    /// Friends already in the Group: not offered Invite.
    var inGroup: Set<String> = []

    @Environment(FriendsBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var invited: Set<String> = []
    @State private var failures: [String: Int] = [:]

    /// Frame 7's sizes.
    enum Metric {
        static let side: CGFloat = 16
        static let picture: CGFloat = 56
        static let pictureCorner: CGFloat = 14
        static let headTop: CGFloat = 14
        static let headBottom: CGFloat = 16
        static let rowGap: CGFloat = 14
        static let pill: CGFloat = 34
        static let pillSide: CGFloat = 18
        static let lineTop: CGFloat = 22
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    head
                    let friends = book.friends.filter { !inGroup.contains($0.id.lowercased()) }
                    if !friends.isEmpty {
                        Text("Friends")
                            .font(.sansBold(15))
                            .foregroundStyle(Hue.ink)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.bottom, 4)
                        ForEach(friends) { row($0) }
                    }
                    Hue.hairline.frame(height: 1).padding(.top, Metric.lineTop)
                    GroupInviteWays(group: group, centered: true)
                }
                .padding(.horizontal, Metric.side)
            }
            .background(Hue.paper.ignoresSafeArea())
            .navigationTitle("Invite friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .tint(Hue.ink)
        .task { if !book.loaded { await book.refresh() } }
    }

    private var head: some View {
        HStack(spacing: 12) {
            YouGroupPicture(group: group, placePhoto: true)
                .frame(width: Metric.picture, height: Metric.picture)
                .background(Hue.fill)
                .clipShape(RoundedRectangle(cornerRadius: Metric.pictureCorner, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(group.name).font(.sansSemibold(17)).foregroundStyle(Hue.ink).lineLimit(1)
                Text([GroupPage.nonempty(group.kind), GroupPage.membersText(members)].compactMap { $0 }
                        .joined(separator: " · "))
                    .font(.sans(14))
                    .foregroundStyle(Hue.groupQuiet)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.top, Metric.headTop)
        .padding(.bottom, Metric.headBottom)
    }

    private func row(_ person: Neighbor) -> some View {
        let on = invited.contains(person.id)
        return HStack(spacing: 12) {
            Avatar(avatarUrl: person.avatarUrl, size: InviteMetric.face, outlined: true)
            Text(person.displayName)
                .font(.sansSemibold(16))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button { invite(person) } label: {
                ZStack {
                    Text("Invite").opacity(on ? 0 : 1)
                    Text("Invited").opacity(on ? 1 : 0)
                }
                .font(.displaySemi(15))
            }
            .buttonStyle(MeetupPillStyle(height: Metric.pill, minWidth: 0, grey: on, sidePadding: Metric.pillSide))
            .padding(.vertical, (44 - Metric.pill) / 2).contentShape(Rectangle()).padding(.vertical, -(44 - Metric.pill) / 2)
            .allowsHitTesting(!on)
            .turnBackShake(failures: failures[person.id] ?? 0, shakes: !reduceMotion)
            .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: on)
            .accessibilityLabel(on ? "Invited" : "Invite \(person.firstName)")
        }
        .padding(.vertical, Metric.rowGap / 2)
    }

    /// One tap: Invited at once; a refused or lost write turns back and shakes.
    private func invite(_ person: Neighbor) {
        invited.insert(person.id)
        Haptics.selection()
        #if DEBUG
        if group.id == "sample-group" { return }
        #endif
        Task {
            do {
                try await CommunityAPI(.app).inviteToGroup(group.id, friends: [person.id])
            } catch {
                Log.network("GroupInviteSheet: couldn't invite \(person.id) to \(group.id): \(error)")
                invited.remove(person.id)
                Haptics.error()
                failures[person.id, default: 0] += 1
            }
        }
    }
}
