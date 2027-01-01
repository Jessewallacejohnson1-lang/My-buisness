//
//  FriendsGroups.swift
//  Block Party — a Group to join's row, with its next get-together and Join, as Nextdoor's "Groups near you" (BP app
//  docs/plans/five-tabs, ticket 02; references/five-tabs/refs/r2/): your Profile's Groups to join and See all's rows.
//  See all: every friend, or every Group. And the Friends tab's Groups tab, Meetup's cards (friends 16).
//

import SwiftUI

/// One Group to join: its picture (logo on its backdrop, else its starter's photo, else its first photo, the meeting
/// Place's, whose credit shows on the Group page (BP app first-look 04), else its initials), name, when it next
/// meets, and Join, the charcoal of Join group.
/// Once you're in, the pill says Joined in the light face and a tap leaves (the See all page). A Join that took holds
/// its Joined before the Group moves up into yours (`GroupsModel.joined`).
struct GroupJoinRow: View {
    let group: TownGroup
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
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        let member = actions.member(group)
        HStack(spacing: FriendsMetric.avatarGap) {
            NavigationLink(value: group) {
                HStack(spacing: FriendsMetric.avatarGap) {
                    YouGroupPicture(group: group, side: tile)
                        .frame(width: tile, height: tile)
                        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                    VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
                        Text(group.name)
                            .font(font)
                            .foregroundStyle(glass.words)
                        if let line = Self.line(group, members: member.count, now: Date()) {
                            Text(line)
                                .font(.sans(13))
                                .foregroundStyle(glass.greyWords)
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
            townGroups.joined(group)
            // The toast asks whether its get-togethers go on your Agenda (rsvp-and-groups 09).
            GroupAgenda.shared.joined(group)
        }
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
        let meets = GroupsModel.next(group, now: now)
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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let people = requests ? book.requests : book.friends
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if groups {
                        let all = townGroups.everyGroup(now: Date())
                        PageRead(kept: townGroups.all == nil ? nil : !all.isEmpty, failed: townGroups.failed,
                                 retry: { _ = await townGroups.read(fresh: true) }) {
                            LoadingRows()
                        } content: {
                            ForEach(all) { GroupJoinRow(group: $0) }
                        }
                    } else {
                        // Loading rows, Couldn't load, or "No friends yet" (break-it 21, Jesse 2026-12-23).
                        PageRead(kept: book.loaded ? !people.isEmpty : nil, failed: book.failed, retry: book.refresh,
                                 empty: requests ? nil : PageNote(title: "No friends yet")) {
                            LoadingRows()
                        } content: {
                            ForEach(people) { PersonRow(person: $0, waiting: requests) }
                        }
                    }
                }
                .padding(.top, PageMetric.bar + FriendsMetric.resultsTop)
            }
            .refreshable { if groups { _ = await townGroups.read(fresh: true) } else { await book.refresh() } }
            FriendsTitleBar(title: groups ? "Groups" : requests ? "Friend requests" : "Your friends", titleUnder: true)
                .accessibilitySortPriority(1)
        }
        .toolbar(.hidden, for: .navigationBar)
        // Opened from your profile's friends count, the Friends tab may never have read them.
        .task { if !groups, !book.loaded { await book.refresh() } }
        // The last request confirmed or deleted: the page goes back by itself (break-it 21).
        .onChange(of: book.requests.isEmpty) { _, none in if requests, none, book.loaded { dismiss() } }
    }
}

// MARK: - The Groups tab

/// Meetup's Group card, measured off `references/friends-tab-redesign/refs/jesse-meetup-groups.png` at 1179 px =
/// 393 pt (BP app friends 16).
nonisolated enum GroupsTabCardMetric {
    static let side: CGFloat = 20
    /// A card with no photo of the Group's own: its logo, its initials, a starred program's.
    static let photo: CGFloat = 188
    /// A Group's photo in its own shape, at most this tall (3:4, a phone's photo; Jesse, 2026-12-31, event-photos 39).
    static let tallest: CGFloat = 3.0 / 4.0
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
                if townGroups.failed {
                    PageNote.failed { _ = await townGroups.read(fresh: true) }
                        .fillsPage()
                } else {
                    SkeletonBlock(cornerRadius: m.corner).frame(height: m.photo)
                        .padding(.horizontal, m.side)
                }
            } else if found.groups.isEmpty, found.programs.isEmpty,
                      !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                PageNote(title: PageNoteCopy.noResults(words), line: "Try another word, or start one.")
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
                       members: Self.membersLine(group.faces, count: members), faces: group.faces,
                       fades: YouGroupPicture.draws(group), aspect: Self.aspect(group)) {
                GroupsTabCardPicture(group: group)
            } corner: {
                EmptyView()
            }
        }
        .buttonStyle(.press(Self.press(group)))
        .padding(.horizontal, GroupsTabCardMetric.side)
    }

    /// Its photo's shape, width over height; nil with none. A neighbour's own is the square it was cropped to.
    static func aspect(_ group: TownGroup) -> CGFloat? {
        guard photo(group) != nil else { return nil }
        let sent = group.imageUrl == nil ? group.photos.first?.aspect : nil
        return max(sent.map { CGFloat($0) } ?? 1, GroupsTabCardMetric.tallest)
    }

    /// The photo its card shows; nil when its logo or the group icon stands in.
    static func photo(_ group: TownGroup) -> URL? { group.imageUrl ?? group.photos.first?.url }

    /// A photo that opens something takes the Picture press, a card with none keeps the squish (taste.md 2026-12-02).
    static func press(_ group: TownGroup) -> Press { photo(group) == nil ? .squish : .pictureInside }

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
    /// The dark at the photo's foot: none under an initials circle (BP app town-feed 107).
    var fades = true
    /// The picture's shape, width over height; nil is the strip every card had.
    var aspect: CGFloat? = nil
    @ViewBuilder var picture: Picture
    @ViewBuilder var corner: Corner

    var body: some View {
        let m = GroupsTabCardMetric.self
        VStack(alignment: .leading, spacing: 0) {
            room
                // Inside a Picture press it grows in its frame, under the clip (taste.md 2026-12-02).
                .overlay { picture.pictureGrows() }
                .overlay {
                    if fades {
                        LinearGradient(stops: [.init(color: .clear, location: m.fadeFrom),
                                               .init(color: Hue.ink.onLightCanvas.opacity(m.fadeDark), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: m.corner, style: .continuous))
                .pictureSpot(corner: m.corner)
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

    @ViewBuilder private var room: some View {
        if let aspect {
            Hue.fill.aspectRatio(aspect, contentMode: .fit)
        } else {
            Hue.fill.frame(height: GroupsTabCardMetric.photo)
        }
    }
}

/// The card's photo, whole: a people shot first (the Group's own photo, then its first found one), then its logo on its
/// backdrop, then its initials circle on the card's grey (`YouGroupPicture`).
private struct GroupsTabCardPicture: View {
    let group: TownGroup

    var body: some View {
        PhotoOr(GroupsTabCard.photo(group), loadingFill: Hue.fill, whole: 0) {
            YouGroupPicture(group: group, side: GroupsTabCardMetric.photo * 0.5, logoSide: GroupsTabCardMetric.photo * 0.5)
        }
    }
}
