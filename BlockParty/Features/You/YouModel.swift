//
//  YouModel.swift
//  Block Party — the You tab's three weeks: the Events the neighbour is Going to, from
//  this week's Sunday, laid out as the Calendar's days (BP app docs/plans/you-tab).
//
//  The database works out whose Going it is (`get_my_going`, the one function iOS and
//  Android call). This keeps the last list across tab switches and failed reads, as the
//  Town feed does, and the page lays the neighbour's taps from this session over it
//  (`RealLifeActions`), so a Join on a card shows here at once and one that turns back
//  never does.
//

import Foundation

@MainActor @Observable
final class YouModel {
    /// The read's Going, nil until the first read lands; the page shows its skeleton then.
    private(set) var going: [DailyEvent]?
    /// The Going the last session left on the phone, for Town's Going section until the read lands (BP app backlog
    /// 138); every other screen waits for the read.
    private(set) var kept: [DailyEvent]?
    /// Liked's stories, from the same read as its Events (inside-cards 22); the You tab's Going has none.
    private(set) var news: [TownNews] = []
    /// The last read failed. With no list the page shows its retry; with one, it keeps it.
    private(set) var failed = false

    /// Numbers each read, so only the newest one's answer is kept.
    @ObservationIgnored private var latestRead = 0
    private let read: (_ from: String, _ to: String) async throws -> (events: [UpcomingEvent], news: [TownNews])
    /// Asked for once, at the first read.
    @ObservationIgnored private var readKept: (() -> [UpcomingEvent]?)?

    /// `read` takes the first and last Town days, "yyyy-MM-dd", both included.
    convenience init(read: @escaping (_ from: String, _ to: String) async throws -> [UpcomingEvent],
                     kept: @escaping () -> [UpcomingEvent]? = { nil }) {
        self.init(reads: { (try await read($0, $1), []) })
        readKept = kept
    }

    /// A read of Events and stories both: Liked's (inside-cards 22).
    init(reads: @escaping (_ from: String, _ to: String) async throws -> (events: [UpcomingEvent], news: [TownNews])) {
        self.read = reads
    }

    /// Your Going, through `supabase`, the session's one client (`AppSession`): under DEBUG `-town-samples` it answers
    /// with the sample Going (`YouCalendar.goingRows`), so design work has photos on the Calendar and never reads the
    /// live database, and `-town-offline` fails every read. The Groups are `GroupsModel`'s.
    convenience init(supabase: Supabase) {
        let api = CommunityAPI(supabase)
        self.init(read: { from, to in
            try await api.getMyGoing(from: from, to: to, keep: true)
        }, kept: {
            guard supabase.mode == .live else { return nil }
            return TownFeedCache.load(.going).flatMap { try? CommunityAPI.myGoingRows(from: $0) }
        })
    }

    /// You's Liked list (inside-cards 16, Saved's before it), kept the same way: `get_my_likes` from this
    /// week's Sunday on (`to` is unused; hearts run as far ahead as they go), and `going` holds what you
    /// hearted, then the stories (`news`). The page leaves out what's over or called off (`YouCalendar.liked`), and a
    /// story once the Town feed lets it go (`YouCalendar.likedNews`). Under DEBUG `-town-samples` the client answers with
    /// the You samples hearted and the sample story `-town-news` hearts (`YouCalendar.likedRows`); `-town-offline` fails.
    static func likes(supabase: Supabase) -> YouModel {
        YouModel(reads: { from, _ in
            try await CommunityAPI(supabase).getMyLikes(from: from)
        })
    }

    /// The phone's copy, for a page that shows before the read.
    func showKept() {
        guard going == nil, let readKept else { return }
        self.readKept = nil
        kept = readKept()?.compactMap(YouCalendar.event(from:))
    }

    /// Reads the three weeks around `now` again, behind whatever is on screen.
    func refresh(now: Date = Date()) async {
        showKept()
        let first = YouCalendar.firstDay(of: now)
        latestRead += 1
        let mine = latestRead
        // A retry with nothing on screen shows the skeleton again while it reads.
        if going == nil { failed = false }
        do {
            let rows = try await read(Town.day(first), Town.day(YouCalendar.lastDay(from: first)))
            guard mine == latestRead else { return }
            going = rows.events.compactMap(YouCalendar.event(from:))
            news = rows.news
            // Liked's News says each story's comment count (BP app break-it 52); a failed read hands nothing over.
            CommentThread.read(news: rows.news)
            failed = false
        } catch {
            // Leaving the tab mid-read cancels it; that says nothing about the network.
            guard mine == latestRead, !Task.isCancelled, !(error is CancellationError) else { return }
            failed = true
        }
    }

