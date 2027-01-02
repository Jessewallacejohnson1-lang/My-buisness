//
//  SearchWaiting.swift
//  Block Party — what waits for you, right under Search's field and over the map, one thing at a time (BP app backlog
//  148; Jesse, 2026-12-28: "at the very top of the page right underneath the search button"): a friend request, a new
//  notification, a friend who is going to an Event, or suggested friends. The tiles under the map give it its room
//  (`SearchTiles`), and take it back when nothing waits. The X on the last two puts them away until tomorrow.
//
//  Reference: Instagram's small round faces and its Suggested for you row (BP app `references/search-full-page/`); the
//  mock Jesse said yes to, round 4 (2026-12-28, https://claude.ai/artifact/54jX6wQ9t6UJ7B1XQX2SgV).
//

import SwiftUI

/// The one thing that waits.
enum SearchWaiting: Identifiable {
    case requests([Neighbor])
    case notice(BellRow)
    case going(DailyEvent)
    case suggested([Neighbor])

    /// Its place in the line, first to last (Jesse's yes, 2026-12-28).
    var rank: Int {
        switch self {
        case .requests: 0
        case .notice: 1
        case .going: 2
        case .suggested: 3
        }
    }

    /// The same while its people change (a request answered, a suggestion asked), so only a new thing pops in.
    var id: String {
        switch self {
        case .requests: "requests"
        case .notice(let row): row.id
        case .going(let event): "going:\(event.id)"
        case .suggested: "suggested"
        }
    }

    /// The first thing that waits; nil, and the tiles have the page. `below`: the X put away this rank and all after it.
    static func next(requests: [Neighbor], notice: BellRow?, going: [DailyEvent], suggested: [Neighbor],
                     below: Int = .max) -> SearchWaiting? {
        // The soonest with a picture of its own, not its place's cover: the card is one.
        let event = going.first { $0.squarePhoto != nil } ?? going.first
        let line: [SearchWaiting?] = [requests.isEmpty ? nil : .requests(requests), notice.map(Self.notice),
                                      event.map(Self.going), suggested.isEmpty ? nil : .suggested(suggested)]
        return line.compactMap { $0 }.first { $0.rank < below }
    }

    // MARK: The X

    /// What the X keeps on the phone: whose, the Town's day and the rank. What comes later in the line goes with it, so
    /// the X never brings another thing up in its place; what comes first still shows.
    func putAway(by account: String?, now: Date) -> String {
        "\(account ?? "") \(Town.day(now)) \(rank)"
    }

    /// The rank `kept` still puts away; none for another account or from the next day on.
    static func below(_ kept: String, account: String?, now: Date) -> Int {
        let today = "\(account ?? "") \(Town.day(now)) "
        guard kept.hasPrefix(today) else { return .max }
        return Int(kept.dropFirst(today.count)) ?? .max
    }
}

/// The mock's sizes (402 pt screen, 1 CSS px = 1 pt).
private nonisolated enum Metric {
    static let face: CGFloat = 52
    static let row: CGFloat = 52
    static let chevron: CGFloat = 15
    // Suggested for you: five faces across, the sixth cut by the screen's edge.
    static let suggestedFace: CGFloat = 60
    static let suggestedSlot: CGFloat = 66
    static let suggestedGap: CGFloat = 8
    static let suggestedSide: CGFloat = 13
    static let suggestedTop: CGFloat = 8
    static let suggestedName: CGFloat = 4
    static let badge: CGFloat = 22
    // A friend going: the Event's photo, and the same photo carried on behind the words, blurred under light glass.
    static let card: CGFloat = 123
    static let photo: CGFloat = 138
    static let wordsSide: CGFloat = 14
    static let wordsTop: CGFloat = 13
    static let wordsFoot: CGFloat = 12
    static let friend: CGFloat = 26
    static let friendTuck: CGFloat = 8
    static let friendGap: CGFloat = 7
    static let friendsShown = 2
    static let titleFoot: CGFloat = 3
    /// The line of faces ends short of the X.
    static let xRoom: CGFloat = 22
    static let grey: Double = 0.72
    static let blur: CGFloat = 12
    static let saturation: Double = 1.7
    /// CSS's `brightness(1.5)`: half as much contrast again round the middle, and what that takes off put back.
    static let light: Double = 1.5
    static let glassEdge: Double = 0.5
    static let glassMiddle: Double = 0.62
    static let glassRim: Double = 0.9
    static let edge: Double = 0.12
    /// How far the blurred photo runs past the glass, so its own soft edge never shows.
    static let over: CGFloat = 40
    // Arriving.
    static let from: CGFloat = 0.94
}

struct SearchWaitingRow: View {
    let waiting: SearchWaiting
    let now: Date
    /// The X.
    let putAway: () -> Void

