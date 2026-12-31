//
//  FollowingPage.swift
//  Block Party — Profile's Following list and an Event page's host line (BP app docs/plans/follows,
//  ticket 02).
//
//  Following: everyone and everything you follow, A to Z, each with its Following button, as
//  Instagram's list (60 pt pictures, 76 pt rows, its 104 x 32 pt button). One tap unfollows; the
//  row stays, as Follow, until you leave, so a slip is one tap to undo (Jesse's pick at Check-in
//  1). Pushed from Settings' Following row, under Blocked's top. Groups aren't listed:
//  the You tab's Groups row holds them. A row opens what it follows, as Instagram's list does
//  (ticket 05): a person's page, a Place's business page as Search opens it, a team's page, the
//  City's or Joetown's page, a board's meetings (follows 04), through the shell's host opener, as an
//  Event page's host row opens (codebase-health-3 06); a Place Search can't open doesn't open here either.
//
//  The host line: Eventbrite's "Organized by", under where an Event is: the Place or person who
//  hosts it, "Host · 128 followers", and Follow. Its picture and name open the host's own page, as an
//  Instagram name opens its profile (follows 08): a person's, a page's, a board's meetings, a team's,
//  or a Place's (`HostOpener`, the shell's).
//

import SwiftUI

struct FollowingPage: View {
    @Environment(RealLifeActions.self) private var actions
    @Environment(SearchModel.self) private var places
    @Environment(\.dismiss) private var dismiss
    /// What a row opens: the shell's host opener, the same one an Event page's host row uses (codebase-health-3 06,
    /// deep-modules 10). The page is only ever on the shell's stack, so it is always there.
    @Environment(\.hostOpener) private var opener
    @State private var rows: [FollowRow]?
    @State private var failed = false

    var body: some View {
        list
            // Search's places, for a Place's page, read here when Search hasn't been opened yet.
            .task { if !places.placesLoaded { await places.load() } }
    }

    private var list: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 0) {
                PageRead(kept: rows.map { !$0.isEmpty }, failed: failed, retry: load,
                         empty: PageNote(title: "You're not following anyone yet")) {
                    LoadingRows()
                } content: {
                    ForEach(rows ?? []) { row in
                        FollowingRow(row: row, opens: opener?.opens(row) == true) { opener?.open(row) }
                    }
                }
            }
            .padding(.top, FriendsMetric.resultsTop)
        }
        .refreshable { await load() }
        // `following-row`
        .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Following") { dismiss() } }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
    }

    private func load() async {
        do {
            let read = try await Self.read()
            actions.read(following: read.map(\.target))
            rows = read
            failed = false
        } catch {
            failed = rows == nil
        }
    }

    /// `my_follows`.
    private static func read() async throws -> [FollowRow] {
        try await CommunityAPI(.app).myFollows()
    }

    #if DEBUG
    /// `-town-samples`' answer to `my_follows` (`SampleAnswers`): two friends, a team, a Place, the City's page and a board.
    static var sampleRows: [[String: Any]] {
        let row = { (type: String, id: String, name: String, kind: String?, picture: String?, pictureKind: String?) -> [String: Any] in
            ["target_type": type, "target_id": id, "name": name, "kind": kind ?? NSNull(), "picture": picture ?? NSNull(),
             "picture_kind": pictureKind ?? NSNull()]
        }
        return Neighbor.samples.filter { $0.relation == .friends }.prefix(2).map {
            row("profile", $0.id, $0.displayName, nil, $0.avatarUrl, "photo")
        } + [row("team", "d2d14f41-35bc-4b0c-bc03-680f28de7674", "Cathedral", "team",
                 "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/cathedral/logo-160e29d911.png", "logo"),
             // Krewe's real place id, so its row opens the page Search reads for it.
             row("place", "02280501-5d7d-4c2b-8a6b-2ec671ce9c7c", "Krewe", "cajun_restaurant", nil, nil),
             row("page", "sample-city", Town.cityPage, "City government", nil, nil),
             row("board", "sample-board-1", "City Council", nil, nil, nil)]
    }
    #endif
}

