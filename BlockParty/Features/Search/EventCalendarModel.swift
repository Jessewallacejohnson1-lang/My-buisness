//
//  EventCalendarModel.swift
//  Block Party — the Event calendar's year of public Events (BP app five-tabs 10), held once by the session
//  (`AppSession`) for every screen that shows it: Search's calendar pill and typing, the Week at the top of Friends, the
//  map, Place pages and Friends are going (BP app codebase-health-4 03). It owns the read, the account change, the
//  days and their photos, Still on, the reader's order, and a day's games less your hides.
//

import Foundation

@MainActor @Observable
final class EventCalendarModel {
    /// The year in its order, nil until the first read lands, and whether the last read failed. Kept across tab
    /// switches.
    private(set) var events: [DailyEvent]?
    private(set) var failed = false
    /// The same Events by Town day, made once per read: the Friends tab's week (five-tabs 13).
    private(set) var days: [Date: [DailyEvent]]?
    /// The reader's order for the next 14 days' day cards (BP app feed-learns 24), read with the year; nil until it
    /// lands or when it can't be read, and those days keep the calendar's order.
    private(set) var order: CalendarOrder? {
        didSet {
            if let order { keepFits(order) }
            walkPhotos()
        }
    }
    /// The Events that Fit the reader (GLOSSARY), for Town's Today section: the order's, or the last session's until
    /// one lands (BP app backlog 138).
    private(set) var fits: Set<String> = []
    @ObservationIgnored private var keptFitsRead = false
    /// The Events still on each day after their first (`EventCalendar.stillOn`, data-audit 08), made once per read:
    /// the day card's "Still on" row.
    private(set) var stillOn: [Date: [DailyEvent]] = [:]
    /// The photo each day from today wears on the Event calendar (`EventCalendar.dayPhotos`, BP app backlog 166), made
    /// once per read and walked again from a new day.
    private(set) var dayPhotos: [Date: URL] = [:]
    /// Each place's Events by registry id, from the 1st of this month (place-pages 05): which of the calendar's
    /// Events its page shows. Read once per place per app open; a failed read shows no row.
    private(set) var placeEventIDs: [String: Set<String>] = [:]
    /// Each Newsroom's latest News for its page (BP app area-news 11), empty for a Place with none; nil until read. Read
    /// again on a later visit, so a story that came in since shows; a failed read keeps the last.
    private(set) var latestNews: [NewsFrom: [TownNews]] = [:]
    @ObservationIgnored private var newsReadAt: [NewsFrom: Date] = [:]
    /// Told each time the Events on screen change: Search's typing finds them (search-helpful 07).
    @ObservationIgnored var onShow: (_ now: Date) -> Void = { _ in }
    /// The day the read on screen was laid out on: Still on runs from its month.
    @ObservationIgnored private var shownDay: Date?
    /// A read is in flight: a place's page waits on it rather than start another (place-pages 05).
    @ObservationIgnored private var reading = false
    @ObservationIgnored private var latest = 0
    /// The rows the calendar on screen was made from; nil after an account change, so the next read always lands.
    @ObservationIgnored private var rows: [UpcomingEvent]?
    /// When the last read landed, and for whom: the pill skips a read under a minute old (BP app launch-ready 32:
    /// Search had read it seconds before the pill read it again).
    @ObservationIgnored private var lastRead: (at: Date, account: String?)?
    /// When the reader's order last landed: kept 5 minutes (launch-ready 32), until an account change.
    @ObservationIgnored private var orderReadAt: Date?
    /// The pill's window: a read under this old, with no Not interested or Mute since, is the one on screen.
    nonisolated static let fresh: TimeInterval = 60
    /// How long the reader's order is kept.
    nonisolated static let orderKept: TimeInterval = 5 * 60
    private let api: CommunityAPI
    private let supabase: Supabase

    init(supabase: Supabase) {
        api = CommunityAPI(supabase)
        self.supabase = supabase
    }

    private func keepFits(_ order: CalendarOrder) {
        keptFitsRead = true
        fits = Set(order.ranks.filter(\.value.fits).keys)
        if supabase.mode == .live, let data = try? JSONEncoder().encode(fits) { TownFeedCache.save(data, .fits) }
    }

    /// The phone's copy of `fits`, until this session's order lands.
    func showKeptFits() {
        guard !keptFitsRead else { return }
        keptFitsRead = true
        guard supabase.mode == .live, let data = TownFeedCache.load(.fits) else { return }
        fits = (try? JSONDecoder().decode(Set<String>.self, from: data)) ?? []
    }

