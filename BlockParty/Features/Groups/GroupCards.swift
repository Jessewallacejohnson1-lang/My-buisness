//
//  GroupCards.swift
//  Block Party — a Group page's cards (BP app docs/plans/start-a-group, ticket 10; Figma frames 4, 5 and 7, Jesse's
//  yes 2026-12-11, beside Clubhouse's home). Under the Group's name: Pinned, Next, Group chat, Calendar and Members,
//  as Clubhouse's cards in the Admin's card colour, with Clubhouse's heap of faces; and Invite friends, the sheet the
//  members' "+ Invite" pill opens: the Group, your friends with one-tap Invite, then its link and code.
//

import SwiftUI

/// The Admin's card colour (`get_group_look`): the mock's six swatches, in order. With none picked, cream.
nonisolated enum GroupCardColour: String, CaseIterable, Identifiable, Sendable {
    case cream, green, blue, pink, lilac, sand

    var id: String { rawValue }
    var name: String { rawValue.capitalized }
}

extension GroupCardColour {
    var fill: Color {
        switch self {
        case .cream: Hue.groupCream
        case .green: Hue.groupGreen
        case .blue: Hue.groupBlue
        case .pink: Hue.groupPink
        case .lilac: Hue.groupLilac
        case .sand: Hue.groupSand
        }
    }
}

/// A Group's look (`get_group_look`): its card colour, and Pinned, which only its members and Admin are sent.
nonisolated struct GroupLook: Equatable, Decodable, Sendable {
    var colour: GroupCardColour?
    var pinned: String?

    init(colour: GroupCardColour? = nil, pinned: String? = nil) {
        self.colour = colour
        self.pinned = pinned
    }

    private enum Keys: String, CodingKey { case colour, pinned }

    /// A colour the app doesn't know reads as none, never a failed read.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        colour = (try? c.decodeIfPresent(String.self, forKey: .colour)).flatMap(GroupCardColour.init(rawValue:))
        pinned = (try? c.decodeIfPresent(String.self, forKey: .pinned))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
    }
}

extension GroupLook {
    var fill: Color { (colour ?? .cream).fill }
}

/// One face on a card: a member, as `get_group_faces` sends them.
nonisolated struct GroupFace: Identifiable, Hashable, Decodable, Sendable {
    let userId: String
    var displayName: String? = nil
    var avatarUrl: String? = nil

    var id: String { userId }
}

/// `get_group_faces`, for those inside the Group: never you. A face that won't decode is left out.
nonisolated struct GroupFaces: Equatable, Decodable, Sendable {
    var members: [GroupFace] = []
    var chat: [GroupFace] = []
    /// Up to 4 who added the next get-together, and how many did.
    var next: [GroupFace] = []
    var nextCount = 0
    /// Your friends already in the Group, whom Invite friends leaves out.
    var friendsIn: [String] = []

    init(members: [GroupFace] = [], chat: [GroupFace] = [], next: [GroupFace] = [], nextCount: Int = 0,
         friendsIn: [String] = []) {
        self.members = members
        self.chat = chat
        self.next = next
        self.nextCount = nextCount
        self.friendsIn = friendsIn
    }

    private struct Lenient<T: Decodable>: Decodable {
        let value: T?
        init(from decoder: Decoder) { value = try? T(from: decoder) }
    }
    private enum Keys: String, CodingKey { case members, chat, next, nextCount, friendsIn }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let faces = { (key: Keys) in
            (try? c.decodeIfPresent([Lenient<GroupFace>].self, forKey: key))?.compactMap(\.value) ?? []
        }
        members = faces(.members)
        chat = faces(.chat)
        next = faces(.next)
        nextCount = (try? c.decodeIfPresent(Int.self, forKey: .nextCount)) ?? 0
        friendsIn = ((try? c.decodeIfPresent([String].self, forKey: .friendsIn)) ?? []).map { $0.lowercased() }
    }
}

/// The cards' rules, pure so the tests drive them.
enum GroupCards {
    /// The +N after the faces shown: the rest, never "+0".
    static func more(total: Int, shown: Int) -> Int? {
        total > shown ? total - shown : nil
    }

