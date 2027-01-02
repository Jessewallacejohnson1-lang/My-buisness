//
//  DailyEventOfTheDay.swift
//  Block Party — Event of the day: the event put forward for you today, the Town feed's poster on top
//  (`EventOfTheDayPoster`), and `DailyEvent`, the Event with its times every list of the day's Events uses
//  (BP app docs/plans/daily-tab, tickets 14 and 18). The Block Party tab that showed it too left on 2026-12-10
//  (five-tabs 17).
//

import SwiftUI

/// One event of a day, with its times. The event page it opens is the Town feed's
/// own (`FeedCardItem`).
struct DailyEvent: Identifiable {
    var item: FeedCardItem
    var starts: Date
    var ends: Date
    /// False when its start couldn't be read ("after dark") or it runs all day: it
    /// starts at midnight then, and its card shows the organizer's own words.
    var timed = true
    /// When it really runs, from its row. `ends` can be later: Daily's poster keeps it until it
    /// leaves the Town feed. nil for the invented samples, which run `starts` to `ends`.
    var when: EventWhen?
    /// A Group get-together put on your Agenda (BP app rsvp-and-groups 09), not an Event: its card
    /// shows the Group's logo and opens the Group page. nil for every Event.
    var group: TownGroup?
    var meeting: TownGroup.Meeting?

    var id: String { item.id }

    /// Its photo, its own first, else its place's (`FeedCardItem.image`). nil for a logo and for none. A list's square
    /// leaves the place's out: `squarePhoto`.
    var photo: URL? { item.image.url }

    /// The photo a list's square shows (`EventSquare`): never its place's cover, which isn't a photo of the Event, as on
    /// the Town card and its page (town-feed 40, 72 and 110; Jesse, 2026-12-31). nil then, and the square is a logo.
    var squarePhoto: URL? { item.coverOnly ? nil : photo }

    /// Its picture in a hello pill and its list: its photo, else who puts it on, never its place's cover (town-feed 111).
    var pillPicture: (url: URL, photo: Bool)? {
        if let squarePhoto { return (squarePhoto, true) }
        if item.coverOnly { return item.coverStandIn.map { ($0.url, !$0.isLogo) } }
        return HelloItem.Added.picture(item)
    }

    /// The card's time: "Now" while a real happening is on, as the Town card, and within the hour
    /// before it "In 20 min" (BP app happening-now 07), else when it starts ("9 AM", "7:30 PM"), in
    /// the Town's time. An untimed Event shows the organizer's own words, or "All day".
    /// Working words; Jesse writes the final ones.
    func startTime(now: Date) -> String {
        switch row(now) {
        case .on: FeedWhenLine.now.text
        case .soon(let soon): soon.text
        default: timed ? Town.clock(starts) : item.startTime ?? "All day"
        }
    }

    /// `startTime` as VoiceOver reads it: "Starts in 20 minutes" for "In 20 min", "Happening now" for "Now".
    func startSpoken(now: Date) -> String {
        switch row(now) {
        case .on: FeedWhenLine.now.spoken
        case .soon(let soon): soon.spoken
        default: startTime(now: now)
        }
    }

    /// What its list row says at `now`, on its own hours (`FeedCardItem.row`).
    func row(_ now: Date) -> EventWhen.Row {
        item.row(at: now, when: ownWhen)
    }

    /// The `when` of its row, else its own `starts` to `ends`.
    var ownWhen: EventWhen { when ?? EventWhen(start: starts, end: ends, timed: timed) }

    /// Started and not yet over (`EventWhen.isOn`, the Town card's rule).
    func isOn(_ now: Date) -> Bool { ownWhen.isOn(now) }

    /// On now: the Town card's one rule (`FeedCardItem.isNow`), on its own hours (BP app codebase-health-3 09).
    func isNow(_ now: Date) -> Bool {
        item.isNow(at: now, when: ownWhen)
    }

