//
//  SearchModel.swift
//  Block Party — what the Search tab holds: the Town's places from Supabase with their
//  logos and the photos Block Party saved of them, the city's parks and trails, the neighbour's recent searches, the
//  neighbours found by name (`NeighborSearch`), the Town's groups (`get_groups`), and the Town feed's
//  Events (BP app five-tabs 04). With nothing typed it builds the resting page: the part of the
//  day's row, New in St. Joseph and Around town (`SearchAtRest`).
//
//  Reference: Jesse's Search mockup v7 (claude.ai/artifact/Vqb74LLMXipRV8uhpefTo9) and
//  its five Figma frames, 2026-10-02. Row orders, names and labels follow the mockup.
//

import SwiftUI
import UIKit

/// One thing Search can show: a neighbour, a school or one of its activities, a business, a food
/// place, an event, a club or a park.
struct SearchItem: Identifiable, Hashable {
    /// Typed results break ties in this order under All (search-helpful 02; Schools first since school-search 01). A Town
    /// page or board, and News, are found only by typing (search-helpful 07).
    enum Kind: CaseIterable {
        case person, page, school, business, restaurant, coffee, event, news, club, park
    }

    /// Where its photo comes from.
    enum Photo: Hashable {
        /// A photo in `Resources/Images`, by base name.
        case bundled(String)
        /// One Block Party saved of the place (`public.place_photos`), drawn with its credit.
        case saved(PlacePicture)
        /// An Event's, as its Town card picks it: its own photo, else its place's with that credit.
        case card(FeedCardImageSource)

        /// A saved photo carries its credit wherever it shows (MEMORY.md, 2026-11-01).
        var credited: Bool {
            switch self {
            case .saved: true
            case .card(let source): source.attribution != nil
            case .bundled: false
            }
        }
    }

    let id: String
    let kind: Kind
    /// As shown: "Krewe", not "Krewe Restaurant".
    let name: String
    var sub: String? = nil
    var logo: SearchLogo? = nil
    var photo: Photo? = nil
    /// The heading it sits under on its filter: Parks or Trails, Festivals or Markets.
    var group: String? = nil
    var keywords: [String] = []
    /// Words that find it below anything named (search-helpful 04): a place's other Google kinds and the need words
    /// its name says ("plumber" for Piper's Plumbing), a park's features.
    var alsoFinds: [String] = []
    /// Its place on its row: the mockup's order first, then by name.
    var rank = Int.max
    /// What its business page shows (`BusinessPage`, like the Event page: Jesse, 2026-10-17):
    /// every photo Block Party saved of it, cover first, its street, its own words, its links.
    var photos: [PlacePicture] = []
    var street: String? = nil
    var about: String? = nil
    var links: [PlaceLink] = []
    var hours: PlaceHours? = nil
    /// A group opens onto its Group page (BP app rsvp-and-groups 05).
    var townGroup: TownGroup? = nil
    /// A place's `places.id`, which its page follows (BP app follows 02).
    var placeID: String? = nil
    /// A place's registry id (`places.entry_id`): its Events on its page are those found at it (place-pages 05).
    var entryId: String? = nil
    /// Its name over its page's photos (`public.place_names`): lettering, or its logo landing there.
    var nameArt: PlaceName? = nil
    /// An Event's Town card: it opens the Event page (five-tabs 04).
    var card: FeedCardItem? = nil
    /// A school, or one of its activities, opens the school's page (`TeamPage`, school-search 01).
    var team: Game.Team? = nil
    /// An activity's star follows it, as the school page's does (school-search 01); nil for anything else.
    var activity: FollowTarget? = nil
    /// An activity's next event, its day after the school's name (school-search 06): worked out as the row is
    /// drawn, so a Search left open overnight never says Today for yesterday.
    var next: EventWhen? = nil
    /// The Town's own page or its City's, and a City board's: each pushes its page (search-helpful 07).
    var page: TownPageKind? = nil
    var board: TownBoardRoute? = nil
    /// A Town feed News item: it opens as its Town card does (search-helpful 07).
    var news: TownNews? = nil
    /// `sub` already says an Event's when, as the row it sits on words it: Tomorrow's row says "7:30 PM" alone.
    var subIsWhen = false
    /// A Thin place taken out (`POI.thinAt`): typing finds it and its page opens, but no row, shelf or tile shows it.
    var takenOut = false

