//
//  FriendsGroups.swift
//  Block Party — the Friends tab's Groups (BP app docs/plans/five-tabs, ticket 02; mock
//  https://claude.ai/artifact/29BVrCrrQ3WeWhS3egMozR): the groups you're in as You's highlights,
//  moved here from You, then Groups to join, each with its next get-together and Join, as
//  Nextdoor's "Groups near you" (BP app references/five-tabs/refs/r2/). Joining one moves it up
//  into your own row. Plus See all: every friend, or every Group.
//

import SwiftUI

/// Your groups' row, then Groups to join.
struct FriendsGroups: View {
    let mine: [TownGroup]
    let open: [TownGroup]
    /// A Join that took: the page holds the row's Joined before moving it up.
    var joined: (TownGroup) -> Void = { _ in }
    /// Start a group, the first row of Groups to join (BP app start-a-group 02); nil with no real account.
    var start: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !mine.isEmpty { GroupCircles(groups: mine) }
            if !mine.isEmpty, !open.isEmpty || start != nil {
                Text("Groups to join")
                    .font(.displaySemi(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .padding(.horizontal, FriendsMetric.side)
                    .padding(.top, FriendsMetric.subTop)
                    .padding(.bottom, FriendsMetric.subBottom)
                    .accessibilityAddTraits(.isHeader)
            }
            if let start {
                StartGroupRow(action: start)
                    .padding(.horizontal, FriendsMetric.side)
                    .frame(height: FriendsMetric.row)
            }
            ForEach(open) { GroupJoinRow(group: $0, joined: joined) }
        }
    }
}

/// The groups you're in, as You's highlights (ticket you-tab 09), in Search's order. A tap opens
/// the Group page.
struct GroupCircles: View {
    let groups: [TownGroup]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: YouMetric.highlightGap) {
                ForEach(groups) { group in
                    NavigationLink(value: group) {
                        YouHighlight(name: group.name) { YouGroupPicture(group: group) }
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel(group.name)
                }
            }
        }
        .contentMargins(.horizontal, FriendsMetric.side, for: .scrollContent)
    }
}

/// One Group to join: its picture (logo on its backdrop, else its starter's photo, else its first photo, the meeting
/// Place's, whose credit shows on the Group page (BP app first-look 04), else Search's group icon), name, when it next
/// meets, and Join, the charcoal of Join group.
/// Once you're in, the pill says Joined in the light face and a tap leaves (the See all page).
struct GroupJoinRow: View {
    let group: TownGroup
    var joined: (TownGroup) -> Void = { _ in }
    /// Under your Profile's Start a group (BP app first-look 07): its square, its face, the card's own sides and gaps.
    var tile = FriendsMetric.groupTile
    var corner = FriendsMetric.groupTileRadius
    var font = Font.sansSemibold(17)
    var side = FriendsMetric.side
    var height: CGFloat? = FriendsMetric.row
    @Environment(RealLifeActions.self) private var actions
    @Environment(GroupsModel.self) private var townGroups
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Joined, on a Group that asks before you leave (`TownGroup.asksToLeave`).
    @State private var leaving = false