    /// The Next card's get-together: the first still to come that isn't away (another town's, as the hello leaves
    /// out).
    static func next(_ meetings: [TownGroup.Meeting], now: Date) -> TownGroup.Meeting? {
        meetings.filter { $0.away != true && YouCalendar.stillToCome($0, now: now) }
            .min { ($0.day, $0.time ?? "") < ($1.day, $1.time ?? "") }
    }

    /// Who added the next get-together, you first once you have: the faces and the count.
    static func nextFaces(others: [GroupFace], othersCount: Int, me: GroupFace?) -> (faces: [GroupFace], count: Int) {
        guard let me else { return (others, othersCount) }
        return ([me] + others.filter { $0.id != me.id }, othersCount + 1)
    }

    /// The Calendar card's tiles' words: "THU" over "12".
    static func tile(_ day: Date) -> (weekday: String, day: String) {
        (Town.format(day, "EEE"), Town.format(day, "d"))
    }
}

/// Figma frame 4's sizes, 1 pt to the mock's pixel.
enum GroupCardMetric {
    /// The cards 10 pt in from each side of the phone, 10 pt apart, with 28 pt corners.
    static let side: CGFloat = 10
    static let gap: CGFloat = 10
    static let corner: CGFloat = 28
    /// The words 18 pt in, the faces 12 pt from the right, 16 pt over and under.
    static let leading: CGFloat = 18
    static let trailing: CGFloat = 12
    static let vertical: CGFloat = 16
    /// The label: 14 pt on a 22 pt line, 6 pt over the title; an unread chat's 9 pt dot 8 pt after it.
    static let label: CGFloat = 14
    static let labelLine: CGFloat = 22
    static let labelGap: CGFloat = 6
    static let dot: CGFloat = 9
    static let title: CGFloat = 19
    static let pinned: CGFloat = 17
    static let quiet: CGFloat = 14
    static let quietTop: CGFloat = 4
    /// Next's Add: a 32 pt pill, 10 pt under the place.
    static let add: CGFloat = 32
    /// Grows the Add pill's touch to 44 pt without moving it.
    static let tapGrow: CGFloat = (44 - add) / 2
    static let addTop: CGFloat = 10
    static let addSide: CGFloat = 14
    /// The kind line's gap to the first card.
    static let firstCard: CGFloat = 14
    /// Clubhouse's heap: a 132 x 112 box, each face's size and spot in it, a 3 pt ring in the card's colour, the +N a
    /// 52 pt blob at its bottom right.
    static let heap = CGSize(width: 132, height: 112)
    static let heapSpots: [(size: CGFloat, x: CGFloat, y: CGFloat)] = [(64, 30, 26), (46, 0, 4), (46, 78, 0), (44, 4, 64), (44, 84, 54)]
    /// One face alone: Clubhouse's one big face.
    static let heapOne: (size: CGFloat, x: CGFloat, y: CGFloat) = (72, 30, 18)
    static let ring: CGFloat = 3
    static let more: CGFloat = 52
    static let moreSpot = CGPoint(x: 80, y: 58)
    static let moreWords: CGFloat = 15
    /// Members: 44 pt faces, 10 pt over each other, the +36 18 pt after the last.
    static let member: CGFloat = 44
    static let memberOverlap: CGFloat = 10
    static let memberMore: CGFloat = 16
    static let memberMoreGap: CGFloat = 18
    static let members = 6
    /// Calendar: 58 pt tiles with 12 pt corners, 8 pt apart, the weekday 11 pt in red over the day at 22.
    static let tile: CGFloat = 58
    static let tileCorner: CGFloat = 12
    static let tileGap: CGFloat = 8
    static let tileWeekday: CGFloat = 11
    static let tileDay: CGFloat = 22
    static let tiles = 4
    /// "+ Invite": the Join group pill's 54 pt, 26 pt in from its ends, the plus 10 pt from the word.
    static let invitePad: CGFloat = 26
    static let invitePlus: CGFloat = 10
}

/// One card: its label (and an unread chat's dot), what it says, and its faces at the right.
struct GroupCard<Content: View, Side: View>: View {
    let label: String
    var dot = false
    let fill: Color
    @ViewBuilder var content: Content
    @ViewBuilder var side: Side