    var body: some View {
        switch waiting {
        case .requests(let people): RequestsWait(people: people)
        case .notice(let row): NoticeWaits(row: row, now: now)
        case .going(let event): GoingCard(event: event, now: now, putAway: putAway)
        case .suggested(let people): Suggested(people: people, putAway: putAway)
        }
    }

    /// It grows in from 94% while the tiles shrink, and back out as they grow.
    static func transition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .scale(scale: Metric.from).combined(with: .opacity)
    }
}

/// The X: "until tomorrow", so VoiceOver says so.
private struct PutAway: View {
    let ink: Color
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            Image(systemName: "xmark")
                .font(.glyph(FriendsMetric.x, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: FriendsMetric.xTarget, height: FriendsMetric.xTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Hide until tomorrow")
    }
}

/// One person asking: their face, name and Confirm and Delete. Several: the Friends page's line, to the list of them.
private struct RequestsWait: View {
    let people: [Neighbor]

    var body: some View {
        if people.count == 1, let person = people.first {
            HStack(spacing: FriendsMetric.avatarGap) {
                NavigationLink(value: person) { Avatar(avatarUrl: person.avatarUrl, size: Metric.face, outlined: true) }
                    .buttonStyle(.press(.dim))
                    .accessibilityHidden(true)
                NavigationLink(value: person) { NameAndMutual(person: person, nameFont: .sansSemibold(16), grows: true) }
                    .buttonStyle(.press(.dim))
                RelationButtons(person: person).fixedSize()
            }
            .padding(.horizontal, SearchMetric.side)
            .frame(minHeight: Metric.row)
        } else {
            RequestsLine(people: people, words: "\(people.count) friend requests", route: FriendsRoute.requests)
                // Its own side padding makes up the rest.
                .padding(.horizontal, SearchMetric.side - FriendsCardMetric.friendPad)
        }
    }
}

/// The newest thing the bell's dot is on for, as the bell's page words it. It opens that page, which clears it.
private struct NoticeWaits: View {
    let row: BellRow
    let now: Date
    @Environment(TownFeed.self) private var townFeed
    @Environment(Opener.self) private var opener

    var body: some View {
        Button { opener.open(.notifications) } label: {
            HStack(spacing: FriendsMetric.avatarGap) {
                BellFace(row: row, now: now, town: townFeed.events, side: Metric.face)
                row.line(now: now, town: townFeed.events, grey: Hue.inkSecondary)
                    .font(.sans(15))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                NewDot(size: FriendsMetric.newDot)
                Image(systemName: "chevron.right")
                    .font(.glyph(Metric.chevron, weight: .semibold))
                    .foregroundStyle(Hue.rowGlyph)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SearchMetric.side)
            .frame(minHeight: Metric.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .accessibilityHint("Opens Notifications")
    }
}

/// Suggested for you, bare on the page: Instagram's small round faces, each with its black plus. One press sends the
/// friend request and the plus turns to a check, as on the Friends tab's faces row; a press on a check opens their page.
private struct Suggested: View {
    let people: [Neighbor]
    let putAway: () -> Void
    @Environment(FriendsBook.self) private var book
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Metric.suggestedTop) {
            Text("Suggested for you")
                .font(.displaySemi(17))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    // Its 44 pt reach past the line without making it taller.
                    PutAway(ink: Hue.inkSecondary, action: putAway)
                        .frame(height: 0)
                        .padding(.trailing, -SearchMetric.side)
                }
                .padding(.horizontal, SearchMetric.side)
                .zIndex(1)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Metric.suggestedGap) {
                    ForEach(people) { face($0) }
                }
            }
            .contentMargins(.horizontal, Metric.suggestedSide, for: .scrollContent)
            // The badge's ring and a press aren't cut at the row's edge.
            .scrollClipDisabled()
        }
    }

    @ViewBuilder private func face(_ person: Neighbor) -> some View {
        let asked = book.relation(person) != .stranger
        let label = VStack(spacing: Metric.suggestedName) {
            Avatar(avatarUrl: person.avatarUrl, size: Metric.suggestedFace, outlined: true)
                .overlay(alignment: .bottomTrailing) { FaceBadge(symbol: asked ? "checkmark" : "plus", side: Metric.badge) }
            Text(person.firstName)
                .font(.sans(12))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
        }
        .frame(width: Metric.suggestedSlot)
        .contentShape(Rectangle())
        Group {
            if asked {
                NavigationLink(value: person) { label }
                    .accessibilityLabel("\(person.displayName), request sent")
            } else {
                Button { book.act(.add, person) } label: { label }
                    .accessibilityLabel("Add \(person.displayName) as a friend")
            }
        }
        .buttonStyle(.press(.squish))
        .turnBackShake(failures: book.failures[person.id] ?? 0, shakes: !reduceMotion)
    }
}

/// "**Sam Rivera** is going", with the Event's photo: sharp at the left, and carried on behind the words at the right,
/// blurred under light glass (Jesse, 2026-12-28: "the same layout just the box on the side feels transparent"). Drawn,
/// not Apple's glass, which goes dark over a dark photo (`TownGlass`). A tap opens the Event.
private struct GoingCard: View {
    let event: DailyEvent
    let now: Date
    let putAway: () -> Void
    @Environment(FriendsBook.self) private var book