    /// A new account sees none of the last one's Going.
    func accountChanged() {
        latestRead += 1
        going = nil
        kept = nil
        readKept = nil
        news = []
        failed = false
    }
}

/// The Calendar's rules: which days, which Events fall on each, in what order. Pure, so
/// the tests drive it with fixed dates.
enum YouCalendar {
    /// Three weeks (Jesse, 2026-10-10).
    static let length = 21

    /// Gregorian in the Town's time zone, weeks from Sunday whatever the phone is set to
    /// (Jesse picked Sunday, 2026-10-10). Days are stepped, never added as 24 hours, so
    /// the Sunday the clocks go back stays one day.
    static let calendar: Calendar = {
        var calendar = Town.gregorian
        calendar.firstWeekday = 1
        return calendar
    }()

    /// Town midnight on the Sunday of `now`'s week.
    static func firstDay(of now: Date) -> Date {
        let calendar = calendar
        let today = calendar.startOfDay(for: now)
        let sinceSunday = calendar.component(.weekday, from: today) - 1
        return calendar.date(byAdding: .day, value: -sinceSunday, to: today) ?? today
    }

    static func lastDay(from first: Date) -> Date {
        calendar.date(byAdding: .day, value: length - 1, to: first) ?? first
    }

    /// The 21 Town midnights from `first`.
    static func days(from first: Date) -> [Date] {
        (0..<length).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }

    /// A row of the read as the Agenda's Event. nil when its date doesn't parse.
    static func event(from row: UpcomingEvent) -> DailyEvent? {
        var item = FeedCardItem(row)
        // An all-day Event shows no start time (schema.sql, `all_day`).
        if row.isAllDay { item.startTime = nil }
        return timed(item, day: row.eventDate, time: item.startTime, endAt: row.endAt)
    }

    /// An Event tapped Going on a card, before a read brings it back with its end.
    static func event(from item: FeedCardItem) -> DailyEvent? {
        guard let day = item.eventDate else { return nil }
        return timed(item, day: day, time: item.startTime, endAt: item.endAt, allDay: item.allDay)
    }

    /// When it starts and ends (`EventWhen`, as the Town card has it). A time it can't
    /// read ("after dark") or an all-day Event runs the whole day, untimed.
    private static func timed(_ item: FeedCardItem, day: String, time: String?,
                              endAt: Date?, allDay: Bool = false) -> DailyEvent? {
        guard let when = EventWhen(date: day, time: time, endAt: endAt, allDay: allDay, game: item.game != nil)
        else { return nil }
        var event = DailyEvent(item: item, starts: when.start, ends: when.end)
        event.timed = when.timed
        event.when = when
        return event
    }

    /// The Going on the Calendar: the read's, and the Events tapped Going this session
    /// that fall in the `days` from `first` (the three weeks; a year for the iPhone
    /// Calendar), each once (the read's details win), only those still Going and not called
    /// off (Jesse, 2026-10-15: a cancelled one leaves, and the bell's `Notices` say so); by
    /// day, a day's timed Events soonest first and then its untimed ones, then by title.
    static func going(read: [DailyEvent], tapped: [FeedCardItem], isGoing: (FeedCardItem) -> Bool,
                      first: Date, days: Int = length) -> [DailyEvent] {
        let end = calendar.date(byAdding: .day, value: days, to: first) ?? first
        return merged(read, tapped)
            .filter { isGoing($0.item) && !$0.item.cancelled && $0.starts >= first && $0.starts < end }
            .sorted { order($0) < order($1) }
    }