/// One Following row: its picture and name open what it follows, pressed with the Friends rows'
/// grey; its Following button keeps its own tap. The row's press is a button behind it all, so the
/// row draws one Following button and its picture and words let the finger through to it.
private struct FollowingRow: View {
    let row: FollowRow
    /// A person, a team, the Town's pages and boards, or a Place Search can open (`HostOpener.opens`). Anything else
    /// (an activity) has no page here.
    let opens: Bool
    let open: () -> Void

    var body: some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            Group {
                FollowPicture(row: row, size: FriendsMetric.neighborFace)
                VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
                    Text(row.name)
                        .font(.sansSemibold(17))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                    if let what = FollowPicture.what(row) {
                        Text(what)
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                // VoiceOver presses the row here; the button behind is for fingers.
                .accessibilityAddTraits(opens ? .isButton : [])
                .accessibilityAction { if opens { open() } }
            }
            .allowsHitTesting(false)
            FollowButton(target: row.target, name: row.name, size: .row, minWidth: FollowMetric.listWidth)
        }
        .padding(.horizontal, FriendsMetric.side)
        .frame(height: FriendsMetric.row)
        .background {
            if opens {
                Button { open() } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.press(.row))
                    .accessibilityHidden(true)
            }
        }
    }
}

/// A person's page from their Following row or a host row, which know only who they are: it opens at
/// once on their photo and name, and its pill waits for `get_neighbor` to say where you stand, so a
/// friend never flashes Add friend. A failed read shows the pill as the Friends book has it; nobody
/// found (they blocked you since) shows none.
struct FollowedNeighborPage: View {
    let row: FollowRow
    @Environment(FriendsBook.self) private var book
    @State private var read: Neighbor?
    @State private var settled = false

    var body: some View {
        NeighborPage(neighbor: read ?? standIn, settled: settled)
            .task {
                do {
                    read = try await Neighbor.read(row.targetId)
                    settled = read != nil
                } catch {
                    settled = true
                }
            }
    }

    private var standIn: Neighbor {
        Neighbor(userId: row.targetId, displayName: row.name, avatarUrl: row.picture, since: nil,
                 relation: book.friends.first { $0.id == row.targetId }?.relation ?? .stranger, mutualFriends: 0)
    }
}

/// A Place's or person's round picture: a person's photo (Instagram's blank picture without one), a
/// Place's photo (its initials circle without one), or its logo on white, sized as a host's mark. The Town's own page
/// draws the app's Town logo (follows 04). With `corner`, a rounded square instead (an Event's host card).
struct FollowPicture: View {
    let row: FollowRow
    let size: CGFloat
    var corner: CGFloat? = nil

    var body: some View {
        let url = row.picture.flatMap(URL.init)
        // Round is a square with half its side for corners.
        let shape = RoundedRectangle(cornerRadius: corner ?? size / 2, style: corner == nil ? .circular : .continuous)
        if row.pictureKind == FollowRow.townKind {
            Image(Town.logo)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else if row.pictureKind == "logo" {
            // As a Town card's host mark: the file's empty border cut, a round badge filling the circle; its initials
            // circle, or a team's letter, when it can't load.
            let inside = size - 2 * HostMarkDisc.ring
            (row.targetType.isTeam
                ? LogoDisc(logo: url, initial: row.name.initial, logoSide: inside, letter: .sansSemibold(size * 0.4), fits: true)
                : LogoDisc(logo: url, name: row.name, size: size, logoSide: inside, fits: true))
                .frame(width: size, height: size)
                .background(Hue.surface)
                .clipShape(shape)
                .overlay(shape.strokeBorder(Hue.hairline, lineWidth: FriendsMetric.hairline))
                .accessibilityHidden(true)
        } else {
            face(url, shape)
        }
    }

    /// A photo, else with none the blank person, the initials circle or a team's letter.
    @ViewBuilder private func face(_ url: URL?, _ shape: RoundedRectangle) -> some View {
        if corner != nil, url == nil, row.targetType.isTeam {
            // On the host card's grey, a team's letter sits on white, as a logo does: on the grey it
            // had no edge.
            shape
                .fill(Hue.surface)
                .overlay {
                    Text(row.name.first.map { String($0).uppercased() } ?? "")
                        .font(.sansSemibold(size * 0.4))
                        .foregroundStyle(Hue.ink)
                }
                .frame(width: size, height: size)
                .overlay(shape.strokeBorder(Hue.hairline, lineWidth: FriendsMetric.hairline))
                .accessibilityHidden(true)
        } else {
            Avatar(url, size: size, blank: row.targetType == .profile ? .figure
                   : row.targetType.isTeam ? .initial(row.name, font: size * 0.4) : .initials(row.name),
                   corner: corner)
        }
    }

    /// What it is, under its name: "Neighbor", or a Place's kind ("Cajun").
    static func what(_ row: FollowRow) -> String? {
        switch row.targetType {
        case .profile: "Neighbor"
        case .team: "Team"
        // "City government"; a board, its City's name.
        case .page, .board: row.kind
        default: row.kind.flatMap(SearchModel.label)
        }
    }
}

/// A person's page pushed from a host row (follows 08).
struct FollowedPersonRoute: Hashable {
    let row: FollowRow
}

/// What a host row opens (follows 08), set by the shell's stack: nil anywhere it can't push, where a
/// host opens nothing of its own.
@MainActor
struct HostOpener {
    /// Whether `open` takes this host anywhere: a Place only when Search can open it.
    let opens: (FollowRow) -> Bool
    /// Pushes its page.
    let open: (FollowRow) -> Void
    /// A Group from Search's read, by id, or by its name as the Town feed names it (added-pill 04).
    let group: (String) -> TownGroup?
    /// Pushes onto the shell's stack: a Group, a game's school, or the Event's own page, where a
    /// card's host goes when it has no page of its own.
    let push: (any Hashable) -> Void
}

extension HostOpener {
    /// A second tap inside this many seconds is the same tap.
    static let again: TimeInterval = 0.6