    private var friends: [FeedFriend] { event.item.friendsGoing }

    /// One friend by their whole name when it's known which they are (the card has first names only); more as every
    /// card says them.
    private var names: String {
        if friends.count == 1, let friend = FriendsGoingMatch.friends(friends, in: book.friends).first { return friend.displayName }
        return RSVPWords.friendsLine(friends.map(\.name), bar: true) ?? ""
    }

    private var place: String { event.item.location ?? event.item.hostName }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        let verb = friends.count == 1 ? "is going" : "are going"
        let when = FriendsChatWords.when(event, now: now)
        NavigationLink(value: event.item) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Metric.friendGap) {
                    HStack(spacing: -Metric.friendTuck) {
                        ForEach(Array(friends.prefix(Metric.friendsShown).enumerated()), id: \.offset) { _, friend in
                            Avatar(friend.photo, size: Metric.friend)
                        }
                    }
                    Text("\(Text(names).fontWeight(.semibold)) \(verb)")
                        // "Sam and 2 friends are going" takes the second line its face leaves room for.
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
                .padding(.trailing, Metric.xRoom)
                Spacer(minLength: 0)
                Text(event.item.title)
                    .font(.display(20))
                    .lineLimit(2)
                    .minimumScaleFactor(0.9)
                    .padding(.bottom, Metric.titleFoot)
                Group {
                    Text(when)
                    Text(place)
                }
                .lineLimit(1)
                .opacity(Metric.grey)
            }
            .appleFont(14)
            .foregroundStyle(Hue.ink)
            .multilineTextAlignment(.leading)
            .padding(.leading, Metric.photo + Metric.wordsSide)
            .padding(.trailing, Metric.wordsSide)
            .padding(.top, Metric.wordsTop)
            .padding(.bottom, Metric.wordsFoot)
            .frame(maxWidth: .infinity, minHeight: Metric.card, alignment: .leading)
            .background { picture }
            .clipShape(shape)
            .overlay { shape.strokeBorder(Hue.ink.opacity(Metric.edge), lineWidth: FriendsMetric.hairline) }
            .contentShape(shape)
        }
        // Its place's logo, with no photo, squishes (framed-card 04).
        .buttonStyle(.press(event.squarePhoto == nil ? .squish : .picture(corner: Radius.card)))
        // One height for its words, whatever room the page has: the tiles take the rest.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(names) \(verb), \(event.item.title), \(when), \(place)")
        .accessibilityAddTraits(.isButton)
        .overlay(alignment: .topTrailing) { PutAway(ink: Hue.ink.opacity(Metric.grey), action: putAway) }
        .padding(.horizontal, SearchMetric.side)
        // A light card in dark mode too: its ink lies on light glass.
        .environment(\.colorScheme, .light)
    }

    /// The photo at the left, and the same one behind the glass at the right.
    private var picture: some View {
        HStack(spacing: 0) {
            Color.clear
                .overlay { photo(whole: 0).pictureGrows() }
                .frame(width: Metric.photo)
                .clipped()
            Color.clear
                .overlay {
                    photo(whole: nil)
                        .blur(radius: Metric.blur, opaque: true)
                        .saturation(Metric.saturation)
                        .contrast(Metric.light)
                        .brightness((Metric.light - 1) / 2)
                        .padding(-Metric.over)
                }
                .overlay {
                    LinearGradient(colors: [Metric.glassEdge, Metric.glassMiddle, Metric.glassEdge].map(Hue.glassInk.opacity),
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                .overlay {
                    // Its left edge runs under the photo: no line between the two.
                    UnevenRoundedRectangle(bottomTrailingRadius: Radius.card, topTrailingRadius: Radius.card, style: .continuous)
                        .strokeBorder(Hue.glassInk.opacity(Metric.glassRim), lineWidth: GlassMetric.rim)
                        .padding(.leading, -2 * GlassMetric.rim)
                }
                .clipped()
        }
        .accessibilityHidden(true)
    }

    /// The Event's own, never its place's cover (Jesse, 2027-01-01, town-feed 111), whole at the left (BP app event-photos
    /// 39) and filling the glass; with none, the place's logo on the light fill, else what its small card shows.
    private func photo(whole: CGFloat?) -> some View {
        PhotoOr(event.squarePhoto, loadingFill: Hue.chatFill, whole: whole) {
            Hue.chatFill.overlay {
                if let logo = event.item.image.logo {
                    CastLogo(logo: logo, side: Metric.card / 2)
                } else {
                    SmallCardPicture(photo: nil, logo: event.item.squareLogo, name: event.item.squareFace(on: nil).name,
                                     size: Metric.card / 2)
                }
            }
        }
    }
}