    /// You's Liked list (inside-cards 16), the same way: the read's and the Events hearted this
    /// session, each once, only those still hearted, not called off and not over by `now`, in the
    /// Calendar's order.
    static func liked(read: [DailyEvent], tapped: [FeedCardItem], isLiked: (FeedCardItem) -> Bool,
                      now: Date) -> [DailyEvent] {
        merged(read, tapped)
            .filter { isLiked($0.item) && !$0.isOver(now) }
            .sorted { order($0) < order($1) }
    }

    /// Liked's stories (inside-cards 22), the same way: the read's and this session's hearted ones, each once,
    /// only those still hearted and still in the Town feed by `now`, newest first.
    static func likedNews(read: [TownNews], tapped: [TownNews], isLiked: (TownNews) -> Bool,
                          now: Date) -> [TownNews] {
        var byID: [String: TownNews] = [:]
        for story in tapped + read { byID[story.id] = story }
        return byID.values
            .filter { isLiked($0) && $0.leavesAt > now }
            .sorted { ($0.published ?? .distantPast, $1.id) > ($1.published ?? .distantPast, $0.id) }
    }

    /// The read's Events and the tapped ones, each once; the read's details win.
    private static func merged(_ read: [DailyEvent], _ tapped: [FeedCardItem]) -> [DailyEvent] {
        var byID: [String: DailyEvent] = [:]
        for item in tapped { if let event = event(from: item) { byID[event.id] = event } }
        for event in read { byID[event.id] = event }
        return Array(byID.values)
    }

    private static func order(_ event: DailyEvent) -> (Date, Int, Date, String) {
        (calendar.startOfDay(for: event.starts), event.timed ? 0 : 1, event.starts, event.item.title)
    }

    // MARK: Group get-togethers (BP app rsvp-and-groups 09)

    /// A get-together still to come: a timed one before it starts, an untimed one through its day
    /// (`FriendsGroups.next`'s rule; `get_groups` can still list one from earlier today).
    static func stillToCome(_ meeting: TownGroup.Meeting, now: Date) -> Bool {
        guard let when = EventWhen(date: meeting.day, time: meeting.time, endAt: nil) else { return false }
        return when.timed ? when.start > now : when.end > now
    }

    /// One get-together as an Agenda card: its words as the title, the Group's name where an Event's
    /// club goes, where it meets as the place. nil when its day doesn't parse. `photo`: the Group page's Calendar
    /// shows the Group's own (start-a-group 05); You's shows its logo.
    static func event(_ group: TownGroup, _ meeting: TownGroup.Meeting, photo: URL? = nil) -> DailyEvent? {
        let row = UpcomingEvent(id: "group-meeting|" + GroupAgenda.key(group, meeting), title: meeting.what,
                                eventDate: meeting.day, startTime: meeting.time,
                                location: meeting.place ?? group.location, goingCount: 0, createdAt: "",
                                imageUrl: photo?.absoluteString, clubName: group.name, isAllDay: meeting.time == nil)
        guard var event = event(from: row) else { return nil }
        event.group = group
        event.meeting = meeting
        return event
    }

    /// The get-togethers on the Calendar: of the Groups you're in (`groups`, membership already
    /// read), each one `state` puts on, inside the `days` from `first`, never an away one.
    static func groupPlans(_ groups: [TownGroup], state: (TownGroup, TownGroup.Meeting) -> GroupAgenda.State,
                           first: Date, days: Int = length) -> [DailyEvent] {
        let end = calendar.date(byAdding: .day, value: days, to: first) ?? first
        return groups.flatMap { group in
            group.meetings.compactMap { meeting -> DailyEvent? in
                guard meeting.away != true, state(group, meeting) != .off,
                      let event = event(group, meeting), event.starts >= first, event.starts < end else { return nil }
                return event
            }
        }
    }

    /// The Going and the get-togethers, each in the Calendar's order.
    static func withGroups(_ going: [DailyEvent], _ plans: [DailyEvent]) -> [DailyEvent] {
        (going + plans).sorted { order($0) < order($1) }
    }