    /// The order has landed, or this session's read of it is over without one.
    var orderSettled: Bool { order != nil || events != nil || failed }

    /// Reads the year, on a visit to the pill, with Search's first reads and for each new account, so a Not interested
    /// or Mute from the Town feed shows on the next visit. The list on screen stays through a read and a failed one.
    /// Under DEBUG `-town-samples` it is You's invented Events, and `-town-offline` fails.
    /// `fresh`: the pill skips the read when the last one landed under `fresh` seconds ago for this account and nothing
    /// was said Not interested or muted since.
    func load(fresh: TimeInterval? = nil, now: Date = .now) async {
        showKeptFits()
        if let fresh, let last = lastRead, rows != nil, last.account == supabase.auth.userId,
           now.timeIntervalSince(last.at) < fresh, last.at > CommunityAPI.lastFeedChoice { return }
        reading = true
        defer { reading = false }
        latest += 1
        let mine = latest
        if events == nil { failed = false }
        do {
            // The order beside the year, so a day's rows come in already in it: in the year's own read when that comes in
            // parts and the order is over 5 minutes old (BP app launch-ready 32), else a small read beside it.
            let together = api.calendarInParts && keptOrder == nil
            async let alone = together ? nil : readOrder()
            let read = try await api.townCalendar(withOrder: together)
            var order = await alone
            if let ordered = read.order { order = ordered; orderReadAt = .now }
            else if together { order = await readOrder() }
            let rows = read.events
            guard mine == latest else { return }
            failed = false
            lastRead = (.now, supabase.auth.userId)
            // Every read's order lands, even when the year's rows match the last read's (a new Interest, a friend's
            // Going), so Live and Over are told by this read's time, never an older one's.
            if let order { self.order = order }
            // The same year as on screen: nothing to redraw. Re-reading it on every visit to the pill
            // froze the calendar for a fifth of a second a moment after it opened (BP app tab-lag 02). A new day
            // lays it out again from that day.
            guard events == nil || rows != self.rows
                    || shownDay != EventCalendar.calendar.startOfDay(for: .now) else { return }
            self.rows = rows
            show(rows.compactMap(YouCalendar.event(from:)))
        } catch {
            // Leaving the pill mid-read cancels it; that says nothing about the network.
            guard mine == latest, !Task.isCancelled, !(error is CancellationError) else { return }
            failed = true
        }
    }

    /// A Newsroom's latest News, unless read under a minute ago; `again` (a pull to refresh) reads it anyway.
    func loadNews(_ from: NewsFrom, again: Bool = false, now: Date = .now) async {
        if !again, let last = newsReadAt[from], now.timeIntervalSince(last) < Self.fresh { return }
        guard let news = try? await api.getLatestNews(from, now: now) else { return }
        newsReadAt[from] = now
        if latestNews[from] != news { latestNews[from] = news }
    }

    /// A place's page's News and Events (place-pages 05): the year, read here when nothing has yet, and the place's
    /// Event ids.
    func loadPlace(_ entry: String) async {
        async let news: Void = loadNews(.place(entry))
        await loadPlaceEvents(entry)
        await news
    }

    private func loadPlaceEvents(_ entry: String) async {
        // Both at once. Never a second read over one in flight: a newer read drops the one in flight.
        let needsYear = events == nil && !reading
        async let year: Void = needsYear ? load() : ()
        guard placeEventIDs[entry] == nil else { return await year }
        let first = Town.day(EventCalendar.month(of: Date()))
        let ids = try? await api.getPlaceEventIDs(entry, from: first)
        await year
        if let ids { placeEventIDs[entry] = ids }
    }

    /// The order on screen while it is under 5 minutes old (`orderKept`).
    private var keptOrder: CalendarOrder? {
        guard let orderReadAt, Date.now.timeIntervalSince(orderReadAt) < Self.orderKept else { return nil }
        return order
    }

    /// The reader's day order; nil when it can't be read. Under DEBUG's samples, none: their days keep the calendar's
    /// order.
    private func readOrder() async -> CalendarOrder? {
        #if DEBUG
        if supabase.mode != .live { return nil }
        #endif
        if let keptOrder { return keptOrder }
        let order = try? await api.getCalendarOrder()
        if order != nil { orderReadAt = .now }
        return order
    }