    /// On now as the Town feed leads with it (town-feed 41, 56): a live part, or a timed Event that runs under 12
    /// hours, the feed's `liveHours` (supabase/town_feed.sql). A 9 AM to 9 PM fair is on now, but never leads.
    func leadsNow(_ now: Date) -> Bool {
        isNow(now) && (item.partOn(at: now) != nil
                       || (ownWhen.timed && ownWhen.end.timeIntervalSince(ownWhen.start) < 12 * 3600))
    }

    /// Called off, its final in, or past `ends`: what every list of what's still to come leaves out. Event of the
    /// day's `showing` keeps its own: its `ends` is when it leaves the Town feed.
    func isOver(_ now: Date) -> Bool { item.isOver(at: now, end: ends) }

    /// What a section shows: the ones on now or still to come, soonest first, leaving out
    /// any a section above it already shows, `limit` at most. When one ends the next
    /// takes its spot; with none left the section goes.
    static func showing(_ events: [DailyEvent], now: Date, without shown: [DailyEvent] = [],
                        limit: Int) -> [DailyEvent] {
        let shownIDs = Set(shown.map(\.id))
        return Array(events.filter { $0.ends > now && !shownIDs.contains($0.id) }
            .sorted { $0.starts < $1.starts }.prefix(limit))
    }