    /// A Group page inside a sheet: it pushes onto the sheet's own stack. The shell's sits beneath the sheet, where a
    /// push shows nothing; its hosts' pages are there, so none opens from here.
    static func inSheet(push: @escaping (any Hashable) -> Void) -> HostOpener {
        HostOpener(opens: { _ in false }, open: { _ in }, group: { _ in nil }, push: push)
    }

    /// A link in a post's words or a comment's (BP app break-it 27): a friend's page, a place's page, or the #tag's own
    /// page. False when nothing opened (a Place Search can't open).
    func openWords(_ target: PostWords.Target) -> Bool {
        switch target {
        case .name(let name):
            let row = FollowRow(targetType: name.kind == .place ? .place : .profile, targetId: name.id, name: name.name,
                                kind: nil, picture: nil, pictureKind: nil)
            guard opens(row) else { return false }
            open(row)
        case .tag(let word):
            push(TagRoute(tag: word))
        }
        return true
    }

    /// The host a card carries (codebase-health-3 10), opened at once with no read: true when its page opened, false when
    /// it has none and the Event's opened instead.
    func openCarried(_ item: FeedCardItem) -> Bool {
        if let host = item.host, opens(host) {
            open(host)
            return true
        }
        push(item)
        return false
    }

    /// The page of what you follow, by the name the Town feed gives it (BP app added-pill 04; Jesse, 2026-12-01: "open
    /// ROCORI's page"): your own follow of that name, opening as its Following row does; else `page`, the one kept on
    /// the bell's item when its Events were found, or with none kept the one `cards` show (`HelloItem.Added.page`):
    /// your side's school in a game (a starred activity, which the Following list doesn't hold), or the Group putting
    /// one on. Never another school's or Place's page: an away game read from the other school's calendar has that
    /// school as its host. nil: none known. The bell's "added" row asks here (`bellRow`); the pill's tap on a final
    /// gone from the Town feed opens the final's own school page instead (added-pill 03).
    func followed(_ name: String, in cards: [FeedCardItem], page: HelloItem.Added.Page? = nil,
                  follows: [FollowRow]?) -> (() -> Void)? {
        if let row = follows?.first(where: { $0.name == name }), opens(row) { return { open(row) } }
        switch page ?? HelloItem.Added.page(of: name, in: cards) {
        case .school(let id, let school, let logo)?:
            let team = Game.Team(followed: FollowRow(targetType: .team, targetId: id, name: school, kind: nil,
                                                     picture: logo?.absoluteString, pictureKind: nil))
            return { push(team) }
        case .group(let id)?:
            guard let club = group(id) else { return nil }
            return { push(club) }
        case nil:
            return nil
        }
    }
}

extension EnvironmentValues {
    @Entry var hostOpener: HostOpener? = nil
}

/// An Event page's host: a plain row under the big buttons (inside-cards 09 and 17; Jesse, 2026-11-06: "follow
/// button needs to be simplified"), the host's logo in a white circle, its name, "Host" or its kind, and
/// Instagram's Follow (70 x 32, 8 pt corners) on the page's colour; on a game's page still Meetup's grey card
/// under the day and place (event-page-formats 06; ticket 21). Its card says who hosts it (codebase-health-3 10), so the
/// row is there when the page opens. Nothing for an Event with no host to follow. The row opens the host's page,
/// sinking or shading under the finger; Follow keeps its own tap. A host with no page: the row stays still.
/// Under it, the local teams that play (`EventTeams.swift`, team-pages 15): on a game's page in the same grey card, which
/// they have to themselves when the game has no Host.
struct EventHostRow: View {
    let item: FeedCardItem
    /// Paper above it once it shows; none while it doesn't.
    var top: CGFloat = 0
    /// The plain row on an Event page's colour, white words; `sun`, Luma's Host row on the no-photo page (inside-cards 39).
    var plain = false
    var sun = false
    @Environment(RealLifeActions.self) private var actions

