//
//  TownPage.swift
//  Block Party — the Town's two public pages, its own (Joetown) and its City's (BP app
//  docs/plans/follows, ticket 04). Pushed from the Town bar's wordmark menu and Daily's Town logo.
//  Apple's segmented switch at the top picks the other page without going back. Any other page (a
//  campus calendar's, follows 08) opens from its host alone, with no switch, on the photo its read
//  brings. Each page: its
//  picture and name, "City government · 312 followers", the friends who follow it and Follow, then
//  what's coming up. The City's then lists its boards, each with its next meeting and its own
//  Follow; a row pushes that board's meetings.
//
//  Sizes off the approved Figma frames (`references/follows/figma/build.js`, `civicPage`): 20 pt
//  sides, 13 pt kind line, 17 pt section titles, 44 pt tiles and pictures in rows 64 pt apart, the
//  row's 32 pt Follow pill. The photo up top, its sheet and its round Back are the Group page's.
//

import SwiftUI

/// Which page: the Town's own or its City's (`town_pages.slug`), or any other by its id, a campus
/// calendar's (follows 08).
enum TownPageKind: Hashable, Codable {
    case town, city
    /// Another page, and its name until its read says it.
    case page(id: String, name: String)

    /// The two the switch picks between.
    static let switchable: [TownPageKind] = [.town, .city]

    /// "town" or "city"; nil for any other slug.
    init?(slug: String) {
        switch slug {
        case "town": self = .town
        case "city": self = .city
        default: return nil
        }
    }

    /// The page a host or Following row names: the Town's two by their names, any other by its id.
    static func of(_ row: FollowRow) -> TownPageKind {
        switch row.name {
        case Town.townPage: .town
        case Town.cityPage: .city
        default: .page(id: row.targetId, name: row.name)
        }
    }

    var name: String {
        switch self {
        case .town: Town.townPage
        case .city: Town.cityPage
        case .page(_, let name): name
        }
    }

    /// The Town's two pages' photos, in the app; another page's comes with its read.
    var photo: (name: String, credit: String)? {
        switch self {
        case .town: Town.townPagePhoto
        case .city: Town.cityPagePhoto
        case .page: nil
        }
    }
}

/// One page as `town_page` reads it.
struct TownPageInfo: Decodable, Hashable {
    let id: String
    let name: String
    /// The kind line's first words: "City government".
    let kind: String
    let picture: String?
    let pictureKind: String?
    /// Whose photo it is, for one from the web: "csbsju.edu" (follows 08). Optional, so a read from
    /// before it still decodes.
    var pictureCredit: String? = nil
    let events: [Event]
    /// A City's boards, A to Z; none for the Town's own page.
    let boards: [Board]
    /// An Organizer's page, and a College's or a School's, drawn as a Place page (business-accounts 08): its own words,
    /// website, Facebook and Instagram, and logo. All optional, so a read from before them still decodes.
    var about: String? = nil
    var links: [PlaceLink]? = nil
    var logo: Logo? = nil
    /// An Organizer's page nobody runs yet: it asks "Is this your page?". Never a College's or a School's.
    var claimable: Bool? = nil
    /// Its own website's domain, where the Claim's email code goes; nil with none of its own.
    var emailDomain: String? = nil

    var target: FollowTarget { FollowTarget(type: .page, id: id) }

    /// Its logo's file and hue in degrees; no hue for a black, white or grey one.
    struct Logo: Decodable, Hashable {
        let url: String
        var hue: Double? = nil
    }

    /// One coming Event, or one of a board's meetings (`board_meetings`).
    struct Event: Decodable, Hashable, Identifiable {
        let id: String
        let title: String
        let date: String
        let time: String?
        let location: String?
        /// How its series repeats ("Every 2nd Monday"), for its Event page (BP app inside-cards 23); nil for a
        /// one-off, and on a read from before it.
        var recurrence: String? = nil
        /// Its Event card (`private.event_cards`, BP app inside-cards 27): the Event page's heart and its count, and
        /// the rest, from the first frame. nil on a read from before it, and for a card that doesn't decode.
        var card: UpcomingEvent? = nil
    }