    var body: some View {
        let member = actions.member(group)
        HStack(spacing: FriendsMetric.avatarGap) {
            NavigationLink(value: group) {
                HStack(spacing: FriendsMetric.avatarGap) {
                    Hue.fill
                        .overlay { YouGroupPicture(group: group, placePhoto: true) }
                        .frame(width: tile, height: tile)
                        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                    VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
                        Text(group.name)
                            .font(font)
                            .foregroundStyle(Hue.ink)
                        if let line = Self.line(group, members: member.count, now: Date()) {
                            Text(line)
                                .font(.sans(13))
                                .foregroundStyle(Hue.inkSecondary)
                        }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.dim))
            if group.locked(member: member.isMember) {
                askButton
            } else {
            Button(action: toggle) {
                ZStack {
                    Text("Join").opacity(member.isMember ? 0 : 1)
                    Text("Joined").opacity(member.isMember ? 1 : 0)
                }
                .font(.displaySemi(15))
            }
            .buttonStyle(MeetupPillStyle(height: FriendsMetric.joinPill, minWidth: 0, light: member.isMember,
                                         sidePadding: FriendsMetric.joinSide))
            .turnBackShake(failures: actions.memberFailureCount(group.id), shakes: !reduceMotion)
            .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: member.isMember)
            .accessibilityLabel(member.isMember ? "Joined, \(group.name)" : "Join \(group.name)")
            }
        }
        .padding(.horizontal, side)
        .frame(height: height)
        .modifier(LeaveGroupQuestion(group: group, asking: $leaving, leave: flip))
    }

    /// A private Group you aren't in (start-a-group 03): Ask, then Asked in the light face.
    private var askButton: some View {
        let asked = townGroups.isAsked(group)
        return Button {
            Task { await townGroups.toggleAsk(group) }
        } label: {
            ZStack {
                Text("Ask").opacity(asked ? 0 : 1)
                Text("Asked").opacity(asked ? 1 : 0)
            }
            .font(.displaySemi(15))
        }
        .buttonStyle(MeetupPillStyle(height: FriendsMetric.joinPill, minWidth: 0, light: asked,
                                     sidePadding: FriendsMetric.joinSide))
        .turnBackShake(failures: townGroups.askFailures[group.id] ?? 0, shakes: !reduceMotion)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: asked)
        .accessibilityLabel(asked ? "Asked to join \(group.name)" : "Ask to join \(group.name)")
    }

    private func toggle() {
        if actions.member(group).isMember, group.asksToLeave {
            leaving = true
        } else {
            flip()
        }
    }

    private func flip() {
        let joining = !actions.member(group).isMember
        actions.toggleMember(group)
        if joining, actions.member(group).isMember {
            joined(group)
            // The toast asks whether its get-togethers go on your Agenda (rsvp-and-groups 09).
            GroupAgenda.shared.joined(group)
        }
    }

    /// Its next get-together still to come: a timed one before it starts, an untimed one through
    /// its day. `get_groups` can still list one from earlier today.
    static func next(_ group: TownGroup, now: Date) -> TownGroup.Meeting? {
        group.meetings.first { YouCalendar.stillToCome($0, now: now) }
    }

    /// "Sam invited you" while an invite waits (start-a-group 02). Else "Meets tomorrow 6 PM · 12 members": its next get-together in the bell's short words
    /// (`EventWhen.short`), then the members from 3 (Jesse, BP app first-look 04: no "1 member" on a row). nil with neither.
    /// The fewest members a row counts (first-look 04).
    static let countFrom = 3

    /// "Meets tonight 6 PM", "Plays Sat 3 PM": "Tonight 6 PM" reads "tonight 6 PM" after its verb; a weekday or a date
    /// keeps its capital.
    static func said(_ verb: String, _ when: String) -> String {
        let word = ["Today", "Tonight", "Tomorrow"].contains { when.hasPrefix($0) }
        return verb + " " + (word ? when.prefix(1).lowercased() + when.dropFirst() : when)
    }

    static func line(_ group: TownGroup, members: Int, now: Date) -> String? {
        if let who = group.invitedBy, !group.joined { return "\(who) invited you" }
        let meets = next(group, now: now)
            .flatMap { EventWhen.short(date: $0.day, time: $0.time, now: now) }
            .map { said("Meets", $0) }
        let count = members >= Self.countFrom ? "\(members) members" : nil
        // "Private · 12 members": a private Group says so, its meetings being its members' (start-a-group 03).
        let parts = [group.isPrivate ? "Private" : nil, meets, count].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// See all on the Friends tab: every friend A to Z, or every Group, soonest get-together first,
/// each with Join or Joined.
struct FriendsAllPage: View {
    let groups: Bool
    /// Friend requests in place of your friends (friends 11): each with Confirm and Delete, a confirmed one leaving.
    var requests = false
    @Environment(FriendsBook.self) private var book
    @Environment(GroupsModel.self) private var townGroups

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if groups {
                        ForEach(FriendsHomePage.groups(townGroups.all ?? [], member: { _ in false }, now: Date()).open) {
                            GroupJoinRow(group: $0)
                        }
                    } else {
                        ForEach(requests ? book.requests : book.friends) { PersonRow(person: $0, waiting: requests) }
                    }
                }
                .padding(.top, PageMetric.bar + FriendsMetric.resultsTop)
            }
            FriendsTitleBar(title: groups ? "Groups" : requests ? "Friend requests" : "Your friends", titleUnder: true)
                .accessibilitySortPriority(1)
        }
        .toolbar(.hidden, for: .navigationBar)
        // Opened from your profile's friends count, the Friends tab may never have read them.
        .task { if !groups, !book.loaded { await book.refresh() } }
    }
}

// MARK: - The Groups tab