    /// The approved mock's card (Meetup's): 16 pt inside, a 52 pt picture with 14 pt corners (a
    /// person's stays round, picked), 14 pt to the words.
    static let picture: CGFloat = 52
    static let pictureCorner: CGFloat = 14
    static let inset: CGFloat = 16
    static let gap: CGFloat = 14

    var body: some View {
        let hosts = Self.carried(item)
        let teams = EventTeam.rows(item)
        if !hosts.isEmpty || !teams.isEmpty {
            Group {
                if plain || teams.isEmpty {
                    VStack(alignment: .leading, spacing: sun && !hosts.isEmpty ? Self.sunTeamsGap : 0) {
                        lines(hosts, spacing: plain ? (sun ? EventLook.lumaHostRowGap : 0) : Self.gap)
                        teamLines(teams, look: sun ? .sun : .plain, first: hosts.isEmpty)
                    }
                } else {
                    // One card for the Host and the teams; its corners cut a pressed row's shade.
                    let card = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    VStack(alignment: .leading, spacing: 0) {
                        lines(hosts, spacing: 0, shared: true)
                        teamLines(teams, look: .card, first: hosts.isEmpty)
                    }
                    .padding(.top, hosts.isEmpty ? SchoolMetric.cardPad : 0)
                    .padding(.bottom, SchoolMetric.cardPad)
                    .background(Hue.fill, in: card)
                    .clipShape(card)
                }
            }
            .padding(.top, top)
            .task(id: item.id) {
                for host in hosts { await actions.refreshFollow(host.target) }
            }
        }
    }

    /// Luma's Host row to the first team's (the mock).
    static let sunTeamsGap: CGFloat = 8

    private func lines(_ hosts: [FollowRow], spacing: CGFloat, shared: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(hosts.enumerated()), id: \.element.id) { n, host in
                EventHostLine(host: host, plain: plain, sun: sun, shared: shared, first: n == 0,
                              cover: item.coverOnly ? item.image.url : nil, eventID: item.id)
            }
        }
    }

    @ViewBuilder private func teamLines(_ teams: [EventTeam], look: EventTeamLine.Look, first: Bool) -> some View {
        if !teams.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(teams.enumerated()), id: \.element.id) { n, team in
                    EventTeamLine(team: team, sport: item.game?.sport, look: look, first: first && n == 0)
                }
            }
        }
    }

    /// Its host, then each business it was made with, as its card carries them (codebase-health-3 10 and 22): each
    /// once. A Group's Event names none: its page is the Group's.
    static func carried(_ item: FeedCardItem) -> [FollowRow] {
        guard item.groupID == nil else { return [] }
        var seen = Set<String>()
        return ([item.host ?? sampleHost(item)].compactMap { $0 } + item.collabs.map(\.row))
            .filter { seen.insert($0.id).inserted }
    }

    /// A DEBUG sample card carries no host (until codebase-health-3 24 makes samples server answers): its place, by the
    /// card's own words; `-town-collab`'s is a business with its logo. Live, none.
    private static func sampleHost(_ item: FeedCardItem) -> FollowRow? {
        guard Supabase.app.mode != .live, let place = item.whereLine else { return nil }
        let logo = item.collabs.isEmpty ? nil : item.hostPicture
        return FollowRow(targetType: .place, targetId: "sample-\(item.id)", name: logo == nil ? place : item.hostName,
                         kind: "restaurant", picture: logo?.url.absoluteString, pictureKind: logo?.kind.rawValue)
    }

    /// The round picture shows the host's photo: a person's always, any other's unless it is the `cover` the page left
    /// out (an Event whose picture is only its place's cover, town-feed 72), so the cover can't come back in the row.
    /// A co-host's own photo still shows. Otherwise its logo or its first letter.
    static func showsPhoto(_ host: FollowRow, cover: URL?) -> Bool {
        host.targetType == .profile || (host.picture != nil && host.picture != cover?.absoluteString)
    }

    /// "Host", or a page's or board's own kind: "City government", "City of St. Joseph".
    static func hostWord(_ host: FollowRow) -> String {
        [.page, .board].contains(host.targetType) ? host.kind ?? "Host" : "Host"
    }
}