    struct Board: Decodable, Hashable, Identifiable {
        let id: String
        let name: String
        let following: Bool
        /// Its next meeting; nil with none set.
        let next: Next?

        struct Next: Decodable, Hashable {
            let date: String
            let time: String?
        }

        var target: FollowTarget { FollowTarget(type: .board, id: id) }
    }
}

/// A row's card is read leniently: one that doesn't decode leaves the row its own few facts, never the read.
extension TownPageInfo.Event {
    private enum Keys: String, CodingKey { case id, title, date, time, location, recurrence, card }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title),
                  date: try c.decode(String.self, forKey: .date), time: try c.decodeIfPresent(String.self, forKey: .time),
                  location: try c.decodeIfPresent(String.self, forKey: .location),
                  recurrence: try c.decodeIfPresent(String.self, forKey: .recurrence),
                  card: try c.decodeIfPresent(UpcomingEvent.Lenient.self, forKey: .card)?.value)
    }
}

/// Coming up with nothing in it.
private struct TownNothingYet: View {
    var body: some View {
        Text("Nothing coming up")
            .font(.sans(15))
            .foregroundStyle(Hue.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A board's own page, pushed from its row.
struct TownBoardRoute: Hashable {
    let board: TownPageInfo.Board
    /// Its City's name, for its kind line.
    let city: String
}

/// What the page shows and which one: each page read once and kept, so the switch flips back at
/// once. The reads are injected: live, DEBUG samples, or a test's.
@MainActor
@Observable
final class TownPageModel {
    var shown: TownPageKind
    private(set) var pages: [TownPageKind: TownPageInfo] = [:]
    /// Read and failed, with nothing kept to show.
    private(set) var failed: Set<TownPageKind> = []

    private let read: (TownPageKind) async throws -> TownPageInfo?

    /// `read`: nil reads `town_page` (`live`).
    init(shown: TownPageKind, read: ((TownPageKind) async throws -> TownPageInfo?)? = nil) {
        self.shown = shown
        self.read = read ?? { try await TownPageModel.live($0) }
    }

    var page: TownPageInfo? { pages[shown] }
    var boards: [TownPageInfo.Board] { page?.boards ?? [] }

    /// Reads the shown page; its boards' Follow comes from the read. A failed read keeps the last.
    func load(_ actions: RealLifeActions) async {
        let kind = shown
        do {
            guard let info = try await read(kind) else { failed.insert(kind); return }
            pages[kind] = info
            failed.remove(kind)
            actions.read(boards: info.boards)
        } catch {
            if pages[kind] == nil { failed.insert(kind) }
        }
    }

    /// `board-next-meeting`: "Next meeting Tue, Oct 28 · 6 PM"; nil with none set.
    static func nextMeeting(_ next: TownPageInfo.Board.Next?) -> String? {
        next.map { "Next meeting " + EventWhen.dated(date: $0.date, time: $0.time) }
    }

    /// A board's tile: "City Council" is "CC", "Economic Development Authority" "EDA".
    static func initials(_ name: String) -> String {
        String(name.split(separator: " ").compactMap(\.first).filter(\.isUppercase).prefix(3))
    }

    /// `town_page`.
    static func live(_ kind: TownPageKind) async throws -> TownPageInfo? {
        try await CommunityAPI(.app).townPage(kind)
    }

    /// `board_meetings`.
    static func meetings(_ board: String) async throws -> [TownPageInfo.Event] {
        try await CommunityAPI(.app).boardMeetings(board)
    }

    #if DEBUG
    /// `-town-samples`' answer to `town_page_by_id` for `SampleClaim.festival`: Millstream Arts Festival's Organizer page,
    /// its live photo and logo, nobody running it, nothing coming up.
    static let sampleOrganizer: [String: Any] = [
        "id": SampleClaim.festival, "name": "Millstream Arts Festival", "kind": "Arts festival",
        "picture": "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/millstream-arts-festival/photo-f47a61e3ef.webp",
        "picture_kind": "photo", "events": [] as [Any], "boards": [] as [Any],
        "about": "Local artists, live music and food, once a year in St. Joseph.",
        "links": [["kind": "website", "url": "https://millstreamartsfestival.org/"]],
        "claimable": true, "email_domain": "millstreamartsfestival.org"]

    /// `-town-samples`' answer to `town_page` (`SampleAnswers`), and with the City Council's meetings to
    /// `board_meetings`: sample pages dated from today.
    static func sampleRow(_ kind: TownPageKind, now: Date) -> [String: Any] {
        let day = { (ahead: Int) in Town.day(now.addingTimeInterval(Double(ahead) * 86_400)) }
        let event = { (n: Int, title: String, ahead: Int, time: String, hearted: Bool) -> [String: Any] in
            let id = "sample-\(kind.name)-\(n)", date = day(ahead)
            var row: [String: Any] = ["id": id, "title": title, "date": date, "time": time, "location": NSNull()]
            // Hearted, 12 hearts, by its card alone (inside-cards 27): the Town feed's samples haven't it, so its Event
            // page shows the card's heart. The City Council board's meetings are the City's, so its meeting carries it too.
            if hearted {
                row["card"] = ["id": id, "title": title, "event_date": date, "start_time": time, "location": NSNull(),
                               "going_count": 0, "created_at": "", "heart_count": 12, "hearted": true, "live_kind": false]
            }
            return row
        }
        let board = { (n: Int, name: String, ahead: Int?) -> [String: Any] in
            ["id": "sample-board-\(n)", "name": name, "following": false,
             "next": ahead.map { ["date": day($0), "time": "18:00"] } ?? NSNull()]
        }
        guard kind == .city else {
            return ["id": "sample-town", "name": kind.name, "kind": "Town events", "picture": NSNull(), "picture_kind": "town",
                    "events": [event(1, "Shop Small Crawl", 3, "10:00", true), event(2, "Winterwalk", 8, "17:00", false)],
                    "boards": [] as [Any]]
        }
        return ["id": "sample-city", "name": kind.name, "kind": "City government", "picture": NSNull(), "picture_kind": NSNull(),
                "events": [event(1, "City Council Meeting", 1, "18:00", true), event(2, "Park Board Meeting", 6, "18:00", false)],
                "boards": [board(1, "City Council", 1), board(2, "Economic Development Authority", nil),
                           board(3, "Park Board", 6), board(4, "Planning Commission", 13)]]
    }
    #endif
}

nonisolated enum TownPageMetric {
    static let side: CGFloat = 20
    static let pictureGap: CGFloat = 14
    /// The switch on the photo: Figma's 280 pt, clear of Back on a narrower phone.
    static let switchWidth: CGFloat = 280
    static let switchClear: CGFloat = 64
    static let headerTop: CGFloat = 26
    static let followTop: CGFloat = 16
    static let sectionTop: CGFloat = 28
    static let rowsTop: CGFloat = 12
    /// A row's tile or picture, and the gap to its words (the mock's 44 and 56 − 44).
    static let tile: CGFloat = 44
    static let tileCorner: CGFloat = 10
    static let tileGap: CGFloat = 12
    static let row: CGFloat = 64
    static let loadingRows = 3
    /// A Place-drawn page's hairline 20 pt under what's above it and "Events" 18 pt under that (07's screen 8).
    static let placeRuleTop: CGFloat = 20
    static let placeEventsTop: CGFloat = 18
}

/// The two pages behind one switch.
struct TownPageView: View {
    @State private var model: TownPageModel
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.feedViews) private var taps
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ownerYou) private var ownerYou
    /// Scrolled up past the photo: the top turns paper, so the words never run under the clock.
    @State private var pastPhoto = false

    init(shown: TownPageKind) {
        _model = State(initialValue: TownPageModel(shown: shown))
    }

    /// Any page but the Town's own two is drawn as a Place page (business-accounts 08, 07's screen 8): its cover with a
    /// straight foot, its logo on it at the left and Follow beside it, then its name, links and About.
    private var asPlace: Bool { !TownPageKind.switchable.contains(model.shown) }

    var body: some View {
        let corner = asPlace ? 0 : Event.sheetCorner
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                if asPlace {
                    PageCover(page: model.page)
                } else {
                    TownPagePhoto(kind: model.shown, page: model.page)
                }
                VStack(alignment: .leading, spacing: 0) {
                    if asPlace {
                        PageHead(model: model)
                    } else {
                        TownPageHeader(model: model)
                            .padding(.top, TownPageMetric.headerTop)
                    }
                    TownPageLists(model: model, asPlace: asPlace)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, TownPageMetric.side)
                .padding(.bottom, 40)
                .background(Hue.paper, in: UnevenRoundedRectangle(topLeadingRadius: corner, topTrailingRadius: corner,
                                                                 style: .continuous))
            }
        }
        .refreshable { await model.load(actions) }
        .onScrollGeometryChange(for: Bool.self) { [asPlace] geo in
            let aspect = asPlace ? BusinessPage.heroAspect : GroupPage.Metric.heroAspect
            return geo.contentOffset.y + geo.contentInsets.top > geo.containerSize.width / aspect - 80
        } action: { _, past in
            pastPhoto = past
        }
        // The photo runs up under the status bar, as the Group page's.
        .ignoresSafeArea(edges: .top)
        .background(Hue.paper.ignoresSafeArea())
        .overlay(alignment: .top) { top }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: model.shown) {
            await model.load(actions)
            // Each page shown counts as an open for its Insights (business-accounts 10); the server keeps one a day.
            if let page = model.page { taps?.insight(page.id, .page, .open) }
        }
        .sensoryFeedback(.selection, trigger: model.shown)
    }

    private typealias Event = EventPage.Metric

    /// Back, and the switch centred on the photo; outside the scroll, so they stay put. On You, switched to your Organizer
    /// page (business-accounts 14), no Back: Messages at the right instead, as on your Profile.
    private var top: some View {
        HStack(spacing: 0) {
            if ownerYou {
                Spacer(minLength: 0)
                MessagesPlane(circled: true, flat: false)
            } else {
                EventPage.circleButton(glyph: Image(systemName: "arrow.left"), label: "Back") { dismiss() }
                Spacer(minLength: 0)
            }
        }
        .overlay {
            // The switch, between the Town's own two only.
            if TownPageKind.switchable.contains(model.shown) {
                picker
                    .frame(maxWidth: TownPageMetric.switchWidth)
                    .padding(.horizontal, TownPageMetric.switchClear)
            }
        }
        .padding(.horizontal, Event.inset - (Event.tapBox - Event.button) / 2)
        .padding(.top, Event.buttonTop - (Event.tapBox - Event.button) / 2)
        .padding(.bottom, 4)
        .background { Hue.paper.ignoresSafeArea(edges: .top).opacity(pastPhoto ? 1 : 0) }
        .animation(Motion.smooth, value: pastPhoto)
    }

    private var picker: some View {
        Picker("Page", selection: $model.shown) {
            ForEach(TownPageKind.switchable, id: \.self) { Text($0.name).tag($0) }
        }
        .pickerStyle(.segmented)
        .background(Hue.paper.opacity(0.94), in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
    }
}