/// Meetup's Group card, measured off `references/friends-tab-redesign/refs/jesse-meetup-groups.png` at 1179 px =
/// 393 pt (BP app friends 16).
nonisolated enum GroupsTabCardMetric {
    static let side: CGFloat = 20
    static let photo: CGFloat = 188
    static let corner: CGFloat = 17
    /// The dark at the photo's foot: clear down to here, then up to `fadeDark` (fade B, Jesse 2026-12-16, friends 19:
    /// Meetup's 33% over a lower third barely showed on a busy photo).
    static let fadeFrom: CGFloat = 0.45
    static let fadeDark: Double = 0.6
    static let labelInset: CGFloat = 12
    static let labelHeight: CGFloat = 24
    static let labelSide: CGFloat = 10
    static let nameTop: CGFloat = 16
    static let lineTop: CGFloat = 4
    static let membersTop: CGFloat = 12
    /// Meetup's members row (friends 17, the friends 16 mock): 20 pt faces, each tucked a third under the one before,
    /// 8 pt to the words.
    static let face: CGFloat = 20
    static let faceTuck: CGFloat = 7
    static let facesGap: CGFloat = 8
    static let gap: CGFloat = 27
    static let listTop: CGFloat = 16
    /// A starred program's school logo at its photo's bottom right, and its games' gap under its card (the mock's
    /// 48 pt and 20 pt, round 5).
    static let programLogo: CGFloat = 48
    static let gamesTop: CGFloat = 20
    /// The label's star.
    static let star: CGFloat = 11
    static let starGap: CGFloat = 4
    /// No match: the mock's words, 40 pt down, 30 pt in.
    static let noneTop: CGFloat = 40
    static let noneSide: CGFloat = 30
}

/// The Groups tab: every Group in town as Meetup's card, yours first, then invited, then soonest get-together. A tap
/// opens its page; Create group floats over the list (`FriendsHomePage`). Typed words in Find Groups! narrow it to the
/// Groups whose name or kind has them, after the starred programs that match (friends 18).
struct GroupCardsList: View {
    let groups: [TownGroup]
    var programs: [StarredProgram] = []
    var words = ""
    @Environment(GroupsModel.self) private var townGroups

    /// What Find Groups! shows for `words`: the starred programs and the Groups that match; all the Groups, and no
    /// programs, with nothing typed.
    static func found(_ words: String, groups: [TownGroup], programs: [StarredProgram])
        -> (programs: [StarredProgram], groups: [TownGroup]) {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return ([], groups) }
        return (programs.filter { $0.matches(words) },
                groups.filter { "\($0.name) \($0.kind ?? "") \($0.kind2 ?? "")".localizedStandardContains(words) })
    }

    var body: some View {
        let m = GroupsTabCardMetric.self
        let found = Self.found(words, groups: groups, programs: programs)
        LazyVStack(spacing: m.gap) {
            if townGroups.all == nil {
                SkeletonBlock(cornerRadius: m.corner).frame(height: m.photo)
                    .padding(.horizontal, m.side)
            } else if found.groups.isEmpty, found.programs.isEmpty,
                      !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(spacing: 4) {
                    Text("No Groups match \u{201C}\(words.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}")
                        .appleFont(17, weight: .semibold)
                        .foregroundStyle(Hue.ink)
                    Text("Try another word, or start one with Create group.")
                        .appleFont(15)
                        .foregroundStyle(Hue.inkSecondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, m.noneSide)
                .padding(.top, m.noneTop - m.listTop)
            }
            if !found.programs.isEmpty {
                TimelineView(.everyMinute) { context in
                    VStack(spacing: m.gap) {
                        ForEach(found.programs) { StarredProgramCard(program: $0, now: context.date) }
                    }
                }
            }
            ForEach(found.groups) { GroupsTabCard(group: $0) }
        }
        .padding(.top, m.listTop)
    }
}

/// One Group as Meetup's card: its photo with the kind in a white label at the top left and a dark fade at the foot,
/// then the name, when it next meets, where, and its members once it has 3.
struct GroupsTabCard: View {
    let group: TownGroup
    @Environment(RealLifeActions.self) private var actions

    var body: some View {
        let members = actions.member(group).count
        NavigationLink(value: group) {
            MeetupCard(label: group.kind, name: group.name, lines: Self.lines(group, now: Date()),
                       members: Self.membersLine(group.faces, count: members), faces: group.faces) {
                GroupsTabCardPicture(group: group)
            } corner: {
                EmptyView()
            }
        }
        // A photo that opens something takes the Picture press (taste.md 2026-12-02).
        .buttonStyle(.press(.picture(corner: 0)))
        .padding(.horizontal, GroupsTabCardMetric.side)
    }