    /// The line under its name: `sub`, then an activity's next day ("Kennedy · Tomorrow"). An Event's
    /// time is worked out at `now`, as `SearchModel.events` first wrote it, so "In 20 min" ticks down to Now
    /// (BP app happening-now 07).
    func line(_ now: Date) -> String? {
        let when = kind == .event && !subIsWhen ? card.flatMap { YouCalendar.event(from: $0) }.map(SearchModel.eventLine(now: now)) : nil
        let parts = [when ?? sub, next.flatMap { Self.day($0, now: now) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// A result row's line, saying why it is there (search-helpful 08, Jesse's yes to the mock): an Event's when
    /// ("Tonight 7 PM") and its best reason, friends going ("Sam and Maria going"), else "12 Going" from
    /// `goingShown`, else its place; a place's kind and its hours ("Pizza · Opens 3:30 PM"); anything else `line`.
    func rowLine(_ now: Date) -> String? {
        guard kind == .event, let card else {
            let parts = [sub, hours?.status(at: now).map(Self.hoursWords), next.flatMap { Self.day($0, now: now) }]
                .compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
        let friends = card.friendsGoing.map(\.name)
        let reason = RSVPWords.friendsLine(friends, bar: true).map { $0 + " going" }
            ?? (card.goingCount >= Self.goingShown ? "\(card.goingCount) Going" : SearchModel.street(card.location))
        let parts = [Self.when(card, now: now), reason].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Fewer Going than this says nothing on a row: "1 Going" is no reason to look (picked).
    static let goingShown = 3

    /// An Event's when on its row: "Now", "In 20 min", "Today 10 AM", "Tonight 7 PM", "Tomorrow 6:30 PM",
    /// "Thu 6:30 PM", "Nov 28, 7 PM"; the day alone when it has no time. One that began before today and isn't a
    /// real happening says how long it runs, "Until Sat", as the map's bubble (Jesse, 2026-12-01, codebase-health-3 09).
    static func when(_ card: FeedCardItem, now: Date) -> String? {
        guard let when = card.when else { return nil }
        if card.isNow(at: now) { return FeedWhenLine.now.text }
        if when.stillOnFromBefore(now) { return "Until \(when.until(now))" }
        if let soon = card.startsIn(at: now) { return soon.text }
        guard let day = day(when, now: now) else { return nil }
        guard when.timed else { return day }
        return day + (day.contains(where: \.isNumber) ? ", " : " ") + Town.clock(when.start)
    }

    /// A place's hours on its row, Google Maps' words: "Open till 11 AM", "Closes soon · 9 PM", "Open 24 hours",
    /// and while it's shut when it opens next, "Opens 3:30 PM", "Opens Tue 4 PM", "Opens May 8".
    nonisolated static func hoursWords(_ status: PlaceHours.Status) -> String {
        switch status {
        case .closed(let opens, let weekday):
            "Opens " + (weekday.map { PlaceHours.shortDays[$0 - 1] + " " } ?? "") + PlaceHours.clock(opens)
        case .offSeason(let opens): "Opens " + PlaceHours.date(opens)
        case .open, .closesSoon, .always: PlaceHours.words(status)
        }
    }

    /// Open at `now`: its row's "Open" is green, never red when shut (Jesse's yes to the mock).
    func isOpen(_ now: Date) -> Bool {
        switch hours?.status(at: now) {
        case .open, .always: true
        default: false
        }
    }

    /// The photo its row shows: its own, else the first Block Party saved of the place. Credited photos too, their
    /// credit on the page they open (Jesse's yes, search-helpful 08).
    var rowPhoto: Photo? { photo ?? photos.first.map { .saved($0) } }

    /// An event's day from `now`, as the mock says it: "Today" ("Tonight" from 5 PM), "Tomorrow", the weekday within
    /// the week ("Fri"), else the date ("Nov 20"); nil once it's past.
    static func day(_ when: EventWhen, now: Date) -> String? {
        switch Town.days(from: now, to: when.start) {
        case ..<0: nil
        case 0, 1: when.dayWord(now)
        case 2..<7: Town.format(when.start, "EEE")
        default: Town.format(when.start, "MMMd")
        }
    }

    /// A school's id by its team's uuid: its crest on the row and its disc on Sports are one recent.
    static func schoolID(_ uuid: String) -> String { "s:\(uuid)" }

    /// A business or food place opens onto its own page of photos; the logo flies there (Jesse,
    /// 2026-10-04: restaurants and coffee open like logos). One with no logo yet flies its letter disc
    /// instead (Jesse, 2026-11-08, BP app place-pages: the directory is complete, logos follow).
    var opens: Bool { [.business, .restaurant, .coffee].contains(kind) }

    /// The photo Block Party saved that its card shows, which grows into its page when tapped.
    var cover: URL? {
        if case .saved(let picture) = photo { picture.url } else { nil }
    }

    /// The letter its disc shows while it has no logo: the first letter of its name, as a young team's.
    var initial: String { name.initial }

    /// The shadow its mark casts as it flies to its page: the logo's own hue, or the studio's neutral one.
    var markShadow: Color { logo?.shadow ?? Hue.hsl(Hue.searchStudioHue, 15, 18) }

    /// What kind of place it is, drawn where there is no logo and no photo.
    var glyph: String {
        switch kind {
        case .park: "tree"
        case .business: "storefront"
        case .coffee: "cup.and.saucer"
        case .restaurant: "fork.knife"
        case .club: "person.2"
        case .event: "calendar"
        case .page: "building.columns"
        case .news: "newspaper"
        default: "photo"
        }
    }
}

/// A business's logo as Search draws it: cut out and centred on a square by the logo
/// pipeline, and 3D for the ones the `logo-3d` skill has made and checked. The file lives in
/// Storage (`places/<town>/<place_id>/logo-<hash>.webp`) and `places.search_logo` points at
/// it with its hue and row order, both written by BP app's `logo3d.py publish`. Images load
/// through `POILogoCache`, so a logo is fetched once and kept on disk.
struct SearchLogo: Hashable {
    /// `places.search_logo` as stored.
    struct Row: Decodable, Hashable {
        let url: URL
        let hue: Double
        let chroma: Bool
        var d3: Bool? = nil
        var rank: Int? = nil
        var wall: Bool? = nil
        var lit: Bool? = nil
    }

    let placeId: String
    let url: URL
    let hue: Double
    /// A colourful logo; a black, white or grey one gets a nearly neutral backdrop.
    let chroma: Bool
    let is3D: Bool
    let rank: Int?
    /// Off the logo wall when another place shows the same logo there (Coborn's Pharmacy
    /// and Coborn's): it still opens from a search.
    let onWall: Bool
    /// Keeps the 3D look's tilt glow (`LogoShine`): a school's or a sports team's logo. Every other logo shows
    /// flat (Jesse, 2026-12-10: "I just want it for sports teams and schools"; BP app references/logos-flat).
    let lit: Bool

    init(placeId: String, row: Row) {
        self.placeId = placeId
        url = row.url
        hue = row.hue
        chroma = row.chroma
        is3D = row.d3 ?? false
        rank = row.rank
        onWall = row.wall ?? true
        lit = row.lit ?? false
    }

    /// The photo-shoot backdrop in the logo's own hue, light at the centre top where
    /// the light hits and a little deeper at the edges.
    var backdrop: [Color] { Self.backdrop(hue: hue, chroma: chroma) }

    /// The same for any logo's hue: an Organizer's page with no cover (business-accounts 08).
    static func backdrop(hue: Double, chroma: Bool) -> [Color] {
        let s: Double = chroma ? 30 : 9
        return [Hue.hsl(hue, s, 94), Hue.hsl(hue, s, 87), Hue.hsl(hue, max(5, s - 6), 76)]
    }

    /// The cast shadow's colour: a dark shade of the logo's hue, never grey.
    var shadow: Color { Self.shadow(hue: hue, chroma: chroma) }

    /// A dark shade of `hue` (degrees), nearly neutral for a black, white or grey logo: Search's and a game's team logos.
    static func shadow(hue: Double, chroma: Bool) -> Color { Hue.hsl(hue, chroma ? 30 : 10, 18) }
}

/// The filter pills: businesses, the schools' sports and events (BP app five-tabs 04, school-search 04), and right
/// after All the Event calendar (five-tabs 10).
/// Groups and people moved to the Friends tab, and the Parks pill went (BP app search-titles 01): typing still finds
/// all three under All.
enum SearchChip: CaseIterable, Hashable {
    case all, calendar, businesses, sports, schools, events

    var title: String {
        switch self {
        case .all: "All"
        case .calendar: "Event calendar"
        case .businesses: "Businesses"
        case .sports: "Sports"
        case .schools: "Schools"
        case .events: "Events"
        }
    }

    /// Sports and Schools wear the app's dark colours (school-search 04 and 10); every other pill the light ones.
    var isDark: Bool { self == .sports || self == .schools }

    var kind: SearchItem.Kind? {
        switch self {
        case .all, .calendar: nil
        case .businesses: .business
        case .sports, .schools: .school
        case .events: .event
        }
    }

    /// The sections a typed search shows under this pill. Businesses takes the food
    /// places too: a restaurant is a business to whoever is looking for one.
    var resultKinds: [SearchItem.Kind] {
        switch self {
        case .all: SearchItem.Kind.allCases
        case .businesses: [.business, .restaurant, .coffee]
        // Typed under the calendar, words find Events.
        case .calendar: [.event]
        default: kind.map { [$0] } ?? []
        }
    }
}

/// A recent search: something opened, or words typed and searched.
enum SearchRecent: Identifiable {
    case item(SearchItem)
    case query(String)

    var id: String {
        switch self {
        case .item(let item): item.id
        case .query(let words): SearchModel.queryID(words)
        }
    }
}

@MainActor @Observable
final class SearchModel {
    private(set) var places: [SearchItem] = []
    private(set) var placesLoaded = false
    /// Whether the saved photos have been read; until then a retry reads them again.
    private(set) var photosLoaded = false
    /// The last places and saved photos read, so a retry reads only what is missing.
    private var pois: [POI] = []
    private var savedPhotos: [String: [PlacePicture]]?
    /// Each place's name in its own lettering, by registry entry; read once, and none if it fails.
    private var names: [String: PlaceName] = [:]
    /// The Town's groups, in `get_groups`' order, and whether they have been read.
    private(set) var groups: [SearchItem] = []
    private(set) var groupsLoaded = false
    /// The Town feed's Events still to come, soonest first, and whether the feed has been read.
    private(set) var events: [SearchItem] = []
    private(set) var eventsLoaded = false
    /// The Town's schools in the row's order, then their activities (school-search 01), and whether they have been read.
    private(set) var schools: [SearchItem] = []
    private(set) var schoolsLoaded = false
    /// Each activity's next event by its id, read on its own so Search never waits for it.
    private var next: [String: EventWhen] = [:]
    private var nextLoaded = false
    /// Whose next days Search asks for: the Schools row's schools, then the town teams (school-search 13).
    private(set) var nextTeams = Town.searchSchools
    /// The same schools as the Schools chip's discs show them, colleges first (school-search 04, 10).
    private(set) var schoolDiscs: [SearchItem] = []
    /// The Sports chip's sports, this season's first, each with its teams from high school up (school-search 10).
    private(set) var sports: [SportShelf] = []
    /// The Event calendar's year of public Events in its order (BP app five-tabs 10), nil until the first read lands,
    /// and whether the last read failed. Kept across tab switches, as the rest is.
    private(set) var calendar: [DailyEvent]?
    private(set) var calendarFailed = false
    /// Today's games on the Sports page (BP app game-card 45), in the read's order; nil until a read lands. A read that
    /// fails keeps what's on screen.
    private(set) var games: [FeedCardItem]?
    /// Each game's level, by its card's id: 1 college (junior hockey too), 2 high school, 3 middle school.
    private(set) var gameLevels: [String: Int] = [:]
    /// The same Events by Town day, made once per read: the Friends tab's week (five-tabs 13).
    private(set) var calendarDays: [Date: [DailyEvent]]?
    /// The reader's order for the next 14 days' day cards (BP app feed-learns 24), read with the year; nil until it
    /// lands or when it can't be read, and those days keep the calendar's order.
    private(set) var calendarOrder: CalendarOrder?
    /// The same days, each with the Event whose photo its calendar circle shows first (`EventCalendar.photoFirst`,
    /// five-tabs 15), made once per read.
    private(set) var calendarPhotos: [Date: [DailyEvent]]?
    /// The Events still on each day after their first (`EventCalendar.stillOn`, data-audit 08), made once per read:
    /// the day card's "Still on" row.
    private(set) var calendarStillOn: [Date: [DailyEvent]] = [:]
    /// The day those photos were walked from.
    @ObservationIgnored private var photosDay: Date?
    /// Each place's Events by registry id, from the 1st of this month (place-pages 05): which of the calendar's
    /// Events its page shows. Read once per place per app open; a failed read shows no row.
    private(set) var placeEventIDs: [String: Set<String>] = [:]
    /// What typing finds beyond `items` (search-helpful 07): the Event calendar's Events the Town feed doesn't show,
    /// the Town feed's News, and the Town's two pages with the City's boards.
    private(set) var calendarOnly: [SearchItem] = []
    private(set) var news: [SearchItem] = []
    private(set) var pages: [SearchItem] = []
    private var pagesLoaded = false
    private var pagesTried = false
    private var calendarTried = false
    /// A calendar read is in flight: a place's page waits on it rather than start another (place-pages 05).
    @ObservationIgnored private var calendarReading = false
    @ObservationIgnored private var latestCalendar = 0
    /// The rows the calendar on screen was made from; nil after an account change, so the next read always lands.
    @ObservationIgnored private var calendarRows: [UpcomingEvent]?
    /// When the last calendar read landed, and for whom: the pill skips a read under a minute old (BP app
    /// launch-ready 32: Search had read it seconds before the pill read it again).
    @ObservationIgnored private var calendarRead: (at: Date, account: String?)?
    /// When the reader's order last landed: kept 5 minutes (launch-ready 32), until an account change.
    @ObservationIgnored private var orderReadAt: Date?
    /// The pill's window: a read under this old, with no Not interested or Mute since, is the one on screen.
    nonisolated static let calendarFresh: TimeInterval = 60
    /// How long the reader's order is kept.
    nonisolated static let orderKept: TimeInterval = 5 * 60
    /// What the tab was showing, kept across tab switches as Instagram keeps it.
    var chip = SearchChip.all
    var words = ""
    /// From the field's first tap until Cancel: Cancel shows, and so do the recents.
    var searching = false
    /// Ids, newest first: an item's id, or `q:` and the words.
    private(set) var recentIDs: [String]
    /// Neighbours for the typed words, asked of the server. Kept here, not on the page,
    /// which is rebuilt on every tab switch while the words stay.
    let people = NeighborSearch()

    private let defaults: UserDefaults
    /// Told the stars read, so an activity's star shows followed.
    private let actions: RealLifeActions?
    /// The session's Groups read (`GroupsModel`), which shows them here (`show(_:)`) as it lands.
    @ObservationIgnored var readGroups: () async -> Void = {}
    /// Every read goes through the session's one client (`AppSession`).
    private let api: CommunityAPI
    private let supabase: Supabase
    private var fixed = SearchModel.parks()
    static let recentsKey = "search.recents"
    static let recentsMax = 8

    init(supabase: Supabase, defaults: UserDefaults = .standard, actions: RealLifeActions? = nil) {
        api = CommunityAPI(supabase)
        self.supabase = supabase
        self.defaults = defaults
        self.actions = actions
        recentIDs = defaults.stringArray(forKey: Self.recentsKey) ?? Self.sampleRecents
    }

    var items: [SearchItem] { places + groups + events + schools + fixed }
    /// Everything typing finds: the rows, and what only typing finds (search-helpful 07).
    var searched: [SearchItem] { items + calendarOnly + news + pages }

    /// Reads the Town's places and the photos saved of them, together, so a card's photo never
    /// lands after its logo, and the Town's groups and schools beside them; tries again while the tab is open
    /// (2 s, 4 s, … 30 s apart) until all are in: offline, the rows wait as skeletons rather than
    /// vanish, and places read without their photos show their logos until a retry brings the photos.
    /// Reads the Event calendar on a visit to its pill and each new account, so a Not interested or Mute from the Town
    /// feed shows on the next visit; a read under a minute old with none since is the one on screen (`fresh`). The list on screen stays through a read and a failed one. Under DEBUG
    /// `-town-samples` it is You's invented Events, and `-town-offline` fails.
    /// `fresh`: the Event calendar's pill skips the read when the last one landed under `fresh` seconds ago for this
    /// account and nothing was said Not interested or muted since.
    func loadCalendar(fresh: TimeInterval? = nil, now: Date = .now) async {
        if let fresh, let last = calendarRead, calendarRows != nil, last.account == supabase.auth.userId,
           now.timeIntervalSince(last.at) < fresh, last.at > CommunityAPI.lastFeedChoice { return }
        calendarReading = true
        defer { calendarReading = false }
        latestCalendar += 1
        let mine = latestCalendar
        if calendar == nil { calendarFailed = false }
        do {
            // The order beside the year, so a day's rows come in already in it: in the year's own read when that comes in
            // parts and the order is over 5 minutes old (BP app launch-ready 32), else a small read beside it.
            let together = api.calendarInParts && keptOrder == nil
            async let alone = together ? nil : readCalendarOrder()
            let read = try await api.townCalendar(withOrder: together)
            var order = await alone
            if let ordered = read.order { order = ordered; orderReadAt = .now }
            else if together { order = await readCalendarOrder() }
            let rows = read.events
            guard mine == latestCalendar else { return }
            calendarFailed = false
            calendarRead = (.now, supabase.auth.userId)
            // Every read's order lands, even when the year's rows match the last read's (a new Interest, a friend's
            // Going), so Live and Over are told by this read's time, never an older one's.
            if let order { calendarOrder = order }
            // The same year as on screen: nothing to redraw. Re-reading it on every visit to the pill
            // froze the calendar for a fifth of a second a moment after it opened (BP app tab-lag 02). A new day
            // walks the photos again from it, so the calendar's today matches the week's (five-tabs 15's review).
            guard calendar == nil || rows != calendarRows
                    || photosDay != EventCalendar.calendar.startOfDay(for: .now) else { return }
            calendarRows = rows
            show(calendar: rows.compactMap(YouCalendar.event(from:)))
        } catch {
            // Leaving the pill mid-read cancels it; that says nothing about the network.
            guard mine == latestCalendar, !Task.isCancelled, !(error is CancellationError) else { return }
            calendarFailed = true
        }
    }

    /// Reads today's games again, on every visit to the Sports page.
    func loadGames() async {
        // A failed first read folds the row away rather than leave its loading chips up for the visit.
        guard let rows = try? await api.getDayGames() else { if games == nil { games = [] }; return }
        let shown = rows.compactMap { row in YouCalendar.event(from: row.event).map { ($0.item, row.level) } }
            .filter { $0.0.game != nil }
        gameLevels = Dictionary(shown.map { ($0.0.id, $0.1) }, uniquingKeysWith: { first, _ in first })
        games = shown.map(\.0)
    }

    /// A place's page's Events (place-pages 05): the Event calendar, read here when Search hasn't yet, and the
    /// place's Event ids.
    func loadPlaceEvents(_ entry: String) async {
        // Both at once. Never a second calendar read over Search's own: a newer read drops the one in flight.
        let needsCalendar = calendar == nil && !calendarReading
        async let calendarRead: Void = needsCalendar ? loadCalendar() : ()
        guard placeEventIDs[entry] == nil else { return await calendarRead }
        let first = Town.day(EventCalendar.month(of: Date()))
        let ids = try? await api.getPlaceEventIDs(entry, from: first)
        await calendarRead
        if let ids { placeEventIDs[entry] = ids }
    }

    /// The order on screen while it is under 5 minutes old (`orderKept`).
    private var keptOrder: CalendarOrder? {
        guard let orderReadAt, Date.now.timeIntervalSince(orderReadAt) < Self.orderKept else { return nil }
        return calendarOrder
    }

    /// The reader's day order (`calendarOrder`); nil when it can't be read. Under DEBUG's samples, none: their days keep
    /// the calendar's order.
    private func readCalendarOrder() async -> CalendarOrder? {
        #if DEBUG
        if supabase.mode != .live { return nil }
        #endif
        if let keptOrder { return keptOrder }
        let order = try? await api.getCalendarOrder()
        if order != nil { orderReadAt = .now }
        return order
    }

    /// Typing finds what loads here, so the Event calendar and the Town's pages are read with the rest, before the first
    /// letter is typed, and tried again with it (search-helpful 07).
    func load() async {
        var wait = 2.0
        var done: Bool { placesLoaded && photosLoaded && groupsLoaded && schoolsLoaded && nextLoaded && pagesLoaded && calendar != nil }
        while !done && !Task.isCancelled {
            let needPlaces = !placesLoaded, needPhotos = !photosLoaded, needGroups = !groupsLoaded
            let needSchools = !schoolsLoaded, needNext = !nextLoaded, needPages = !pagesLoaded, needCalendar = calendar == nil
            async let readCalendar: Void = needCalendar ? await loadCalendar() : ()
            async let readTown = needPages ? try? await api.searchPage(.town) : nil
            async let readCity = needPages ? try? await api.searchPage(.city) : nil
            async let readPlaces = needPlaces ? try? await api.getPlaces() : nil
            async let readPhotos = needPhotos ? try? await api.getPlacePhotos() : nil
            async let groupsRead: Void = needGroups ? await readGroups() : ()
            async let readNames = needPlaces ? try? await api.getPlaceNames() : nil
            async let readSchools = needSchools ? try? await api.schoolsAndActivities() : nil
            if let newSchools = await readSchools { show(schools: newSchools.schools, activities: newSchools.activities) }
            // The town teams come with the schools (school-search 13), so their next days are asked once those are in.
            let askNext = needNext && schoolsLoaded, nextTeams = nextTeams
            async let readNext = askNext ? try? await api.activitiesNext(teams: nextTeams) : nil
            let (newPlaces, newPhotos, _) = await (readPlaces, readPhotos, groupsRead)
            if let newNames = await readNames { names = newNames }
            if let newPlaces { pois = newPlaces }
            if let newPhotos { savedPhotos = newPhotos }
            if newPlaces != nil || (newPhotos != nil && placesLoaded) { show(pois, photos: savedPhotos) }
            if needPages, case let (town?, city?) = await (readTown, readCity) { show(town: town, city: city) }
            pagesTried = true
            await readCalendar
            calendarTried = true
            // Last, so nothing above waits for it.
            if let newNext = await readNext { show(next: newNext) }
            if done { return }
            try? await Task.sleep(for: .seconds(wait))
            wait = min(wait * 2, 30)
        }
    }

    /// The Places read again: a page an owner just added (business-accounts 05) opens from See your page.
    func reloadPlaces() async {
        guard let newPlaces = try? await api.getPlaces() else { return }
        pois = newPlaces
        show(pois, photos: savedPhotos)
    }

    /// `photos` by registry entry; nil when they couldn't be read.
    func show(_ pois: [POI], photos: [String: [PlacePicture]]? = [:]) {
        places = Self.places(from: pois, photos: photos ?? [:], names: names)
        fixed = Self.parks(photos: photos ?? [:])
        placesLoaded = true
        photosLoaded = photos != nil
        let logos = places.compactMap(\.logo?.url)
        POILogoCache.shared.prefetch(logos)
        Task { await LogoReveal.shared.open(after: logos) }
    }

    /// The Groups' list, each time it changes (`GroupsModel.onChange`).
    func show(_ groups: [TownGroup]) {
        self.groups = Self.groups(from: groups)
        groupsLoaded = true
    }

    /// The Town feed's cards once it has read them (nil before): Search's Events. The Town feed
    /// already leaves out what you hid or muted.
    func show(events cards: [FeedCardItem]?, now: Date = .now) {
        guard let cards else { return }
        // Search opens again on every visit to its tab: the same cards within the minute are already
        // shown, and working them out again froze the tab switch (tab-lag, 2026-11-16).
        if let last = lastShown, last.cards == cards, now.timeIntervalSince(last.at) < 60 { return }
        lastShown = (cards, now)
        events = Self.events(from: cards, now: now)
        eventsLoaded = true
        findCalendar(now: now)
    }

    @ObservationIgnored private var lastShown: (cards: [FeedCardItem], at: Date)?

    /// The Event calendar's year of public Events in its order (`loadCalendar`).
    /// Another account, or none: the calendar's cards let the last one's friends Going go at once, before this
    /// account's read lands or when it fails (BP app game-card 42: Friends are going reads them). A read the last one
    /// sent never lands, and this one's lands even when its rows match the last one's (BP app codebase-health-3 23).
    func accountChanged() {
        latestCalendar += 1
        calendarRows = nil
        // The last account's order is theirs: time order until this one's lands.
        calendarOrder = nil
        orderReadAt = nil
        calendarRead = nil
        guard let calendar else { return }
        show(calendar: calendar.map { var event = $0; event.item.friendsGoing = []; return event })
    }

    func show(calendar events: [DailyEvent], now: Date = .now) {
        let ordered = EventCalendar.ordered(events)
        calendar = ordered
        calendarDays = YouCalendar.byDay(ordered)
        photosDay = EventCalendar.calendar.startOfDay(for: now)
        calendarPhotos = calendarDays.map { EventCalendar.photoFirst($0, today: photosDay ?? now) }
        calendarStillOn = EventCalendar.stillOn(ordered, from: EventCalendar.month(of: now))
        findCalendar(now: now)
    }

    /// The calendar's Events typing finds beside the Town feed's: one row per title and host, its soonest date (a
    /// play's four nights, a weekly class), and none the Town feed already shows (search-helpful 07).
    private func findCalendar(now: Date) {
        func key(_ item: SearchItem) -> String { item.name.lowercased() + "|" + (item.card?.hostName ?? "") }
        var seen = Set(events.map(key)), shown = Set(events.map(\.id))
        calendarOnly = Self.events(from: calendar?.map(\.item) ?? [], now: now)
            .filter { !shown.contains($0.id) && seen.insert(key($0)).inserted }
    }

    /// The Town feed's News (search-helpful 07), found by its headline and its place's name: its place's logo, else
    /// what kind of thing it is.
    func show(news: [TownNews]) {
        self.news = news.map { news in
            SearchItem(id: "n:\(news.id)", kind: .news, name: news.headline, sub: "News · \(news.place)",
                       logo: news.picture.flatMap { $0.kind == .logo ? FeedCardImageSource.placeLogo($0).logo : nil },
                       keywords: ["news"], news: news)
        }
    }

    /// The Town's own page and its City's, then the City's boards (search-helpful 07). The City also answers the
    /// words people use for City Hall.
    func show(town: TownPageInfo, city: TownPageInfo) {
        let cityLogo = city.pictureKind == "logo" ? city.picture.flatMap(URL.init(string:))
            .flatMap { FeedCardImageSource.placeLogo(PlacePicture(url: $0, kind: .logo)).logo } : nil
        pages = [
            SearchItem(id: "t:town", kind: .page, name: town.name, sub: town.kind,
                       photo: TownPageKind.town.photo.map { .bundled($0.name) },
                       keywords: ["st joseph", "st joe", "saint joseph"], page: .town),
            SearchItem(id: "t:city", kind: .page, name: city.name, sub: city.kind, logo: cityLogo,
                       photo: cityLogo == nil ? TownPageKind.city.photo.map { .bundled($0.name) } : nil,
                       keywords: ["city hall", "city government", "government", "city"], page: .city),
        ] + city.boards.map { board in
            SearchItem(id: "b:\(board.id)", kind: .page, name: board.name, sub: city.name,
                       board: TownBoardRoute(board: board, city: city.name))
        }
        pagesLoaded = true
    }

    /// The Town's schools and town teams (`teams.local`) and the activities each lists: the row's crests in
    /// `Town.searchSchools`' order, Kennedy first, and each activity after them under its school's place, in the
    /// school's own order, then the town teams' (school-search 12).
    func show(schools: [LocalSchool], activities: [SchoolActivity], now: Date = .now) {
        self.schools = Self.schools(schools, activities: activities).map(withNext)
        schoolDiscs = Self.schoolDiscs(schools, rows: self.schools)
        let levels = Dictionary(schools.map { ($0.uuid, Self.level($0)) }, uniquingKeysWith: { a, _ in a })
        let towns = Dictionary(schools.compactMap { school in school.town.map { (school.uuid, $0) } },
                               uniquingKeysWith: { a, _ in a })
        sports = LocalSports.shelves(self.schools, level: { levels[$0] }, town: { towns[$0] }, now: now)
        nextTeams = Town.searchSchools + schools.filter { $0.town != nil }.map(\.id)
        schoolsLoaded = true
        POILogoCache.shared.prefetch(schools.compactMap(\.crest?.url))
    }

    /// A local team as Search has it, for its page: its logo and colours, and a town team's one sport (inside-cards 33,
    /// school-search 13). One Search hasn't read stays as it came.
    func asSearchHasIt(_ team: Game.Team) -> Game.Team {
        schools.lazy.compactMap(\.team).first { $0.id == team.id } ?? team
    }

    /// Each activity's next event (school-search 06), on its row whenever the schools arrive.
    func show(next rows: [ActivityNext]) {
        next = Dictionary(rows.compactMap { row in EventWhen(date: row.date, time: row.time, endAt: nil).map { (row.id, $0) } },
                          uniquingKeysWith: { a, _ in a })
        nextLoaded = true
        schools = schools.map(withNext)
    }

    private func withNext(_ item: SearchItem) -> SearchItem {
        guard let id = item.activity?.id else { return item }
        var item = item
        item.next = next[id]
        return item
    }

    /// Which activities you follow, so a typed activity's star says so (school-search 01): each account's own,
    /// read on each visit to Search. A failed read, or no account, leaves the stars as they were.
    func readStars() async {
        guard let ids = try? await api.followedActivities() else { return }
        actions?.read(following: ids.map { FollowTarget(type: .activity, id: $0) })
    }

    // MARK: Rows

    /// One kind's row, in order. Businesses show only with a logo: the row is logos, each
    /// shown once. Schools show their crests, not their activities. A Thin place taken out is in none.
    func row(_ kind: SearchItem.Kind) -> [SearchItem] {
        Self.ordered(items.filter { Self.inRow($0, kind) })
    }

    private static func inRow(_ item: SearchItem, _ kind: SearchItem.Kind) -> Bool {
        item.kind == kind && (kind != .business || item.logo?.onWall != false) && item.activity == nil && !item.takenOut
    }

    /// Whether a kind's row is still waiting on Supabase.
    /// What only typing finds under this pill is on its first read (search-helpful 07): No match waits for it, as for
    /// the rows. Only the first: a failed read says No match while its retries go on, and never flickers.
    func findsMoreSoon(in chip: SearchChip) -> Bool {
        (!pagesTried && chip.resultKinds.contains(.page)) || (!calendarTried && chip.resultKinds.contains(.event))
    }

    func isLoading(_ kind: SearchItem.Kind) -> Bool {
        (!placesLoaded && [.business, .restaurant, .coffee].contains(kind)) || (!groupsLoaded && kind == .club)
            || (!eventsLoaded && kind == .event) || (!schoolsLoaded && kind == .school)
    }

    /// The pills worth showing: All, and every filter with something behind it.
    var chips: [SearchChip] {
        // Only whether a row has anything: sorting every row to ask cost a tab switch a fifth of a second (tab-lag).
        let all = items
        return SearchChip.allCases.filter { chip in
            guard let kind = chip.kind else { return true }
            return isLoading(kind) || all.contains { Self.inRow($0, kind) }
        }
    }

    // MARK: Typed search

    /// What a school's activity loses against a Place, Event or Group named the same (search-helpful 02).
    static let activityDiscount = 250.0
    /// Most activities shown when another section matched too; Sports, or activities alone, show every one.
    static let activitiesMax = 3
    /// The last words' section order, so a section that loads late joins at the end, never jumps in above.
    @ObservationIgnored private var sectionOrder: (key: String, kinds: [SearchItem.Kind]) = ("", [])

    /// Results for typed words, section by section, the section with the best match first (search-helpful 02);
    /// the mockup's order only breaks ties, and People come after, as they arrive. Matching is the app's own
    /// reference-aware search (`TownSearch`): a row found only with a typo shows only when nothing on the pill
    /// matched without one. An Event's host and place, and a Group's place, find it below anything named. A school's
    /// activity is found by its own name, never its school's, counts for less, and sits after the schools named
    /// (school-search 01), the closest match first, then its school's place in the row: Kennedy's first.
    func results(for words: String, in chip: SearchChip, now: Date = .now) -> [(kind: SearchItem.Kind, items: [SearchItem])] {
        ranked(words, in: chip, now: now).sections.map { ($0.kind, $0.hits.map(\.item)) }
    }

    /// Every match in one list, best first, as typed results show them (search-helpful 03): the sections' rows
    /// merged by score, the same score keeping `results`' order; a section that loaded after these words were
    /// typed stays at the end, so nothing jumps in above the finger. `sticky` false only asks, for the no-match
    /// page's chips, and leaves the remembered order alone.
    func matches(for words: String, in chip: SearchChip, sticky: Bool = true, now: Date = .now) -> [SearchItem] {
        let (sections, late) = ranked(words, in: chip, sticky: sticky, now: now)
        var settled: [(hit: Hit, section: Int, at: Int)] = []
        for (s, section) in sections.dropLast(late).enumerated() {
            for (at, hit) in section.hits.enumerated() { settled.append((hit, s, at)) }
        }
        settled.sort { a, b in
            a.hit.score != b.hit.score ? a.hit.score > b.hit.score : (a.section, a.at) < (b.section, b.at)
        }
        return settled.map(\.hit.item) + sections.suffix(late).flatMap { $0.hits.map(\.item) }
    }

    /// A row found by the words, with what it scored.
    private struct Hit {
        let item: SearchItem
        let score: Double
    }

    /// The rows of one kind, best first.
    private struct Section {
        let kind: SearchItem.Kind
        var hits: [Hit]
        var best: Double { hits.map(\.score).max() ?? 0 }
    }

    /// `results`' sections with each row's score, and how many at the end loaded after the words were typed.
    private func ranked(_ words: String, in chip: SearchChip, sticky: Bool = true,
                        now: Date = .now) -> (sections: [Section], late: Int) {
        let q = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return ([], 0) }
        // Time words on a pill that shows Events, "open now" on one that shows places (search-helpful 06).
        let read = TimeWords.read(q, now: now, calendar: Town.calendar)
        let hours = chip.resultKinds.contains(.event) ? read.hours : nil
        let openNow = read.openNow && chip.resultKinds.contains(.business)
        let picked = hours != nil || openNow
        // Only what the time words pick: the Events in their hours, or the places open now.
        func pick(_ item: SearchItem) -> SearchItem? {
            if let hours {
                guard let when = item.card?.when, TimeWords.fits(start: when.start, end: when.end, timed: when.timed,
                                                                 in: hours, now: now, calendar: Town.calendar)
                else { return nil }
                return item
            }
            guard let status = item.hours?.status(at: now) else { return nil }
            // Its row already says how long it's open (search-helpful 08).
            switch status {
            case .open, .closesSoon, .always: return item
            case .closed, .offSeason: return nil
            }
        }
        // Each try in turn until one finds something: what the time words pick (every one, when no other words are
        // left), then the words as typed, then the words without their time ("live music" on another night). Filler
        // words out, a row keeps the better of the words as typed and the words left ("Best Western").
        let tries: [(pick: Bool, words: [String])] = !picked ? [(false, read.took && !read.words.isEmpty ? [q, read.words] : [q])]
            : read.words.isEmpty ? [(true, [])] : [(true, [read.words]), (false, [q]), (false, [read.words])]
        var scored: [(hit: Hit, raw: Double)] = []
        for attempt in tries where scored.isEmpty {
            for item in searched where chip.resultKinds.contains(item.kind) {
                guard let item = attempt.pick ? pick(item) : item else { continue }
                let found = [item.card?.hostName, item.card?.location, item.townGroup?.location].compactMap { $0 }
                let extra = (item.activity == nil ? [item.sub ?? ""] : []) + found + item.alsoFinds
                // Picked with nothing else typed: Events soonest, all-day ones after the timed (as the resting row
                // has them), and food and coffee before other places.
                let raw = attempt.words.isEmpty
                    ? (item.kind == .business || item.card?.when?.timed == false ? 500 : 501)
                    : attempt.words.compactMap { TownSearch.score($0, name: item.name, extra: extra, aliases: item.keywords) }.max()
                guard let raw else { continue }
                scored.append((Hit(item: item, score: item.activity == nil ? raw : raw - Self.activityDiscount), raw))
            }
        }
        if scored.contains(where: { $0.raw >= TownSearch.typoCeiling }) { scored.removeAll { $0.raw < TownSearch.typoCeiling } }
        var sections: [Section] = chip.resultKinds.compactMap { kind in
            let hits = scored.map(\.hit).filter { $0.item.kind == kind }
                .sorted { a, b in
                    let (x, y) = (a.item.activity != nil, b.item.activity != nil)
                    if x != y { return y }
                    // Activities of one score keep their row's order, Kennedy's first; Events of one score the soonest
                    // first, the Town feed's and the calendar's together (search-helpful 06).
                    if x && a.score == b.score { return a.item.rank < b.item.rank }
                    if kind == .event && a.score == b.score, let s = a.item.card?.when?.start, let t = b.item.card?.when?.start,
                       s != t { return s < t }
                    return a.score > b.score
                }
            return hits.isEmpty ? nil : Section(kind: kind, hits: hits)
        }
        if sections.contains(where: { $0.kind != .school }), let i = sections.firstIndex(where: { $0.kind == .school }) {
            let hits = sections[i].hits
            sections[i].hits = hits.filter { $0.item.activity == nil } + hits.filter { $0.item.activity != nil }.prefix(Self.activitiesMax)
        }
        // Stable: ties keep the mockup's order, which `sections` is already in.
        var kinds = sections.enumerated().sorted { a, b in
            a.element.best != b.element.best ? a.element.best > b.element.best : a.offset < b.offset
        }.map(\.element.kind)
        let key = "\(chip)|\(q)"
        var late = 0
        if sectionOrder.key == key {
            let kept = sectionOrder.kinds.filter { kinds.contains($0) }
            late = kinds.count - kept.count
            kinds = kept + kinds.filter { !kept.contains($0) }
        }
        if sticky { sectionOrder = (key, kinds) }
        return (kinds.compactMap { kind in sections.first { $0.kind == kind } }, late)
    }

    /// What the empty field offers above Recent under All, each typing its words (search-helpful 03; Nextdoor's
    /// Trending chips), the time words first (search-helpful 06).
    static let tryWords = ["Tonight", "This weekend", "Coffee", "Pizza", "Live music", "Kids"]

    /// The Try words the empty field shows: a time word only while it finds something ("Tonight" after the night's
    /// last Event would open a no-match page).
    func trying(now: Date = .now) -> [String] {
        Self.tryWords.filter { words in
            TimeWords.read(words, now: now, calendar: Town.calendar).hours == nil
                || !matches(for: words, in: .all, sticky: false, now: now).isEmpty
        }
    }

    /// The no-match page's chips: the Try words that find something on this pill, 3 at most.
    func nearby(in chip: SearchChip, now: Date = .now) -> [String] {
        Array(Self.tryWords.filter { !matches(for: $0, in: chip, sticky: false, now: now).isEmpty }.prefix(3))
    }

    /// The no-match page's shelf: the Events of the next seven days, soonest first.
    var thisWeek: [SearchItem] { row(.event).filter { $0.group != "Later" } }

    // MARK: Recents

    /// The recents a tap on the empty field shows under a pill: on Sports and Schools only the schools and activities
    /// opened there or under All (the run's review), on every other pill all of them.
    func recents(in chip: SearchChip) -> [SearchRecent] {
        guard chip.kind == .school else { return recents }
        return recents.filter {
            if case .item(let item) = $0 { item.kind == .school } else { false }
        }
    }

    var recents: [SearchRecent] {
        let byID = Dictionary(searched.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return recentIDs.compactMap { id in
            if id.hasPrefix("q:") { return .query(String(id.dropFirst(2))) }
            return byID[id].map { .item($0) }
        }
    }

    /// A place by its `places.id`, as its page opens; nil for one Search hasn't read yet. The Town feed's
    /// places to try are drawn from here (town-feed 23).
    func place(_ id: String) -> SearchItem? {
        places.first { $0.placeID == id && $0.opens }
    }

    func remember(_ id: String) {
        recentIDs = Array(([id] + recentIDs.filter { $0 != id }).prefix(Self.recentsMax))
        defaults.set(recentIDs, forKey: Self.recentsKey)
    }

    func forget(_ id: String) {
        recentIDs.removeAll { $0 == id }
        defaults.set(recentIDs, forKey: Self.recentsKey)
    }

    static func queryID(_ words: String) -> String {
        "q:" + words.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    // MARK: Building items

    static func ordered(_ items: [SearchItem]) -> [SearchItem] {
        items.sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }
    }

    static let coffeeTypes: Set<String> = ["coffee_shop", "cafe", "bakery"]

    /// `photos`: what Block Party saved of each place, by registry entry (`places.entry_id`). A
    /// food card shows the cover; a business shows its logo on the row, its photos on its page. A
    /// city park's row (place-pages 01) is left out here: Search already shows the park from
    /// `CityParks`, with its photo and features, so it isn't listed twice.
    static func places(from pois: [POI], photos: [String: [PlacePicture]] = [:],
                       names: [String: PlaceName] = [:]) -> [SearchItem] {
        pois.filter { poi in !CityParks.all.contains { $0.id == poi.entryId } }.map { poi in
            let key = poi.placeId ?? poi.id
            let logo = poi.searchLogo.map { SearchLogo(placeId: key, row: $0) }
            let type = poi.primaryType ?? ""
            let kind: SearchItem.Kind = poi.family == .business ? .business
                : coffeeTypes.contains(type) ? .coffee : .restaurant
            let saved = poi.entryId.flatMap { photos[$0] } ?? []
            // The place's own word, else Google's type in a neighbour's words, which still finds it (search-helpful 09).
            let typeWord = label(type)
            return SearchItem(id: "p:\(key)", kind: kind, name: shown(poi.name), sub: poi.category ?? typeWord,
                              logo: logo,
                              photo: kind == .business ? nil : saved.first.map { .saved($0) },
                              // Someone looking for a brewery wants a cidery too.
                              // What people type for what it is ("gas" for a fuel station, search-helpful 04).
                              keywords: [type.replacingOccurrences(of: "_", with: " ")] + (type == "cidery" ? ["brewery"] : [])
                                  + NeedWords.typed([type]),
                              alsoFinds: NeedWords.typed(poi.types.filter { $0 != type }) + NeedWords.named(poi.name)
                                  + [typeWord].compactMap { $0 },
                              rank: logo?.rank ?? .max, photos: saved, street: street(poi.address),
                              about: nonempty(poi.about), links: poi.links ?? [],
                              hours: poi.hours.flatMap { $0.days.allSatisfy(\.isEmpty) ? nil : $0 }, placeID: poi.id,
                              entryId: poi.entryId,
                              nameArt: poi.entryId.flatMap { names[$0] }, takenOut: poi.thinAt != nil)
        }
    }

    /// An address's first part, its street: "21 1st Ave NW" of "21 1st Ave NW, St. Joseph, MN 56374".
    static func street(_ address: String?) -> String? {
        nonempty(address?.split(separator: ",", maxSplits: 1).first.map(String.init))
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// The name on a card: the mockup drops what only repeats the kind of place.
    /// "& Company" is part of a name ("Hudson & Company", "Hansen & Company Woodworks"): kept whole.
    static func shown(_ name: String) -> String {
        [" | Italian", " - \(Town.everyday)", " Company", " Restaurant"].reduce(name) { name, cut in
            cut == " Company" && (name.contains("& Company") || name.contains(" and Company"))
                ? name : name.replacingOccurrences(of: cut, with: "")
        }
    }

    /// The line under a place's name when it has no word of its own (`POI.category`, search-helpful 09): Google's
    /// place type in the words a neighbour would say, every type a live place had on 2026-11-18 (backlog 20).
    /// Google's catch-alls name nothing ("Point of interest", "Professional service"), so they get no line. A type
    /// new since then reads as itself ("print_shop" is "Print shop").
    static func label(_ type: String) -> String? {
        if let hit = kindWords[type] { return hit.isEmpty ? nil : hit }
        guard let first = type.first else { return nil }
        return first.uppercased() + type.dropFirst().replacingOccurrences(of: "_", with: " ")
    }

    /// Every kind by its words, once each, for Add your business's category search (business-accounts 05): the first
    /// key in order where two keys share words ("Florist" is `florist`).
    static let categories: [(key: String, word: String)] = {
        var seen = Set<String>()
        return kindWords.sorted { $0.key < $1.key }.compactMap { key, word in
            word.isEmpty || !seen.insert(word).inserted ? nil : (key, word)
        }.sorted { $0.word < $1.word }
    }()

    private static let kindWords: [String: String] = [
        // Food and drink
        "restaurant": "Restaurant", "cajun_restaurant": "Cajun", "italian_restaurant": "Italian",
        "chinese_restaurant": "Chinese", "pizza_restaurant": "Pizza", "sandwich_shop": "Deli", "fast_food": "Fast food",
        "bar_and_grill": "Bar & grill", "bar": "Bar", "brewery": "Brewery", "cidery": "Cidery",
        "ice_cream_shop": "Ice cream", "coffee_shop": "Coffee shop", "bakery": "Bakery", "butcher_shop": "Butcher",
        "food_and_beverage_store": "Food & drink", "grocery_store": "Grocery", "health_food_store": "Health food",
        "liquor_store": "Liquor store", "market": "Market", "food_bank": "Food bank",
        // Shops
        "store": "Shop", "specialty_store": "Shop", "shopping": "Shop", "variety_store": "Variety store",
        "clothing_store": "Clothing", "fashion_and_apparel_store": "Clothing", "gift_shop": "Gift shop",
        "florist": "Florist", "flowers_and_gifts_store": "Florist", "second_hand_store": "Thrift store",
        "electronics_store": "Electronics", "home_goods_store": "Home goods", "pharmacy": "Pharmacy",
        "hardware_store": "Hardware store", "hardware_home_and_garden_store": "Hardware store",
        "home_improvement_store": "Home improvement", "garden_center": "Garden center",
        // Cars
        "auto_dealer": "Car dealer", "vehicle_dealer": "Car dealer", "car_repair": "Auto repair",
        "automotive_service": "Auto service", "vehicle_parts_store": "Auto parts", "car_parts": "Auto parts",
        "fuel": "Gas station",
        // Hair, beauty and health
        "hair_salon": "Hair salon", "barber_shop": "Barber", "beauty_salon": "Beauty salon", "nail_salon": "Nail salon",
        "personal_or_beauty_service": "Beauty & wellness", "spa": "Spa", "massage": "Massage", "wellness_service": "Wellness",
        "complementary_and_alternative_medicine": "Wellness", "yoga_studio": "Yoga", "gym": "Gym",
        "sport_or_fitness_facility": "Fitness", "doctor": "Doctor", "dentist": "Dentist",
        "chiropractor": "Chiropractor", "medical_service": "Medical", "behavioral_or_mental_health_clinic": "Counseling",
        "veterinary_care": "Vet", "animal_or_pet_service": "Pet care",
        // Services
        "home_service": "Home services", "general_contractor": "Contractor",
        "building_or_construction_service": "Construction", "laundry_service": "Laundry", "moving_company": "Movers",
        "storage_facility": "Storage", "rental_service": "Rentals", "event_or_party_service": "Party services",
        "family_service": "Family services", "social_or_community_service": "Community services",
        "day_care_center": "Child care", "senior_living_facility": "Senior living", "apartment": "Apartments",
        "lodging": "Lodging", "bed_and_breakfast": "Bed & breakfast", "travel_service": "Travel agency",
        "travel_and_transportation": "Transportation", "b2b_transportation_and_storage_service": "Transportation",
        "media_service": "Media", "marketing_agency": "Marketing",
        // Money, law and offices
        "bank": "Bank", "finance": "Finance", "financial_service": "Finance", "financial_advisor": "Financial advisor",
        "accounting": "Accountant", "insurance_agency": "Insurance", "real_estate_agency": "Real estate",
        "real_estate_service": "Real estate", "attorney_or_law_firm": "Lawyer", "legal_service": "Lawyer",
        "b2b_service": "Business services",
        "b2b_office_and_professional_service": "Business services", "manufacturer": "Manufacturer",
        "supplier_or_distributor": "Supplier", "agricultural_service": "Farm services", "farm": "Farm",
        // Town
        "park": "Park", "dog_park": "Dog park", "zoo": "Zoo", "sports_complex": "Sports complex",
        "sports_and_recreation": "Recreation", "sports_club": "Sports club", "historic_site": "Historic site",
        "monument": "Historic site", "museum": "Museum", "art_gallery": "Art gallery", "art_studio": "Art studio",
        "library": "Library", "church": "Church", "catholic_church": "Church", "christian_place_of_worship": "Church",
        "religious_organization": "Church", "school": "School", "elementary_school": "Elementary school",
        "place_of_learning": "School", "education": "School", "college": "College", "school_district": "School district",
        "city_hall": "City hall", "government_office": "Government office", "post_office": "Post office",
        "police": "Police", "water_utility_provider": "Utility", "military_site": "Military",
        // Catch-alls: no line
        "point_of_interest": "", "technical_service": "", "professional_service": "", "professional_services": "",
    ]

    /// The city's parks, and the trails the app has a bundled photo of. A park's photo is one
    /// Block Party saved of it (by the park's id, BP app place-photos 04), else its bundled
    /// one; with neither, Search shows what kind of place it is (Jesse, 2026-10-17).
    static func parks(photos: [String: [PlacePicture]] = [:]) -> [SearchItem] {
        let parks = CityParks.all.map { park in
            let photo: SearchItem.Photo? = photos[park.id]?.first.map { .saved($0) }
                ?? KnownLocalPhoto.name(forTitle: park.title).map { .bundled($0) }
            return SearchItem(id: "k:\(park.id)", kind: .park, name: park.title, sub: "Park", photo: photo,
                              group: "Parks", keywords: ["park"] + park.features,
                              alsoFinds: NeedWords.named(park.features.joined(separator: " ")))
        }
        let trails = Town.trails
            .map { name, photo in
                SearchItem(id: "k:\(name)", kind: .park, name: name, sub: "Trail", photo: .bundled(photo),
                           group: "Trails", keywords: ["trail", "walk", "hike", "hiking"])
            }
        return ranked(parks + trails)
    }

    /// The Town's groups as Search shows them, in the server's order: the cover photo, else the logo on
    /// its backdrop, else what kind of thing it is.
    static func groups(from groups: [TownGroup]) -> [SearchItem] {
        ranked(groups.map { group in
            SearchItem(id: "g:\(group.id)", kind: .club, name: group.name, sub: group.kind,
                       logo: group.photos.isEmpty ? group.logo.flatMap { FeedCardImageSource($0).logo } : nil,
                       photo: group.photos.first.map { .saved($0) },
                       keywords: ["group"] + [group.kind].compactMap { $0 },   // its place finds it lower (`results`)
                       townGroup: group)
        })
    }

    /// The schools `Town.searchSchools` names, in its order, each opening its page; then every activity they list,
    /// ranked after them by its school's place and the school's own order, found by its own name only.
    static func schools(_ schools: [LocalSchool], activities: [SchoolActivity]) -> [SearchItem] {
        let shown = Town.searchSchools.compactMap { id in schools.first { $0.id == id } }
        let rows = shown.enumerated().map { i, school in
            SearchItem(id: SearchItem.schoolID(school.uuid), kind: .school, name: school.schoolName ?? school.name, sub: school.nickname,
                       logo: school.crest,
                       keywords: [school.shortName, school.nickname].compactMap { $0 } + (school.aliases ?? []),
                       rank: i, team: Game.Team(school: school))
        }
        let byID = Dictionary(zip(shown.map(\.id), rows), uniquingKeysWith: { a, _ in a })
        let found = activities.enumerated().compactMap { order, activity -> SearchItem? in
            guard let school = byID[activity.teamId], let team = school.team else { return nil }
            // After every school; then by its school's place on the row, each school taking a block as long as the
            // whole list; then by the school's own order within that block.
            let afterSchools = rows.count, schoolBlock = school.rank * activities.count
            return SearchItem(id: "a:\(activity.id)", kind: .school, name: activity.name, sub: team.short, logo: school.logo,
                              rank: afterSchools + schoolBlock + order, team: team,
                              activity: FollowTarget(type: .activity, id: activity.id))
        }
        // A town or junior team (school-search 12) has no crest on the row: its one sport comes after every school's
        // activities, found by the team's names too ("Joes"), and opens the team's page.
        let towns = Dictionary(schools.filter { $0.town != nil }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let teams = activities.enumerated().compactMap { order, activity -> SearchItem? in
            guard let town = towns[activity.teamId] else { return nil }
            let team = Game.Team(school: town)
            return SearchItem(id: "a:\(activity.id)", kind: .school, name: activity.name, sub: team.short, logo: town.crest,
                              keywords: [town.shortName, town.name].compactMap { $0 },
                              rank: rows.count + rows.count * activities.count + order, team: team,
                              activity: FollowTarget(type: .activity, id: activity.id))
        }
        return rows + found + teams
    }

    /// A school's level: college, high school, a town or junior team (school-search 12), or the rest (Kennedy, K-8).
    static func level(_ school: LocalSchool) -> DiscLevel {
        if school.town != nil { return .town }
        let types = Town.schoolTypes.filter { $0.schools.contains { $0.key == school.id } }
        return types.contains(where: \.isCollege) ? .college : types.contains(where: \.isHighSchool) ? .highSchool : .other
    }

    /// The Schools chip's discs (school-search 04 and 10, Jesse 2026-11-11: "college first then highschools"): the
    /// Schools row's schools, the colleges, then the high schools, then the rest (Kennedy, K-8), each A to Z by the
    /// short name under its disc. Each is its school's row, so it opens the school's page and remembers as one.
    static func schoolDiscs(_ schools: [LocalSchool], rows: [SearchItem]) -> [SearchItem] {
        func short(_ school: LocalSchool) -> String { school.shortName ?? school.name }
        return schools
            .sorted { a, b in
                level(a) != level(b) ? level(a) < level(b)
                    : short(a).localizedStandardCompare(short(b)) == .orderedAscending
            }
            .compactMap { school in rows.first { $0.id == SearchItem.schoolID(school.uuid) } }
    }

    /// The schools' levels, in the order their discs come.
    enum DiscLevel: Int, Comparable {
        case college, highSchool, town, other

        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    /// Fixed lists keep the order they are written in.
    static func ranked(_ items: [SearchItem]) -> [SearchItem] {
        items.enumerated().map { i, item in
            var item = item
            item.rank = i
            return item
        }
    }

    /// The Town feed's Events as Search shows them (five-tabs 04): what's on or still to come, not
    /// called off, soonest first, each opening its Event page. Under the Events pill they sit in
    /// Today, This week and Later.
    /// An Event's time on Search: "Now" while it's on (a long Event's part on too, as its Town card), another day's
    /// "Fri · 7 PM", else today's "7 PM", "In 20 min" (BP app happening-now 07) or "All day".
    /// One that began on an earlier day and isn't on says how long it runs, "Until Thu", never its first day's
    /// "2 PM" (first-look 05), as the results rows (`when`).
    static func eventLine(now: Date) -> (DailyEvent) -> String {
        { event in
            if !event.isNow(now), let when = event.when, when.stillOnFromBefore(now) { return "Until \(when.until(now))" }
            return event.dayLine(now: now) ?? event.startTime(now: now)
        }
    }

    static func events(from cards: [FeedCardItem], now: Date) -> [SearchItem] {
        let timed = cards.compactMap { card in
            YouCalendar.event(from: card).flatMap { $0.isOver(now) ? nil : $0 }
        }
        return ranked(timed.sorted { $0.starts < $1.starts }.map { event in
            let card = event.item, days = Town.days(from: now, to: event.starts)
            return SearchItem(id: "e:\(card.id)", kind: .event, name: card.title,
                              // No photo: its place's logo bare on the page, as Search shows every logo.
                              sub: eventLine(now: now)(event), logo: card.image.logo,
                              photo: card.image.isPhoto ? .card(card.image) : nil,
                              group: days <= 0 ? "Today" : days < 7 ? "This week" : "Later",
                              keywords: ["event", card.what].compactMap { $0 },   // its host and place find it lower (`results`)
                              card: card)
        })
    }

    // MARK: Search at rest (five-tabs 04, the mock's round 2)

    /// Most cards on a resting row, and tiles in Around town.
    static let restRowMax = 10
    /// From this hour to midnight the first row is Tomorrow (first-look 05).
    static let tomorrowFrom = 21
    static let aroundMax = 60

    /// The part of the day the first row is named for, and when it ends: morning from 5 to noon,
    /// afternoon to 5 PM, then tonight until 5 the next morning; from 9 PM to midnight, tomorrow's
    /// (first-look 05), until 5 the morning after. Working words.
    static func dayPart(_ now: Date) -> (title: String, ends: Date) {
        let cal = Town.gregorian, hour = cal.component(.hour, from: now)
        func at(_ hour: Int, daysOn: Int = 0) -> Date {
            let day = cal.date(byAdding: .day, value: daysOn, to: now) ?? now
            return cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? now
        }
        switch hour {
        case tomorrowFrom...: return ("Tomorrow", at(5, daysOn: 2))
        case 5..<12: return ("This morning", at(12))
        case 12..<17: return ("This afternoon", at(17))
        case 17...: return ("Tonight", at(5, daysOn: 1))
        default: return ("Tonight", at(5))
        }
    }

    /// The first row: today's Events with a photo on now or starting before this part of the day
    /// ends, those on now first and the all-day ones last, then the places open now that have a page
    /// and a photo, `restRowMax` in all. Each says when: "Now", "6:30 PM", or how long the place
    /// stays open. A row of photos: an Event with none waits under the Events pill (picked).
    func happening(at now: Date) -> [SearchItem] {
        let ends = Self.dayPart(now).ends, cal = Town.gregorian
        // From 9 PM, tomorrow's: those starting from 5 AM to 5 AM (`TimeWords.fits`), so an exhibit on for weeks stays out.
        let tomorrow = cal.component(.hour, from: now) >= Self.tomorrowFrom
            ? (cal.date(byAdding: .day, value: -1, to: ends) ?? ends) ..< ends : nil
        let feed = Dictionary((lastShown?.cards ?? []).enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        let on = events.compactMap { item -> (SearchItem, EventWhen)? in
            guard item.card?.image.isPhoto == true, let when = item.card?.when else { return nil }
            var item = item
            if let tomorrow {
                // Only what starts tomorrow, as Daily's tomorrow (first-look 01): one already on tonight stays out.
                guard Town.day(when.start) > Town.day(now),
                      TimeWords.fits(start: when.start, end: when.end, timed: when.timed, in: tomorrow, now: now,
                                     calendar: cal) else { return nil }
                item.sub = when.timed ? Town.clock(when.start) : "All day"
                item.subIsWhen = true
            } else {
                guard when.end > now, when.start < ends else { return nil }
                item.sub = item.line(now)
            }
            return (item, when)
        }
        .sorted { a, b in
            // Tomorrow's keep the Town feed's order, timed first.
            let order = { (i: SearchItem, w: EventWhen) in
                (w.timed ? 0 : 1, tomorrow == nil && w.isOn(now) ? 0 : 1, tomorrow == nil ? 0 : feed[i.card?.id ?? ""] ?? .max, w.start) }
            return order(a.0, a.1) < order(b.0, b.1)
        }
        .map(\.0)
        let open = places.filter { $0.opens && !$0.photos.isEmpty && !$0.takenOut }.compactMap { place -> SearchItem? in
            guard let status = place.hours?.status(at: now) else { return nil }
            switch status {
            case .open, .closesSoon, .always:
                var place = place
                place.sub = PlaceHours.words(status)
                place.photo = place.photo ?? place.photos.first.map { .saved($0) }
                return place
            case .closed, .offSeason: return nil
            }
        }
        return Array((on + Self.ordered(open)).prefix(Self.restRowMax))
    }

    /// New in St. Joseph: the Events with a photo Block Party added in the last 7 days, newest first,
    /// leaving out games, repeating series (a school's season or a weekly class isn't news) and what
    /// the row above already shows (`without`), `restRowMax` at most; `all` gives every one, for the
    /// row's own page. Not places: the one added in October was new to Block Party, not new in town
    /// (ticket 04's comments).
    func fresh(at now: Date, without shown: [SearchItem] = [], all: Bool = false) -> [SearchItem] {
        let since = now.addingTimeInterval(-7 * 24 * 3600), shownIDs = Set(shown.map(\.id))
        let new = events.filter { item in
            guard let card = item.card, let added = card.createdAt, card.image.isPhoto else { return false }
            return added > since && card.game == nil && card.recurrence == nil && !shownIDs.contains(item.id)
        }
        .sorted { ($0.card?.createdAt ?? .distantPast) > ($1.card?.createdAt ?? .distantPast) }
        return all ? new : Array(new.prefix(Self.restRowMax))
    }

    /// Around town: Instagram's Explore of what's around town, every Event with a photo and every
    /// place with a page, by its cover, dealt by `seed` (a new one each time Search opens),
    /// `aroundMax` at most and whole blocks of five. Only what opens: a tile never does nothing.
    /// Each tile's spot comes from the seed and its own id, so an Event leaving the feed takes only
    /// its own tile with it and the rest hold still.
    func aroundTown(seed: UInt64) -> [SearchItem] {
        let shown = events.filter { $0.card?.image.isPhoto == true }
            + places.filter { $0.opens && !$0.photos.isEmpty && !$0.takenOut }.map { place in
                var place = place
                place.photo = place.photos.first.map { .saved($0) }
                return place
            }
        let spot = { (item: SearchItem) in
            var hasher = Hasher()
            hasher.combine(seed)
            hasher.combine(item.id)
            return hasher.finalize()
        }
        let tiles = shown.map { ($0, spot($0)) }.sorted { $0.1 < $1.1 }.map(\.0).prefix(Self.aroundMax)
        return Array(tiles.prefix(tiles.count - tiles.count % ExploreBlock.tiles))
    }

    #if DEBUG
    /// INVENTED: the mockup's starting recents (The Local Blend, "pumpkin", Lee's Ace
    /// Hardware), so the recents screen can be seen before any searching.
    /// Only when nothing was ever saved.
    static let sampleRecents = ["p:ChIJmTKJ0M9ZtFIRm7FAmBzwApc", "q:pumpkin", "p:ChIJPZImC8ZZtFIR9_fV1pe_1B8"]
    #else
    static let sampleRecents: [String] = []
    #endif
}