/// The page's photo, the Group page's size: it stretches when the page is pulled down, and its
/// credit sits bottom left. Switching pages fades one into the other. The Town's two are in the app;
/// another page's is its read's.
private struct TownPagePhoto: View {
    let kind: TownPageKind
    let page: TownPageInfo?

    private var url: URL? {
        if let name = kind.photo?.name { return Bundle.main.url(forResource: name, withExtension: "jpg") }
        return page?.picture.flatMap(URL.init(string:))
    }

    private var credit: String? { kind.photo?.credit ?? page?.pictureCredit }

    private typealias Event = EventPage.Metric

    var body: some View {
        Color.clear
            .aspectRatio(GroupPage.Metric.heroAspect, contentMode: .fit)
            .overlay(alignment: .top) {
                GeometryReader { proxy in
                    if let url {
                        FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
                            .frame(width: proxy.size.width, height: proxy.size.height + Event.heroUnderlap)
                            .clipped()
                            .id(kind)
                            .transition(.opacity)
                    }
                }
            }
            .pullStretch()
            .overlay(alignment: .bottomLeading) {
                PhotoCredit(names: credit.map { [$0] } ?? [])
                    .padding(.leading, Event.inset - PhotoCredit.edgeInset)
                    .padding(.bottom, Event.counterBottom - PhotoCredit.edgeInset)
                    .id(kind)
                    .transition(.opacity)
            }
            .animation(Motion.smooth, value: kind)
            .accessibilityHidden(true)
    }
}