    /// The words beside its faces (friends 17): "Dale, Marlene and 16 others", up to two friends by first name; "12
    /// members" with no friend in it; nil under 3 members (first-look 04).
    static func membersLine(_ faces: [GroupFace], count: Int) -> String? {
        guard count >= GroupJoinRow.countFrom else { return nil }
        let friends = faces.filter { $0.friend == true }.map { GroupPage.firstName($0.displayName) }.filter { !$0.isEmpty }
            .prefix(2)
        guard !friends.isEmpty else { return "\(count) members" }
        let others = count - friends.count
        return "\(friends.joined(separator: ", ")) and \(others) \(others == 1 ? "other" : "others")"
    }

    /// "Meets tomorrow 6 PM", then where: the row's words (`GroupJoinRow.line`) split on their own lines, the members
    /// left for their own line.
    static func lines(_ group: TownGroup, now: Date) -> [String] {
        let when = GroupJoinRow.line(group, members: 0, now: now)
        let place = group.location?.trimmingCharacters(in: .whitespaces)
        return [when, place?.isEmpty == false ? place : nil].compactMap { $0 }
    }
}

/// Meetup's card (friends 16): a photo with a white label at its top left ("★ Basketball" for a starred program) and a
/// dark fade at its foot, something at its bottom right, then the name, its grey lines and its members.
struct MeetupCard<Picture: View, Corner: View>: View {
    let label: String?
    var starred = false
    let name: String
    let lines: [String]
    var members: String? = nil
    /// The faces before `members`, three at most (friends 17).
    var faces: [GroupFace] = []
    @ViewBuilder var picture: Picture
    @ViewBuilder var corner: Corner

    var body: some View {
        let m = GroupsTabCardMetric.self
        VStack(alignment: .leading, spacing: 0) {
            Hue.fill
                // Inside a Picture press it grows in its frame, under the clip (taste.md 2026-12-02).
                .overlay { picture.pictureGrows() }
                .overlay {
                    LinearGradient(stops: [.init(color: .clear, location: m.fadeFrom),
                                           .init(color: Hue.ink.onLightCanvas.opacity(m.fadeDark), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .frame(height: m.photo)
                .clipShape(RoundedRectangle(cornerRadius: m.corner, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if let label, !label.isEmpty {
                        HStack(spacing: m.starGap) {
                            if starred { Image(systemName: "star.fill").font(.glyph(m.star)) }
                            Text(label)
                        }
                        .appleFont(13, weight: .medium)
                        .foregroundStyle(Hue.ink)
                        .padding(.horizontal, m.labelSide)
                        .frame(height: m.labelHeight)
                        .background(Hue.paper, in: Capsule())
                        .padding(m.labelInset)
                    }
                }
                .overlay(alignment: .bottomTrailing) { corner }
            Text(name)
                .appleFont(17, weight: .semibold)
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
                .padding(.top, m.nameTop)
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .appleFont(13)
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
                    .padding(.top, m.lineTop)
            }
            if let members {
                HStack(spacing: m.facesGap) {
                    if !faces.isEmpty {
                        // Each face over the one before, as Meetup and the mock stack them (the Town card's pile
                        // stacks the other way).
                        HStack(spacing: -m.faceTuck) {
                            ForEach(faces.prefix(3)) { face in
                                Avatar(avatarUrl: face.avatarUrl, size: m.face)
                                    .overlay(FaceShape().strokeBorder(Hue.paper, lineWidth: 1.5))
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Text(members)
                        .appleFont(14, weight: .semibold)
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                }
                .padding(.top, m.membersTop)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// The card's photo: a people shot first (the Group's own photo, then its first found one), then its logo on its
/// backdrop, then Search's group icon (`YouGroupPicture`).
private struct GroupsTabCardPicture: View {
    let group: TownGroup
    @State private var failed = false

    var body: some View {
        if let url = group.imageUrl ?? group.photos.first?.url, !failed {
            FeedCardURLPhoto(url: url, onFailure: { failed = true }, loadingFill: Hue.fill)
        } else {
            YouGroupPicture(group: group, logoSide: GroupsTabCardMetric.photo * 0.5)
        }
    }
}