    /// You's Coming up: the next `limit` get-togethers still to come of the Groups you're in, soonest
    /// first, leaving out those on with their whole Group (they're on the Calendar) and away ones.
    /// One added by itself stays, as Added, so a tap can take it off.
    static func comingUp(_ groups: [TownGroup], state: (TownGroup, TownGroup.Meeting) -> GroupAgenda.State,
                         now: Date, limit: Int = 3) -> [DailyEvent] {
        let all = groups.flatMap { group in
            group.meetings.compactMap { meeting -> DailyEvent? in
                guard meeting.away != true, state(group, meeting) != .group, stillToCome(meeting, now: now) else { return nil }
                return event(group, meeting)
            }
        }
        return Array(all.sorted { order($0) < order($1) }.prefix(limit))
    }

    /// The Events on one day, in the order they came.
    static func on(_ day: Date, _ going: [DailyEvent]) -> [DailyEvent] {
        going.filter { calendar.isDate($0.starts, inSameDayAs: day) }
    }

    /// The Agenda's pages (ticket 12): the days of `days` with plans, today and the picked `day`, in
    /// order. A swipe skips the empty days between them.
    static func pages(_ going: [DailyEvent], days: [Date], today: Date, day: Date) -> [Date] {
        let planned = Set(going.map { calendar.startOfDay(for: $0.starts) })
        return days.filter { planned.contains($0) || $0 == today || $0 == day }
    }

    /// The plan an empty today points to (ticket 11): the first of `going` (the three weeks, in
    /// the Calendar's order) still to start. nil when the Agenda shows another day, when today
    /// has plans, and when nothing is left ahead.
    static func next(_ going: [DailyEvent], day: Date, now: Date) -> DailyEvent? {
        let today = calendar.startOfDay(for: now)
        guard day == today, on(today, going).isEmpty else { return nil }
        return going.first { $0.starts > now }
    }

    /// Nothing planned from today to the three weeks' end, a plan earlier today included (you-tab 16): the
    /// Going tab offers Find Events.
    static func nothingAhead(_ going: [DailyEvent], now: Date) -> Bool {
        let today = calendar.startOfDay(for: now)
        return !going.contains { $0.starts >= today }
    }

    /// The first of `days` from `today` with Events, else `today` (you-tab 16: Find Events, `Opener.firstEventDay`).
    static func firstDay(with days: [Date: [DailyEvent]]?, from today: Date) -> Date {
        days?.filter { $0.key >= today && !$0.value.isEmpty }.keys.min() ?? today
    }

    /// The Going by Town day, once for the whole grid, each day in the order it came.
    static func byDay(_ going: [DailyEvent]) -> [Date: [DailyEvent]] {
        Dictionary(grouping: going) { calendar.startOfDay(for: $0.starts) }
    }

    /// The short month over the 1st of a month the three weeks run into ("NOV"), so Nov 1 never
    /// reads as Oct 32 (ticket 10); nil on any other day, and on the first day shown.
    static func month(on date: Date, first: Date?) -> String? {
        guard date != first, calendar.component(.day, from: date) == 1 else { return nil }
        return Town.format(date, "MMM").uppercased()
    }

    static func place(of event: DailyEvent) -> String? {
        let place = event.item.location?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return place.isEmpty ? nil : place
    }

    #if DEBUG
    /// INVENTED: Going at real St. Joseph places with the bundled town photos, spread
    /// over the three weeks around `now`, today busy, one with no photo of its own. Every
    /// title and time is made up. Read through `get_my_going`'s own decoder.
    static func samples(now: Date) -> [UpcomingEvent] {
        (try? JSONSerialization.data(withJSONObject: goingRows(now: now)))
            .flatMap { try? CommunityAPI.myGoingRows(from: $0) } ?? []
    }

    /// The sample answer to `get_my_going` (BP app codebase-health-3 24): `samples`' rows as the server sends them.
    static func goingRows(now: Date) -> [[String: Any]] {
        cards(now: now).map { ["card": $0] as [String: Any] }
    }

    /// The sample answer to `get_my_likes`: the sample plans hearted, then the sample story `-town-news` hearts.
    static func likedRows(now: Date) -> [[String: Any]] {
        cards(now: now).map { card in
            var card = card
            card["hearted"] = true
            card["heart_count"] = 1
            return ["card": card] as [String: Any]
        } + TownFixtures.newsRows(now: now).filter { $0["hearted"] as? Bool == true }.map { ["news": $0] as [String: Any] }
    }