/// An Organizer's, a College's or a School's cover, a Place page's: Luma's height with a straight foot, its credit at the
/// right (the logo has the left). With no photo, the logo's own hue as Search's tile draws it; grey while it reads.
private struct PageCover: View {
    let page: TownPageInfo?

    private typealias Event = EventPage.Metric

    var body: some View {
        Color.clear
            .aspectRatio(BusinessPage.heroAspect, contentMode: .fit)
            .overlay(alignment: .top) {
                GeometryReader { proxy in
                    Group {
                        if let url = page?.picture.flatMap(URL.init(string:)) {
                            FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
                        } else if let page {
                            SearchBackdrop(colors: SearchLogo.backdrop(hue: page.logo?.hue ?? 0,
                                                                       chroma: page.logo?.hue != nil))
                        } else {
                            Hue.fill
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .transition(.opacity)
                }
            }
            .pullStretch()
            .overlay(alignment: .bottomTrailing) {
                PhotoCredit(names: page?.pictureCredit.map { [$0] } ?? [])
                    .padding(.trailing, Event.inset - PhotoCredit.edgeInset)
                    .padding(.bottom, Event.counterBottom - PhotoCredit.edgeInset)
            }
            .animation(Motion.smooth, value: page)
            .accessibilityHidden(true)
    }
}

/// A Place page's head (BusinessPage's): the logo on a white disc, its middle on the cover's foot at the left, else its
/// first letter; Follow beside it; the name 16 pt under the disc and what it is with its count; the links as grey icons,
/// the friends who follow, About, and "Is this your page?" while nobody runs an Organizer's. The name is known before the
/// read; the rest waits for it.
private struct PageHead: View {
    let model: TownPageModel
    @Environment(RealLifeActions.self) private var actions
    @Environment(OwnerModel.self) private var owner
    @Environment(\.feedViews) private var taps

    var body: some View {
        let page = model.page
        let links = BusinessPage.rows(page?.links ?? [])
        let overhang = links.isEmpty ? 0 : SearchMetric.bizTapOverhang
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: ProfileMetric.sideGap) {
                disc(page)
                Spacer(minLength: 0)
                if let page {
                    Group {
                        // Your own Organizer page: Post in place of Follow, as a Place's (07's screen 6).
                        if let mine = owner.linked, mine.kind == "page", mine.target == page.id {
                            Button { owner.post() } label: {
                                SideCapsule { Image(systemName: "plus"); Text("Post") }
                            }
                            .buttonStyle(.press(.squish))
                            .accessibilityLabel("Post")
                        } else {
                            FollowButton(target: page.target, name: page.name, size: .side)
                        }
                    }
                    .padding(.top, ProfileMetric.sideMiddle(pictureTop: -ProfileMetric.picture / 2, coverFoot: 0)
                             - ProfileMetric.side / 2)
                    .transition(.opacity)
                }
            }

            SwitchName(name: page?.name ?? model.shown.name)
                // Read first: the disc is hidden, and Follow sits above it.
                .accessibilitySortPriority(1)
                .padding(.top, ProfileMetric.nameUnder)

            kindLine(page)
                .padding(.top, SearchMetric.bizKindTop)

            // Your own Organizer page: its Insights (business-accounts 11).
            if let page, let mine = owner.linked, mine.kind == "page", mine.target == page.id {
                InsightsStrip(mine: mine).padding(.top, 16)
            }

            if let page {
                if !links.isEmpty {
                    LinkIcons(links: links) { taps?.insight(page.id, .page, $0.kind) }
                }
                FollowedBy(target: page.target, top: SearchMetric.bizFriendsTop - overhang)
                if let about = page.about, !about.isEmpty {
                    AboutSection(text: about)
                        .padding(.top, SearchMetric.bizAboutTop - overhang)
                }
                // One line under About while nobody runs it (07's screens 3 and 8), as a Place page's.
                if page.claimable == true, owner.mine == nil, actions.hasAccount {
                    Button {
                        owner.setup = .place(PlaceMatch(entryId: page.id, name: page.name, address: page.kind,
                                                        logoUrl: page.logo?.url, pictureKind: "logo",
                                                        emailDomain: page.emailDomain, page: true))
                    } label: {
                        Text("Is this your page?")
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.ink)
                            .underline(color: Hue.hairline)
                            .frame(minHeight: PageMetric.tapMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.dim))
                    .padding(.top, page.about == nil ? SearchMetric.bizAboutTop - overhang : 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Motion.smooth, value: page)
        // The follower count on the kind line and the friends under it.
        .task(id: page?.id) { if let page { await actions.refreshFollow(page.target) } }
    }

    /// 80 pt, a 4 pt ring of paper round it, its lower half under the cover's foot.
    private func disc(_ page: TownPageInfo?) -> some View {
        LogoDisc(logo: page?.logo.flatMap { URL(string: $0.url) }, initial: (page?.name ?? model.shown.name).initial,
                 logoSide: BusinessPage.logoSide, letter: .display(34), fits: true)
            .frame(width: ProfileMetric.picture, height: ProfileMetric.picture)
            .overlay { Circle().strokeBorder(Hue.ink.opacity(0.16), lineWidth: FriendsMetric.ring) }
            .padding(ProfileMetric.ring)
            .background(Hue.paper, in: Circle())
            .padding(-ProfileMetric.ring)
            .padding(.top, -ProfileMetric.picture / 2)
            // The name says whose page it is.
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func kindLine(_ page: TownPageInfo?) -> some View {
        if let page {
            Text([page.kind, FollowWords.count(actions.follow(page.target).count)].compactMap { $0 }
                .joined(separator: " · "))
                .font(.sans(16))
                .foregroundStyle(Hue.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.numericText())
                .animation(Motion.smooth, value: actions.follow(page.target).count)
        } else if !model.failed.contains(model.shown) {
            SkeletonLine(widthFraction: 0.5, height: 16)
                .shimmering()
                .accessibilityHidden(true)
        }
    }
}

/// A pushed page's bar: Back at the leading edge, as Following's.
private struct TownPageBar: View {
    let back: () -> Void

    var body: some View {
        HStack {
            BackButton(action: back)
            Spacer()
        }
        .padding(.leading, PageMetric.backLead)
        .frame(height: PageMetric.bar)
        .background(Hue.paper)
    }
}

/// The page's name, kind line with its count, and its follow line. The name is known before the
/// read; the rest waits for it.
private struct TownPageHeader: View {
    let model: TownPageModel
    @Environment(RealLifeActions.self) private var actions

    var body: some View {
        let page = model.page
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(page?.name ?? model.shown.name)
                    .font(.display(28))
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                kindLine(page)
            }
            if let page {
                FollowLine(target: page.target, name: page.name)
                    .padding(.top, TownPageMetric.followTop)
                    .transition(.opacity)
            } else if !model.failed.contains(model.shown) {
                HStack {
                    Spacer()
                    SkeletonBlock(cornerRadius: Radius.button)
                        .frame(width: FollowMetric.pageWidth, height: FollowMetric.pageHeight)
                }
                .padding(.top, TownPageMetric.followTop)
                .shimmering()
                .accessibilityHidden(true)
            }
        }
        .animation(Motion.smooth, value: page)
    }

    @ViewBuilder
    private func kindLine(_ page: TownPageInfo?) -> some View {
        if let page {
            // "City government · 312 followers" (follows 02's count).
            Text([page.kind, FollowWords.count(actions.follow(page.target).count)].compactMap { $0 }
                .joined(separator: " · "))
                .font(.sans(13))
                .foregroundStyle(Hue.inkSecondary)
                .contentTransition(.numericText())
                .animation(Motion.smooth, value: actions.follow(page.target).count)
        } else if !model.failed.contains(model.shown) {
            SkeletonLine(widthFraction: 0.6, height: 13)
                .shimmering()
                .accessibilityHidden(true)
        }
    }
}

/// Coming up, and the City's boards; their rows' shapes while the page reads.
private struct TownPageLists: View {
    let model: TownPageModel
    /// A Place page's "Events" under a hairline (07's screen 8), not "Coming up".
    var asPlace = false

