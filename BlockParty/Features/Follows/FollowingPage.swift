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
//  or a Place's business page flying out of its picture (`HostOpener`, the shell's).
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
                if let rows {
                    ForEach(rows) { row in
                        FollowingRow(row: row, opens: opener?.opens(row) == true) { opener?.open(row, $0) }
                    }
                } else if failed {
                    FailedLine()
                } else {
                    ForEach(0..<FriendsMetric.loadingRows, id: \.self) { _ in
                        HStack(spacing: FriendsMetric.avatarGap) {
                            SkeletonBlock(cornerRadius: FriendsMetric.neighborFace / 2)
                                .frame(width: FriendsMetric.neighborFace, height: FriendsMetric.neighborFace)
                            SkeletonBlock(cornerRadius: FriendsMetric.loadingLine / 2)
                                .frame(width: FriendsMetric.loadingName, height: FriendsMetric.loadingLine)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, FriendsMetric.side)
                        .frame(height: FriendsMetric.row)
                        .shimmering()
                        .accessibilityHidden(true)
                    }
                }
            }
            .padding(.top, FriendsMetric.resultsTop)
        }
        .refreshable { await load() }
        // `following-row`
        .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Following") { dismiss() } }
        // `following-empty`: Apple's empty page, in the middle, once a read has said so.
        .overlay {
            if rows?.isEmpty == true {
                ContentUnavailableView("You're not following anyone yet", systemImage: "person.2")
                    .allowsHitTesting(false)
            }
        }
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

    /// `my_follows`; under DEBUG `-town-samples` a few samples, and `-town-offline` a failed read.
    private static func read() async throws -> [FollowRow] {
        switch LaunchFlags.backend {
        case .live: return try await CommunityAPI(auth: AuthStore.shared).myFollows()
        case .offline: throw URLError(.notConnectedToInternet)
        case .samples:
            return Neighbor.samples.filter { $0.relation == .friends }.prefix(2).map {
                FollowRow(targetType: .profile, targetId: $0.id, name: $0.displayName, kind: nil,
                          picture: $0.avatarUrl, pictureKind: "photo")
            } + [FollowRow(targetType: .team, targetId: "d2d14f41-35bc-4b0c-bc03-680f28de7674", name: "Cathedral",
                           kind: "team", picture: "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/cathedral/logo-160e29d911.png",
                           pictureKind: "logo"),
                 // Krewe's real place id, so its row opens the page Search reads for it.
                 FollowRow(targetType: .place, targetId: "02280501-5d7d-4c2b-8a6b-2ec671ce9c7c", name: "Krewe",
                           kind: "cajun_restaurant", picture: nil, pictureKind: nil),
                 FollowRow(targetType: .page, targetId: "sample-city", name: Town.cityPage, kind: "City government",
                           picture: nil, pictureKind: nil),
                 FollowRow(targetType: .board, targetId: "sample-board-1", name: "City Council", kind: nil,
                           picture: nil, pictureKind: nil)]
        }
    }
}

/// One Following row: its picture and name open what it follows, pressed with the Friends rows'
/// grey; its Following button keeps its own tap. The row's press is a button behind it all, so the
/// row draws one Following button and its picture and words let the finger through to it.
private struct FollowingRow: View {
    let row: FollowRow
    /// A person, a team, the Town's pages and boards, or a Place Search can open (`HostOpener.opens`). Anything else
    /// (an activity) has no page here.
    let opens: Bool
    let open: (CGRect) -> Void
    @State private var picture = FrameBox()