    /// The sample plans' Event cards.
    private static func cards(now: Date) -> [[String: Any]] {
        let calendar = calendar
        let today = calendar.startOfDay(for: now)
        let first = firstDay(of: now)
        let last = lastDay(from: first)
        func day(_ offset: Int) -> Date? {
            calendar.date(byAdding: .day, value: offset, to: today).flatMap { $0 >= first && $0 <= last ? $0 : nil }
        }
        // `-town-cancelled`: Rocktoberfest, three days on, is called off, so the You tab
        // leaves it out and the app opens on the alert (ticket 12).
        let cancelledSample = LaunchFlags.has(.townCancelled)
        // `-you-free-today`: today's two move two days on, so today is empty and the Agenda
        // points to the next plan (ticket 11).
        let freeToday = LaunchFlags.has(.youFreeToday)
        let rows: [(Int, String, String, String?, String, EventCategory)] = [
            (-3, "10 AM", "Fall colors hike", "sju-arboretum-trail", "Saint John's Arboretum", .outdoors),
            (-1, "7 PM", "Trivia night", "bad-habit-brewing", "Bad Habit Brewing", .food),
            (0, "8 AM", "Coffee with the bike club", "the-local-blend", "The Local Blend", .food),
            (0, "7 PM", "Book club: the October pick", nil, "Great River Regional Library", .books),
            (3, "12 PM", "Rocktoberfest", "rocktoberfest", "Downtown St. Joseph", .musicArts),
            (6, "6 PM", "Bike club ride", "klinefelter-park-trail", "Klinefelter Park", .outdoors),
            (9, "7:30 PM", "Fall choir concert", "saint-bens", "Saint Ben's", .musicArts),
            (10, "8 AM", "Fall market", "farmers-market", "Centennial Park", .food),
            (15, "5 PM", "Trail cleanup", "boardwalk-loop-trail", "Boardwalk Loop Trail", .service),
        ]
        let photo = { (name: String?) in name.flatMap { Bundle.main.url(forResource: $0, withExtension: "jpg")?.absoluteString } }
        // `-town-live`: today's game, Going, first (codebase-health-2 08).
        let live = [TownFixtures.liveGameCard(now: now)].compactMap { $0 } + TownFixtures.agendaGameCards(now: now)
        // `-store-shots`: the trivia night is tomorrow and comes first; the book club, which has no photo, and the coffee
        // stay out, and Rocktoberfest is at 7 PM, as its night photo shows.
        let store = LaunchFlags.has(.storeShots)
        return live + rows.enumerated().compactMap { index, row in
            guard !store || index == 1 || row.0 > 0 else { return nil }
            guard let date = day(store && index == 1 ? 1 : row.0 == 0 && freeToday ? 2 : row.0) else { return nil }
            // `-town-soon`: the coffee starts 20 minutes from launch, so the Agenda and the Event calendar count
            // down, "In 20 min" (BP app happening-now 07).
            let soon = index == 2 && LaunchFlags.has(.townSoon) ? now.addingTimeInterval(20 * 60) : nil
            // The coffee and the book club: two of the sample friends (`Neighbor.samples`), and one
            // with no photo, who shows their initial (ticket 07).
            let friends: [(String, String?)] = index == 2 ? [("Sam", "centennial-park"), ("Marlene", "memorial-park")]
                : index == 3 ? [("Dale", nil)] : []
            // `-whole-flyer`: Rocktoberfest wears it, for Going chats (BP app event-photos 39).
            let flyer = index == 4 ? TownFixtures.wholeFlyerRow : nil
            let own = flyer == nil ? photo(row.3) : nil
            return ["id": "you-sample-\(index)", "title": row.2, "event_date": soon.map(Town.day) ?? Town.day(date),
                    "start_time": soon.map { TownFixtures.townClock("h:mm a", $0) } ?? (store && index == 4 ? "7 PM" : row.1), "location": row.4,
                    "going_count": 3, "created_at": "", "live_kind": true, "image_url": own ?? NSNull(), "place_picture": flyer ?? NSNull(), "going": true,
                    "category": row.5.rawValue, "cancelled": index == 4 && cancelledSample,
                    "friends_going": friends.map { ["name": $0.0, "photo": photo($0.1) ?? NSNull()] as [String: Any] }] as [String: Any]
        }
    }
    #endif
}