    var body: some View {
        if let page = model.page {
            if asPlace {
                Hue.hairline
                    .frame(height: PlaceEventsMetric.hairline)
                    .padding(.top, TownPageMetric.placeRuleTop)
                TownPageSection(title: "Events", top: TownPageMetric.placeEventsTop, font: .display(20))
            } else {
                TownPageSection(title: "Coming up")
            }
            if page.events.isEmpty {
                if asPlace {
                    Text("No Events coming up.")
                        .font(.sans(16))
                        .foregroundStyle(Hue.inkSecondary)
                } else {
                    TownNothingYet()
                }
            } else {
                ForEach(page.events) { TownEventRow(event: $0) }
            }
            if !page.boards.isEmpty {
                TownPageSection(title: "Boards")
                ForEach(page.boards) { TownBoardRow(board: $0, city: page.name) }
            }
        } else if model.failed.contains(model.shown) {
            Text(FeedStateCopy.retryMessage)
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, TownPageMetric.sectionTop)
        } else {
            TownPageSection(title: asPlace ? "Events" : "Coming up")
            TownRowsLoading()
        }
    }
}

private struct TownPageSection: View {
    let title: String
    var top = TownPageMetric.sectionTop
    /// A Place-drawn page's "Events" is its "About"'s size (07's screen 8).
    var font = Font.displaySemi(17)