    var body: some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            Group {
                FollowPicture(row: row, size: FriendsMetric.neighborFace)
                    .trackFrame(picture)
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
                .accessibilityAction { if opens { open(picture.rect) } }
            }
            .allowsHitTesting(false)
            FollowButton(target: row.target, name: row.name, size: .row, minWidth: FollowMetric.listWidth)
        }
        .padding(.horizontal, FriendsMetric.side)
        .frame(height: FriendsMetric.row)
        .background {
            if opens {
                Button { open(picture.rect) } label: { Color.clear.contentShape(Rectangle()) }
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
/// Place's photo (its initial without one), or its logo inset on white, as the mock draws a Place with no photo. The Town's own page
/// draws the app's Town logo (follows 04). With `corner`, a rounded square instead (an Event's host card).
struct FollowPicture: View {
    let row: FollowRow
    let size: CGFloat
    var corner: CGFloat? = nil
    /// An Event's host: round, as every host is, a neighbour included (Jesse's yes to hosts staying circles).
    var host = false

    /// `picture_kind` for the Town's own logo, bundled in the app (`Town.logo`).
    static let townKind = "town"

    var body: some View {
        let url = row.picture.flatMap(URL.init)
        // Round is a square with half its side for corners.
        let shape = RoundedRectangle(cornerRadius: corner ?? size / 2, style: corner == nil ? .circular : .continuous)
        if row.pictureKind == Self.townKind {
            Image(Town.logo)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else if row.pictureKind == "logo", let url {
            shape
                .fill(Hue.surface)
                .overlay { FeedCardURLPhoto(url: url, loadingFill: Hue.surface).padding(size * 0.16) }
                .frame(width: size, height: size)
                .clipShape(shape)
                .overlay(shape.strokeBorder(Hue.hairline, lineWidth: FriendsMetric.hairline))
                .accessibilityHidden(true)
        } else if corner != nil, url == nil, row.targetType != .profile {
            // On the host card's grey, a first letter sits on white, as a logo does: on the grey it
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
            Avatar(url, size: size, blank: row.targetType == .profile ? .figure : .initial(row.name, font: size * 0.4),
                   corner: corner, person: row.targetType == .profile && !host)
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
    /// Pushes its page, or flies a Place's business page out of `picture` (its frame on screen).
    let open: (_ host: FollowRow, _ picture: CGRect) -> Void
    /// A Group from Search's read, by id, or by its name as the Town feed names it (added-pill 04).
    let group: (String) -> TownGroup?
    /// Pushes onto the shell's stack: a Group, a game's school, or the Event's own page, where a
    /// card's host goes when it has no page of its own.
    let push: (any Hashable) -> Void
}

extension HostOpener {
    /// A second tap inside this many seconds is the same tap.
    static let again: TimeInterval = 0.6
    /// How long a card waits to hear who its host is before opening the Event instead.
    static let readWait: Duration = .seconds(1)

    /// A Group page inside a sheet: it pushes onto the sheet's own stack. The shell's sits beneath the sheet, where a
    /// push shows nothing; its hosts' pages are there, so none opens from here.
    static func inSheet(push: @escaping (any Hashable) -> Void) -> HostOpener {
        HostOpener(opens: { _ in false }, open: { _, _ in }, group: { _ in nil }, push: push)
    }

    /// The host a card carries (codebase-health-3 10), opened at once with no read: true when its page opened, false when
    /// it has none and the Event's opened instead, nil for a card from before it said who its host is (a read decides).
    @discardableResult
    func openCarried(_ item: FeedCardItem, picture: CGRect) -> Bool? {
        guard item.hostKnown else { return nil }
        if let host = item.host, opens(host) {
            open(host, picture)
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
    /// gone from the Town feed opens the final's own school page instead (added-pill 03). The answer takes the
    /// picture's frame, where a Place's page flies from.
    func followed(_ name: String, in cards: [FeedCardItem], page: HelloItem.Added.Page? = nil,
                  follows: [FollowRow]?) -> ((CGRect) -> Void)? {
        if let row = follows?.first(where: { $0.name == name }), opens(row) { return { open(row, $0) } }
        switch page ?? HelloItem.Added.page(of: name, in: cards) {
        case .school(let id, let school, let logo)?:
            let team = Game.Team(followed: FollowRow(targetType: .team, targetId: id, name: school, kind: nil,
                                                     picture: logo?.absoluteString, pictureKind: nil))
            return { _ in push(team) }
        case .group(let id)?:
            guard let club = group(id) else { return nil }
            return { _ in push(club) }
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
/// row is there when the page opens; a card from before it said reads it when the page opens and draws nothing until
/// then. Nothing for an Event with no host to follow. The row opens the host's page,
/// its picture growing in the Picture press; Follow keeps its own tap. A host with no page: the row stays still.
struct EventHostRow: View {
    let item: FeedCardItem
    /// Paper above it once it shows; none while it doesn't.
    var top: CGFloat = 0
    /// The plain row on an Event page's colour, white words; `sun`, Spotify's card on the no-picture page (inside-cards 37).
    var plain = false
    var sun = false
    @Environment(RealLifeActions.self) private var actions
    /// Its host, then each business it was made with (town-feed 58), all from one read so they show together.
    @State private var hosts: [FollowRow] = []

    /// The approved mock's card (Meetup's): 16 pt inside, a 52 pt picture with 14 pt corners (a
    /// person's stays round, picked), 14 pt to the words.
    static let picture: CGFloat = 52
    static let pictureCorner: CGFloat = 14
    static let inset: CGFloat = 16
    static let gap: CGFloat = 14

    var body: some View {
        let hosts = Self.carried(item) ?? self.hosts
        // Always something on screen, even before the read, so the read starts.
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0)
            if !hosts.isEmpty {
                VStack(alignment: .leading, spacing: plain ? (sun ? EventLook.pillGap : 0) : Self.gap) {
                    ForEach(Array(hosts.enumerated()), id: \.element.id) { n, host in
                        EventHostLine(host: host, plain: plain, sun: sun, first: n == 0,
                                      cover: item.coverOnly ? item.image.url : nil, eventID: item.id)
                    }
                }
                .padding(.top, top)
                .transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: hosts)
        .task(id: item.id) {
            if let carried = Self.carried(item) {
                for host in carried { await actions.refreshFollow(host.target) }
                return
            }
            guard let found = try? await Self.readAll(item), !found.isEmpty else { return }
            self.hosts = found
            for host in found { await actions.refreshFollow(host.target) }
        }
    }

    /// Its host, then each business it was made with, as its card carries them (codebase-health-3 10): each once, as
    /// `event_host` gives them. nil for a card from before it said who its host is.
    static func carried(_ item: FeedCardItem) -> [FollowRow]? {
        guard item.hostKnown else { return nil }
        // A Group's Event names no host here, as `event_host` never did: its page is the Group's.
        guard item.groupID == nil else { return [] }
        var seen = Set<String>()
        return ([item.host].compactMap { $0 } + item.collabs.map(\.row)).filter { seen.insert($0.id).inserted }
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

    /// Who hosts it, as a card's mark opens it.
    static func read(_ item: FeedCardItem) async throws -> FollowRow? {
        try await readAll(item).first
    }

    /// `event_host`: its host, then each business it was made with; under DEBUG `-town-samples` its Place, by the
    /// card's own words, then the card's own collabs.
    static func readAll(_ item: FeedCardItem) async throws -> [FollowRow] {
        switch LaunchFlags.backend {
        case .live: return try await CommunityAPI(auth: AuthStore.shared).eventHosts(item.id)
        case .offline: throw URLError(.notConnectedToInternet)
        case .samples:
            guard let place = item.whereLine else { return [] }
            // `-town-collab`'s host is a business with its logo; every other sample's is its place, unpictured.
            let logo = item.collabs.isEmpty ? nil : item.hostPicture
            return [FollowRow(targetType: .place, targetId: "sample-\(item.id)", name: logo == nil ? place : item.hostName,
                              kind: "restaurant", picture: logo?.url.absoluteString, pictureKind: logo?.kind.rawValue)]
                + item.collabs.map(\.row)
        }
    }
}

/// One host on an Event page: Meetup's grey card on a game's page, else the plain row. The row opens the host's page,
/// its picture growing in the Picture press; Follow keeps its own tap. A host with no page: the row stays still. Each of
/// an Event's hosts (town-feed 58) is its own row, so each presses alone.
private struct EventHostLine: View {
    let host: FollowRow
    var plain = false
    var sun = false
    /// The first row carries the hairline over the hosts; the rows after it sit under it with none.
    var first = true
    /// The place's cover, when it is the Event's only picture (`FeedCardItem.coverOnly`), which the page leaves out.
    var cover: URL? = nil
    /// Its Event, whose host tap goes up with the Town feed's views (feed-learns 02).
    var eventID: String? = nil
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.feedViews) private var taps
    @Environment(\.hostOpener) private var opener
    @State private var picture = FrameBox()
    /// The last open, so a quick second tap doesn't push the page twice.
    @State private var openedAt = Date.distantPast
    /// The button under the card is down: its picture grows.
    @State private var pressed = false

    var body: some View {
        let opens = opener?.opens(host) == true
        Group {
            if plain { row(host, opens: opens) } else { card(host, opens: opens) }
        }
        // The Picture press (framed-card 04): the row keeps its size, its picture grows and the rest of the screen dims.
        .press(.picture(corner: !plain ? Radius.card : sun ? EventLook.hostCorner : 0), down: pressed)
        .animation(Motion.smooth, value: actions.follow(host.target).count)
    }

    /// Meetup's grey card, a game's page.
    private func card(_ host: FollowRow, opens: Bool) -> some View {
        HStack(spacing: EventHostRow.gap) {
            Group {
                Group {
                    // A logo as the plain row draws it, trimmed on a white disc (BP app inside-cards 34).
                    if host.pictureKind == "logo", let url = host.picture.flatMap(URL.init) {
                        HostMarkDisc(picture: PlacePicture(url: url, kind: .logo), name: host.name, size: EventHostRow.picture,
                                     ringColor: .white)
                            .accessibilityHidden(true)
                    } else {
                        FollowPicture(row: host, size: EventHostRow.picture,
                                      corner: host.targetType == .profile ? nil : EventHostRow.pictureCorner, host: true)
                    }
                }
                .pictureGrows()
                .clipShape(RoundedRectangle(cornerRadius: host.targetType == .profile ? EventHostRow.picture / 2
                                            : EventHostRow.pictureCorner, style: .continuous))
                .trackFrame(picture)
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
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Hue.fill)
                if opens { pressButton(host) }
            }
        }
    }

    /// The plain row on an Event page: a hairline over it, the logo on a 40 pt white circle, the name at 16
    /// and the kind at 15, Instagram's Follow at the right (the approved mock, `EventLook`). `sun`, Spotify's Tickets row
    /// on its card instead: a 28 pt picture, the name and kind at 14, Follow with round ends.
    private func row(_ host: FollowRow, opens: Bool) -> some View {
        let ink: Color = .white
        return HStack(spacing: EventLook.hostGap) {
            Group {
                // Every picture on the plain row is round.
                hostPicture(host, size: sun ? EventLook.sunHostFace : EventLook.hostLogo)
                    .pictureGrows()
                    .clipShape(Circle())
                    .trackFrame(picture)
                VStack(alignment: .leading, spacing: 1) {
                    let name = Text(host.name)
                    let kind = Text([EventHostRow.hostWord(host), FollowWords.count(actions.follow(host.target).count)]
                        .compactMap { $0 }.joined(separator: " · "))
                    // Spotify's 14s sit between Apple's text styles, so at their exact size.
                    if sun {
                        name.appleFont(EventLook.sunHostWords, weight: .semibold)
                            .foregroundStyle(ink)
                            .lineLimit(2)
                        kind.appleFont(EventLook.sunHostWords)
                            .foregroundStyle(ink.opacity(EventLook.sunGrey))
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(opens ? .isButton : [])
                .accessibilityAction { if opens { open(host) } }
            }
            .allowsHitTesting(false)
            // Spotify's card's white button, its words dark; Following is its words, as a game page's.
            FollowButton(target: host.target, name: host.name, size: .row, minWidth: EventLook.followWidth, ghost: sun ? nil : ink,
                         corner: sun ? EventLook.sunFollowCorner : nil)
        }
        .padding(.vertical, sun ? 0 : EventLook.hostPad)
        .frame(minHeight: sun ? EventLook.sunCardHeight : nil)
        .padding(.horizontal, sun ? EventLook.hostPad : 0)
        .overlay(alignment: .top) {
            if first && !sun { ink.opacity(EventLook.hairline).frame(height: 1) }
        }
        .background {
            ZStack {
                // Spotify's grey card (inside-cards 37).
                if sun { RoundedRectangle(cornerRadius: EventLook.hostCorner, style: .continuous).fill(.white.opacity(EventLook.sunCard)) }
                if opens { pressButton(host) }
            }
        }
    }

    /// The host's logo as its Town card draws it, trimmed and fitted on a white disc in a white ring (BP app
    /// inside-cards 31); a photo (`EventHostRow.showsPhoto`); else the first letter.
    @ViewBuilder private func hostPicture(_ host: FollowRow, size: CGFloat) -> some View {
        if host.pictureKind == "logo", let url = host.picture.flatMap(URL.init) {
            HostMarkDisc(picture: PlacePicture(url: url, kind: .logo), name: host.name, size: size)
                .accessibilityHidden(true)
        } else if EventHostRow.showsPhoto(host, cover: cover) {
            FollowPicture(row: host, size: size, host: true)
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
            .buttonStyle(HostCardPress(pressed: $pressed))
            .accessibilityHidden(true)
    }

    private func open(_ host: FollowRow) {
        guard Date().timeIntervalSince(openedAt) > HostOpener.again else { return }
        openedAt = Date()
        if let eventID { taps?.tapped(eventID, .place) }
        opener?.open(host, picture.rect)
    }
}

/// Tells the host card when the button under it is down, so its picture grows.
private struct HostCardPress: ButtonStyle {
    @Binding var pressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, down in pressed = down }
    }
}