/// One host on an Event page: Meetup's grey card on a game's page, else the plain row. The row opens the host's page,
/// sinking or shading under the finger; Follow keeps its own tap. A host with no page: the row stays still. Each of
/// an Event's hosts (town-feed 58) is its own row, so each presses alone.
private struct EventHostLine: View {
    let host: FollowRow
    var plain = false
    var sun = false
    /// In one grey card with the teams that play (team-pages 15), which draws the card: the row shades, never sinks.
    var shared = false
    /// The first row carries the hairline over the hosts; the rows after it sit under it with none.
    var first = true
    /// The place's cover, when it is the Event's only picture (`FeedCardItem.coverOnly`), which the page leaves out.
    var cover: URL? = nil
    /// Its Event, whose host tap goes up with the Town feed's views (feed-learns 02).
    var eventID: String? = nil
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.feedViews) private var taps
    @Environment(\.hostOpener) private var opener
    /// The last open, so a quick second tap doesn't push the page twice.
    @State private var openedAt = Date.distantPast
    /// The button under the card is down.
    @State private var pressed = false

    var body: some View {
        let opens = opener?.opens(host) == true
        Group {
            if plain { row(host, opens: opens) } else { card(host, opens: opens) }
        }
        // A small picture, so no Picture press (Jesse, 2026-12-29): the card squishes, the row on its dark page shades,
        // and so does one row of a shared card.
        .press(plain ? .softRow(white: true) : shared ? .softRow(white: true, corner: 0, reach: .zero) : .squish, down: pressed)
        .animation(Motion.smooth, value: actions.follow(host.target).count)
    }

    /// Meetup's grey card, a game's page.
    private func card(_ host: FollowRow, opens: Bool) -> some View {
        HStack(spacing: EventHostRow.gap) {
            Group {
                Group {
                    // A logo as the plain row draws it, trimmed on a white disc (BP app inside-cards 34).
                    if let face = host.face, face.kind == .logo, host.pictureKind != FollowRow.townKind {
                        HostMarkDisc(picture: face, name: host.name, size: EventHostRow.picture, ringColor: .white)
                            .accessibilityHidden(true)
                    } else {
                        FollowPicture(row: host, size: EventHostRow.picture,
                                      corner: host.targetType == .profile ? nil : EventHostRow.pictureCorner)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: host.targetType == .profile ? EventHostRow.picture / 2
                                            : EventHostRow.pictureCorner, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    // Two lines at 17 pt, so a long name ("Saint Benedict's Monastery")
                    // isn't cut beside Follow (picked).
                    Text(host.name)
                        .font(.sansSemibold(17))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(2)
                    // `host-line`: "Host · 128 followers"; a person shows no count. A City
                    // meeting's board: "City of St. Joseph · 41 followers" (follows 04).
                    Text([EventHostRow.hostWord(host), FollowWords.count(actions.follow(host.target).count)]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.sans(15))
                        .foregroundStyle(Hue.inkSecondary)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                // VoiceOver presses the card here; the button behind is for fingers.
                .accessibilityAddTraits(opens ? .isButton : [])
                .accessibilityAction { if opens { open(host) } }
            }
            .allowsHitTesting(false)
            // A friend you follow reads Following; one you unfollowed can follow again here.
            FollowButton(target: host.target, name: host.name, size: .row)
        }
        .padding(EventHostRow.inset)
        .background {
            ZStack {
                if !shared { RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Hue.fill) }
                if opens { pressButton(host) }
            }
        }
    }

    /// The plain row on an Event page: a hairline over it, the logo on a 40 pt white circle, the name at 16
    /// and the kind at 15, Instagram's Follow at the right (the approved mock, `EventLook`). `sun`, Luma's Host row
    /// instead: no line, a 36 pt picture, the name Bold 19 over the kind Semibold 16 in grey, Follow with round ends.
    private func row(_ host: FollowRow, opens: Bool) -> some View {
        let ink: Color = .white
        return HStack(alignment: sun ? .top : .center, spacing: sun ? EventLook.lumaHostGap : EventLook.hostGap) {
            Group {
                // Every picture on the plain row is round.
                hostPicture(host, size: sun ? EventLook.lumaHostFace : EventLook.hostLogo)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: sun ? EventLook.lumaHostKindGap : 1) {
                    let name = Text(host.name)
                    let kind = Text([EventHostRow.hostWord(host), FollowWords.count(actions.follow(host.target).count)]
                        .compactMap { $0 }.joined(separator: " · "))
                    // Luma's 19 and 16 sit between Apple's text styles, so at their exact size.
                    if sun {
                        name.appleFont(EventLook.lumaHostName, weight: .bold)
                            .foregroundStyle(ink)
                            .lineLimit(2)
                        kind.appleFont(EventLook.lumaHostKind, weight: .semibold)
                            .foregroundStyle(ink.opacity(EventLook.lumaGrey))
                            .contentTransition(.numericText())
                    } else {
                        name.font(.sansSemibold(EventLook.hostName))
                            .foregroundStyle(ink)
                            .lineLimit(2)
                        kind.font(.sans(EventLook.hostKind))
                            .foregroundStyle(ink.opacity(EventLook.dim))
                            .contentTransition(.numericText())
                    }
                }
                // Luma's name starts a little above the picture's top.
                .padding(.top, sun ? -EventLook.lumaHostNameAbove : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(opens ? .isButton : [])
                .accessibilityAction { if opens { open(host) } }
            }
            .allowsHitTesting(false)
            // Luma's white button, its words dark; Following is its words, as a game page's.
            FollowButton(target: host.target, name: host.name, size: .row, minWidth: EventLook.followWidth, ghost: sun ? nil : ink,
                         corner: sun ? EventLook.lumaFollowCorner : nil)
                .padding(.top, sun ? EventLook.lumaFollowTop : 0)
        }
        .padding(.vertical, sun ? 0 : EventLook.hostPad)
        .overlay(alignment: .top) {
            if first && !sun { ink.opacity(EventLook.hairline).frame(height: 1) }
        }
        .background {
            if opens { pressButton(host) }
        }
    }

    /// The host's logo as its Town card draws it (`FollowRow.face`), trimmed and fitted on a white disc in a white ring
    /// (BP app inside-cards 31); a photo (`EventHostRow.showsPhoto`); else its initials circle, or a team's letter.
    @ViewBuilder private func hostPicture(_ host: FollowRow, size: CGFloat) -> some View {
        if let face = host.face, face.kind == .logo {
            HostMarkDisc(picture: face, name: host.name, size: size)
                .accessibilityHidden(true)
        } else if EventHostRow.showsPhoto(host, cover: cover) {
            FollowPicture(row: host, size: size)
        } else if !host.targetType.isTeam {
            InitialsCircle(name: host.name, size: size)
        } else {
            Circle()
                .fill(.white)
                .overlay {
                    Text(host.name.first.map { String($0).uppercased() } ?? "")
                        .font(.sansSemibold(size * 0.4))
                        .foregroundStyle(Hue.onBrandDisc)
                }
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }

    /// The button under the row that opens the host's page; VoiceOver presses the words instead.
    private func pressButton(_ host: FollowRow) -> some View {
        Button { open(host) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(PressReport(down: $pressed))
            .accessibilityHidden(true)
    }

    private func open(_ host: FollowRow) {
        guard Date().timeIntervalSince(openedAt) > HostOpener.again else { return }
        openedAt = Date()
        if let eventID { taps?.tapped(eventID, .place) }
        opener?.open(host)
    }
}