    var body: some View {
        Text(title)
            .font(font)
            .foregroundStyle(Hue.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, top)
            .padding(.bottom, TownPageMetric.rowsTop - (TownPageMetric.row - TownPageMetric.tile) / 2)
    }
}

/// Rows in their own shape while they read.
private struct TownRowsLoading: View {
    var body: some View {
        ForEach(0..<TownPageMetric.loadingRows, id: \.self) { _ in
            HStack(spacing: TownPageMetric.tileGap) {
                SkeletonBlock(cornerRadius: TownPageMetric.tileCorner)
                    .frame(width: TownPageMetric.tile, height: TownPageMetric.tile)
                SkeletonLine(widthFraction: 0.55, height: 15)
            }
            .frame(height: TownPageMetric.row)
        }
        .shimmering()
        .accessibilityHidden(true)
    }
}

/// A date tile ("NOV" over "29"), then what it is and when: "Sat, Nov 29 · 10 AM".
struct TownEventRow: View {
    let event: TownPageInfo.Event
    @Environment(TownFeed.self) private var feed

    var body: some View {
        // Opens its Event page, as a Town card does; the route Notifications uses, so an open from
        // here doesn't count toward the Town feed's popularity.
        NavigationLink(value: NoticeEventRoute(item: Self.item(event, feed: feed.cards))) { row }
            .buttonStyle(.press(.squish))
            // Seen on an Organizer's page counts for its Insights (business-accounts 10).
            .countsSeen(event.id, .event)
    }