    /// Another account, or none: the cards let the last one's friends Going go at once, before this account's read
    /// lands or when it fails (BP app game-card 42: Friends are going reads them). A read the last one sent never
    /// lands, and this one's lands even when its rows match the last one's (BP app codebase-health-3 23).
    func accountChanged() {
        latest += 1
        rows = nil
        // The last account's order is theirs: time order until this one's lands.
        order = nil
        fits = []
        orderReadAt = nil
        lastRead = nil
        guard let events else { return }
        show(events.map { var event = $0; event.item.friendsGoing = []; return event })
    }

    func show(_ events: [DailyEvent], now: Date = .now) {
        let ordered = EventCalendar.ordered(events)
        self.events = ordered
        days = YouCalendar.byDay(ordered)
        shownDay = EventCalendar.calendar.startOfDay(for: now)
        stillOn = EventCalendar.stillOn(ordered, from: EventCalendar.month(of: now))
        walkPhotos(now)
        onShow(now)
    }

    /// Each day's photo again, from a new read or a new order (the picked day wears its list's top row's photo).
    private func walkPhotos(_ now: Date = .now) {
        dayPhotos = EventCalendar.dayPhotos(days ?? [:], today: EventCalendar.calendar.startOfDay(for: now), order: order)
    }

    // MARK: Hides

    /// Not interested or Mute, as it is tapped (BP app backlog 20): out of every screen the calendar feeds at once. The
    /// next read always lands, so an Undo brings it back.
    func drop(_ hide: FeedHide) {
        guard let events else { return }
        rows = nil
        show(events.filter { $0.item.id != hide.id && !(hide.mute && !hide.hostName.isEmpty && $0.item.hostName == hide.hostName) })
    }

    /// The hides reached the server: one read a second after the last, however fast they were tapped.
    func reread() {
        rereading?.cancel()
        rereading = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await load()
        }
    }

    @ObservationIgnored private var rereading: Task<Void, Never>?

    // MARK: Games

    /// The calendar's games the Town feed leaves out (BP app game-card 38: a game reaches the feed only for its teams'
    /// followers or as a Big game): never one in `feed`, nor one you hid or whose host you muted (`hides`), so a game
    /// you hid stays off every screen alike. `day` (a Town day, "2026-12-13") keeps that day's alone: the map's.
    func games(on day: String? = nil, without feed: [FeedCardItem], hides: FeedHides) -> [DailyEvent] {
        Self.games(day.map { Town.midnight($0).flatMap { days?[$0] } ?? [] } ?? events ?? [], without: feed, hides: hides)
    }

    private static func games(_ pool: [DailyEvent], without feed: [FeedCardItem], hides: FeedHides) -> [DailyEvent] {
        let inFeed = Set(feed.map(\.id))
        return pool.filter { $0.item.game != nil && !inFeed.contains($0.id) && !hides.isHidden($0.item) }
    }

    /// Those games a friend is Going to that aren't over (BP app game-card 42): Friends are going reads them after the
    /// feed's cards. Friends are going is about friends, not new things.
    func friendGames(without feed: [FeedCardItem], hides: FeedHides, now: Date) -> [FeedCardItem] {
        // The friends first: a year of the calendar is read here on each redraw, and few have any.
        Self.games((events ?? []).filter { !$0.item.friendsGoing.isEmpty }, without: feed, hides: hides)
            .filter { !$0.isOver(now) }.map(\.item)
    }

    // MARK: Friends are going

    /// Friends are going looks this many days ahead, today included (You's three weeks), and shows this many at most.
    nonisolated static let friendsGoingDays = 21
    nonisolated static let friendsGoingLimit = 10

    /// Events your friends are going to, for the Friends tab: the Town feed's cards, then `friendGames`.
    func friendsGoing(feed: [FeedCardItem], hides: FeedHides, now: Date) -> [DailyEvent] {
        Self.friendsGoing(feed + friendGames(without: feed, hides: hides, now: now), now: now)
    }

    /// Those of `cards` with a friend Going in the next three weeks that aren't over, soonest first. Event-centred:
    /// never one friend's list of plans; a friend's "Show my plans to friends" off already keeps them out of the
    /// Town feed's `friends_going`.
    static func friendsGoing(_ cards: [FeedCardItem], now: Date) -> [DailyEvent] {
        let days = Set((0..<friendsGoingDays).compactMap {
            Town.gregorian.date(byAdding: .day, value: $0, to: now).map(Town.day)
        })
        return Array(cards.filter { !$0.friendsGoing.isEmpty && $0.eventDate.map(days.contains) == true }
            .compactMap { YouCalendar.event(from: $0) }
            .filter { !$0.isOver(now) }
            .sorted { $0.starts < $1.starts }
            .prefix(friendsGoingLimit))
    }
}