    private typealias M = GroupCardMetric

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text(label)
                        .font(.sans(M.label))
                        .foregroundStyle(Hue.groupLabel)
                        .lineLimit(1)
                    if dot {
                        Circle().fill(Hue.chatDot)
                            .frame(width: M.dot, height: M.dot)
                            .accessibilityLabel("Unread")
                    }
                }
                .frame(height: M.labelLine)
                .padding(.bottom, M.labelGap)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            side
        }
        .padding(.leading, M.leading)
        .padding(.trailing, M.trailing)
        .padding(.vertical, M.vertical)
        .background(fill, in: RoundedRectangle(cornerRadius: M.corner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: M.corner, style: .continuous))
    }
}

extension GroupCard where Side == EmptyView {
    init(label: String, dot: Bool = false, fill: Color, @ViewBuilder content: () -> Content) {
        self.init(label: label, dot: dot, fill: fill, content: content, side: { EmptyView() })
    }
}

/// A card's title: Font Dubai at 19, on the cards' 1.08 em line (taste, 2026-12-01).
struct GroupCardTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.display(GroupCardMetric.title))
            .foregroundStyle(Hue.ink)
            .lineSpacing(GroupCardMetric.title * 0.08)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Clubhouse's heap of faces, ringed in the card's colour, with the +N blob.
struct FaceHeap: View {
    let faces: [GroupFace]
    var more: Int?
    let ring: Color
    /// What VoiceOver says for the heap ("8 added"); nil hides it.
    var spoken: String? = nil

    private typealias M = GroupCardMetric

    var body: some View {
        let spots = faces.count == 1 && more == nil ? [M.heapOne] : Array(M.heapSpots.prefix(faces.count))
        ZStack(alignment: .topLeading) {
            ForEach(Array(zip(faces.prefix(spots.count), spots)), id: \.0.id) { face, spot in
                Avatar(avatarUrl: face.avatarUrl, size: spot.size - M.ring * 2)
                    .padding(M.ring)
                    .background(ring, in: Circle())
                    .offset(x: spot.x, y: spot.y)
            }
            if let more {
                Text("+\(more)")
                    .font(.sansBold(M.moreWords))
                    .foregroundStyle(Hue.groupMoreWords)
                    .frame(width: M.more - M.ring * 2, height: M.more - M.ring * 2)
                    .background(Hue.groupMore, in: Circle())
                    .padding(M.ring)
                    .background(ring, in: Circle())
                    .offset(x: M.moreSpot.x, y: M.moreSpot.y)
            }
        }
        .frame(width: M.heap.width, height: M.heap.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? "")
        .accessibilityHidden(spoken == nil)
    }
}

/// The Members card's row: 44 pt faces over each other, then +36.
struct MemberFaces: View {
    let faces: [GroupFace]
    var more: Int?
    let ring: Color

    private typealias M = GroupCardMetric

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: -M.memberOverlap) {
                ForEach(faces.prefix(M.members)) { face in
                    Avatar(avatarUrl: face.avatarUrl, size: M.member - M.ring * 2)
                        .padding(M.ring)
                        .background(ring, in: Circle())
                }
            }
            if let more {
                Text("+\(more)")
                    .font(.sansBold(M.memberMore))
                    .foregroundStyle(Hue.groupLabel)
                    .monospacedDigit()
                    .padding(.leading, M.memberMoreGap - M.memberOverlap)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A Calendar card's day: the weekday in red over its number in white, on the date tile's near-black.
struct GroupDateTile: View {
    let day: Date

    private typealias M = GroupCardMetric

    var body: some View {
        let words = GroupCards.tile(day)
        VStack(spacing: 0) {
            Text(words.weekday)
                .font(.glyph(M.tileWeekday, weight: .bold))
                .foregroundStyle(Hue.dateTileMonth)
            Text(words.day)
                .font(.glyph(M.tileDay, weight: .semibold))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
        .frame(width: M.tile, height: M.tile)
        .background(Hue.dateTileMid, in: RoundedRectangle(cornerRadius: M.tileCorner, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Town.format(day, "EEEEMMMMd"))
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