    /// How soon it starts, as Airbnb's "In 3 months" pill says it: the You tab's next plan
    /// (you-tab 11).
    /// Working words; Jesse writes the final ones.
    func startsLabel(now: Date) -> String {
        guard starts > now else { return "Now" }
        // Another Town day counts calendar days, as people do ("In 3 days" on a Wednesday for
        // Saturday's), not hours (daily-tab 16).
        let days = Town.days(from: now, to: starts)
        if days == 1 { return "Tomorrow" }
        if days > 1 { return "In \(days) days" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.unitsStyle = .full
        let text = formatter.localizedString(for: starts, relativeTo: now)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Another day's when, as Daily's poster says it: the list form with the day short, since the week above
    /// already names the date, "Tomorrow · 4 PM", "Sat · 4 PM", or "Saturday" with no clock (Jesse at daily-tab 18's
    /// Check-in 1; "Tomorrow" by his pick A on break-it 43). nil for today's, which keeps the Town feed's "Today · 4 PM".
    func dayLine(now: Date) -> String? {
        guard Town.day(starts) > Town.day(now) else { return nil }
        return ownWhen.listLine(now, far: .weekday, wholeDay: true)
    }

    #if DEBUG
    /// INVENTED: three events today, morning, afternoon and evening, at real St. Joseph
    /// places with the bundled town photos. The titles and hosts are the Town feed's
    /// fixtures (`TownFixtures`); the times are made up.
    static func samples(on date: Date) -> [DailyEvent] {
        let day = Town.gregorian.startOfDay(for: date)
        func at(_ hour: Double) -> Date { day.addingTimeInterval(hour * 3600) }
        return [
            sample(id: "daily-e1", title: "Farmers Market", host: "Resurrection Lutheran",
                   photo: "farmers-market", place: "Resurrection Lutheran",
                   starts: at(8), ends: at(12), category: .food, what: "Market",
                   description: "Produce, eggs, honey and bread in the church parking lot."),
            sample(id: "daily-e2", title: "Abbey organ recital", host: "Saint John's Abbey",
                   photo: "saint-johns-abbey", place: "Saint John's Abbey",
                   starts: at(16), ends: at(17), category: .musicArts, what: "Organ concert",
                   description: "An hour of Bach and a few newer pieces on the Abbey church organ. Open to everyone."),
            sample(id: "daily-e3", title: "Music in Millstream Park", host: "St. Joseph Parks & Rec",
                   photo: "memorial-park", place: "Millstream Park",
                   starts: at(19), ends: at(21), category: .musicArts, what: "Concert",
                   description: "Bring a blanket or a lawn chair and find a spot on the grass by the river. A local bluegrass trio plays two sets."),
        ]
    }

    static func sample(id: String, title: String, host: String, photo: String,
                               place: String, starts: Date, ends: Date,
                               category: EventCategory, what: String? = nil, description: String) -> DailyEvent {
        let url = Bundle.main.url(forResource: photo, withExtension: "jpg")
        // The event page's when line reads these, so it shows the day and the time.
        let time = DateFormatter()
        time.locale = Locale(identifier: "en_US")
        time.timeZone = Town.timeZone
        time.dateFormat = "h:mm a"
        // `-whole-flyer <url>`: every sample wears that flyer, so each frame can be shot with one no Event in the
        // Town feed shows today.
        let flyer = TownFixtures.wholeFlyer
        var item = FeedCardItem(
            id: id, title: title, dateChip: "TODAY", metaLine: place,
            // `-town-photo <url>` dresses them in that photo, not whole (BP app inside-cards 26).
            image: flyer ?? TownFixtures.townPhoto ?? url.map { .eventPhoto($0) } ?? .fallback,
            recurrence: nil,
            hostName: host, goingCount: 0, goingAvatars: [],
            likeCount: 0, isLiked: false, isJoined: false,
            eventDate: Town.day(starts), startTime: time.string(from: starts),
            location: place, description: description, category: category
        )
        item.what = what
        item.whole = flyer != nil
        // `-town-friends-event`: each is a Friends Event, for the Friends mark on the poster (BP app backlog 113).
        item.friendsOnly = LaunchFlags.has(.townFriendsEvent)
        // `-sample-covers`: its photo is its place's cover (BP app town-feed 111).
        if LaunchFlags.has(.sampleCovers) {
            item.place = item.image
            item.placeCover = true
        }
        // Its card's Now runs to the same end as its row's (BP app codebase-health-3 09).
        item.endAt = ends
        return DailyEvent(item: item, starts: starts, ends: ends)
    }
    #endif
}

extension DailyEvent {
    /// A row of `get_event_of_the_day` (the Town feed's own row) as Daily's poster: the Town
    /// card's item, from its start until it leaves the feed. Untimed or all day, it runs the
    /// whole day, as the You tab reads it.
    init?(row: TownFeedRow) {
        // A game whose final is in is over, though the Town feed keeps its card a day (game-card 02).
        guard row.event.game?.final == nil else { return nil }
        var item = TownFeed.card(row)
        if row.event.isAllDay { item.startTime = nil }
        guard var event = YouCalendar.event(from: item) else { return nil }
        event.ends = row.leavesAt
        self = event
    }

    /// Today's picks as the poster takes them: only ones with a photo of the Event, a game's too, so a
    /// pick with just its place's cover or logo stays in the list and the next pick takes the poster
    /// (Jesse, 2026-11-04, BP app town-feed 40). Another day in Daily's week has one pick, so it keeps it.
    static func todaysPicks(_ rows: [TownFeedRow]) -> [DailyEvent] {
        rows.compactMap { DailyEvent(row: $0) }.filter { $0.item.image.isPhoto && !$0.item.coverOnly }
    }
}

/// Event of the day, the Town feed's top (event-card 03): the read's picks, kept
/// across tab switches and failed reads, as the You tab keeps its Going, and on disk, so a
/// relaunch shows today's at once. The database works them out (`get_event_of_the_day`, BP app
/// daily-tab 14) from the morning's standouts. Each read works out the whole Town feed on the
/// server, so it reads again only after `rereadAfter`, on a new Town day, or once a pick is
/// over, when the next one may take its spot.
@MainActor @Observable
final class EventOfTheDay {
    /// nil until the first read lands.
    private(set) var events: [DailyEvent]?
    /// The picks are this open's: a read has come back or failed, or none was due. The Splash screen waits for it.
    private(set) var landed = false
    @ObservationIgnored private var readAt: Date?
    /// Numbers each read, so one an account change overtook never lands.
    @ObservationIgnored private var latestRead = 0
    /// The read out now and when it left, which an overlapping `refresh` shares, as the Town feed's
    /// does (BP app town-feed 48).
    @ObservationIgnored private var readOut: (task: Task<Void, Never>, since: Date)?
    @ObservationIgnored private let read: () async throws -> [DailyEvent]
    /// The picks the last session left on disk, asked for once, at the first read.
    @ObservationIgnored private let kept: () -> [DailyEvent]?
    @ObservationIgnored private var keptChecked = false

    static let rereadAfter: TimeInterval = 10 * 60
    /// The hour (Town clock) from which today's empty day on You, its Event of the day over, shows tomorrow's
    /// (Jesse at first-look 11, "yes it should"; 9 PM before).
    static let tomorrowFrom = 17

    init(read: @escaping () async throws -> [DailyEvent], kept: @escaping () -> [DailyEvent]? = { nil }) {
        self.read = read
        self.kept = kept
    }

    /// The live read through `supabase`, the session's one client (`AppSession`), or under DEBUG
    /// `-daily-samples` the three samples.
    convenience init(supabase: Supabase) {
        #if DEBUG
        if DailySamples.on {
            self.init(read: { DailyEvent.samples(on: DailyClock.now(Date())) })
            return
        }
        #endif
        self.init(read: {
            DailyEvent.todaysPicks(try await CommunityAPI(supabase).getEventOfTheDay())
        }, kept: {
            guard let data = TownFeedCache.load(.eventOfTheDay),
                  let rows = try? CommunityAPI.townFeedRows(from: data) else { return nil }
            return DailyEvent.todaysPicks(rows)
        })
    }

    /// Today's kept picks show while the first read is out. Picks are the Town day's own
    /// events, so one that started another day is yesterday's, even if it's still on.
    func showKept(now: Date = Date()) {
        guard events == nil, !keptChecked else { return }
        keptChecked = true
        let today = Town.day(now)
        if let kept = kept()?.filter({ $0.ends > now && Town.day($0.starts) == today }), !kept.isEmpty {
            events = kept
        }
    }

    /// `force`: a pull to refresh reads again even inside `rereadAfter`.
    func refresh(now: Date = Date(), force: Bool = false) async {
        showKept(now: now)
        defer { landed = true }
        guard force || needsRead(now: now) else { return }
        if let readOut, now.timeIntervalSince(readOut.since) < TownFeed.joinFor {
            await readOut.task.value
            return
        }
        latestRead += 1
        let mine = latestRead
        let task = Task { await land(mine, at: now) }
        readOut = (task, now)
        await task.value
    }

    private func land(_ mine: Int, at now: Date) async {
        do {
            let picks = try await read()
            guard mine == latestRead else { return }
            events = picks
            readAt = now
        } catch {
            guard mine == latestRead else { return }
            // A failed read keeps the last picks and tries again next time; with none yet, Daily
            // shows its placeholder rather than blank paper.
            if events == nil { events = [] }
        }
        readOut = nil
    }

    /// The app is back after an hour or more: the open waits for the picks again.
    func comingForward() { landed = false }

    func needsRead(now: Date) -> Bool {
        guard let readAt, let events else { return true }
        // (A failed first read leaves `events` empty and `readAt` nil: read again.)
        return now.timeIntervalSince(readAt) >= Self.rereadAfter || Town.day(readAt) != Town.day(now)
            || events.contains { $0.ends <= now }
    }

    /// A new account gets its own picks: read again at once, keeping these on screen until they
    /// land, as the Town feed keeps its list, so the poster on top of it doesn't blink out while a
    /// saved sign-in comes back at launch (event-card 03).
    func accountChanged() {
        latestRead += 1
        readAt = nil
        readOut = nil
        landed = false
    }
}