    /// The Town feed's own card when it has this Event (its photo, Going and the rest); else the row's Event
    /// card, your heart and its count from any day (BP app inside-cards 27); else the row's few facts.
    static func item(_ event: TownPageInfo.Event, feed: [FeedCardItem]) -> FeedCardItem {
        feed.first { $0.id == event.id }
            ?? event.card.map { FeedCardItem($0) }
            ?? FeedCardItem(UpcomingEvent(id: event.id, title: event.title, eventDate: event.date,
                                          startTime: event.time, location: event.location, goingCount: 0,
                                          createdAt: "", liveKind: false, recurrence: event.recurrence))
    }

    @ViewBuilder private var row: some View {
        let tile = GroupPage.tile(event.date)
        HStack(spacing: TownPageMetric.tileGap) {
            VStack(spacing: 0) {
                Text(tile.month)
                    .font(.sansSemibold(9))
                    .foregroundStyle(Hue.inkSecondary)
                Text(tile.day)
                    .font(.sansBold(17))
                    .foregroundStyle(Hue.ink)
                    .monospacedDigit()
            }
            .frame(width: TownPageMetric.tile, height: TownPageMetric.tile)
            .background(Hue.fill, in: RoundedRectangle(cornerRadius: TownPageMetric.tileCorner, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(2)
                Text([EventWhen.dated(date: event.date, time: event.time), event.location]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: TownPageMetric.row)
        .accessibilityElement(children: .combine)
    }
}

/// A board: its initials, its name and next meeting, which push its meetings, and its own Follow.
private struct TownBoardRow: View {
    let board: TownPageInfo.Board
    let city: String

    var body: some View {
        HStack(spacing: TownPageMetric.tileGap) {
            NavigationLink(value: TownBoardRoute(board: board, city: city)) {
                HStack(spacing: TownPageMetric.tileGap) {
                    TownBoardTile(name: board.name)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(board.name)
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.ink)
                            .multilineTextAlignment(.leading)
                        if let next = TownPageModel.nextMeeting(board.next) {
                            Text(next)
                                .font(.sans(13))
                                .foregroundStyle(Hue.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: TownPageMetric.row)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityElement(children: .combine)
            .accessibilityHint("Shows its meetings")
            FollowButton(target: board.target, name: board.name, size: .row)
        }
    }
}

/// A board's initials on the rows' grey tile.
private struct TownBoardTile: View {
    let name: String

    var body: some View {
        Text(TownPageModel.initials(name))
            .font(.sansSemibold(12))
            .foregroundStyle(Hue.inkSecondary)
            .frame(width: TownPageMetric.tile, height: TownPageMetric.tile)
            .background(Hue.fill, in: RoundedRectangle(cornerRadius: TownPageMetric.tileCorner, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// One board's page: its name, "City of St. Joseph · 41 followers", its follow line, and its coming
/// meetings.
struct TownBoardPage: View {
    let route: TownBoardRoute
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.dismiss) private var dismiss
    @State private var meetings: [TownPageInfo.Event]?
    @State private var failed = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.top, TownPageMetric.headerTop)
                FollowLine(target: route.board.target, name: route.board.name)
                    .padding(.top, TownPageMetric.followTop)
                list
            }
            .padding(.horizontal, TownPageMetric.side)
            .padding(.bottom, 40)
        }
        .refreshable { await load() }
        .safeAreaInset(edge: .top, spacing: 0) { TownPageBar { dismiss() } }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
    }

    private var header: some View {
        HStack(spacing: TownPageMetric.pictureGap) {
            TownBoardTile(name: route.board.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(route.board.name)
                    .font(.display(28))
                    .foregroundStyle(Hue.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text([route.city, FollowWords.count(actions.follow(route.board.target).count)].compactMap { $0 }
                    .joined(separator: " · "))
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .contentTransition(.numericText())
                    .animation(Motion.smooth, value: actions.follow(route.board.target).count)
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if let meetings {
            TownPageSection(title: "Coming up")
            if meetings.isEmpty {
                TownNothingYet()
            } else {
                ForEach(meetings) { TownEventRow(event: $0) }
            }
        } else if failed {
            Text(FeedStateCopy.retryMessage)
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, TownPageMetric.sectionTop)
        } else {
            TownPageSection(title: "Coming up")
            TownRowsLoading()
        }
    }

    private func load() async {
        do {
            meetings = try await TownPageModel.meetings(route.board.id)
            failed = false
        } catch {
            failed = meetings == nil
        }
    }
}
/// Website, Facebook, Instagram as small grey icons, as a Place page draws them (`BusinessPage`'s `linkIcons`): each its
/// link in its own 44 pt box round its 21 pt glyph, named for VoiceOver ("tvfmn.org", "Facebook"). `tapped` counts the
/// tap for its Insights. A copy, not shared: moving the Place page's into it shifted that page by a third of a point.
struct LinkIcons: View {
    let links: [BusinessPage.LinkRow]
    let tapped: (BusinessPage.LinkRow) -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 0) {
            ForEach(links, id: \.self) { link in
                Button {
                    tapped(link)
                    openURL(link.url)
                } label: {
                    // The mock's Facebook mark is the filled one.
                    Image(systemName: link.glyph == "f.circle" ? "f.circle.fill" : link.glyph)
                        .font(.glyph(SearchMetric.bizIconGlyph))
                        .foregroundStyle(Hue.weekday)
                        .frame(width: SearchMetric.bizIcon, height: SearchMetric.bizIcon)
                        .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(link.text)
                .accessibilityHint("Opens the link")
            }
        }
        // The first glyph on the page's inset, its box past it.
        .padding(.leading, -SearchMetric.bizTapOverhang)
    }
}

