//
//  HelloPill.swift
//  Block Party — what the hello pill says next, and the reads behind it (BP app
//  codebase-health-2 14). The view (`HelloDropView`) draws the answer and follows the finger;
//  the pure rules stay in `HelloDrop`, `HelloSchedule` and `HelloInbox`.
//

import UIKit

/// The hello pill's decisions: the day's first open, a later open, and what it remembers. The
/// session holds one. Nothing of its own is drawn, so it isn't observed: the view's one watch,
/// `waiting`, reads the inbox and the Town feed, which are.
@MainActor
final class HelloPill {
    /// What it reads from outside, so a test hands it fakes (`live` for the app).
    struct Reads {
        /// Reads anything the day's line needs that isn't in yet.
        var prepare: @MainActor () async -> Void
        /// Whether the Going and the Town feed are in.
        var ready: @MainActor () -> Bool
        var day: @MainActor () -> Day
        /// Whether the Town feed is in with an Event on it: a cheap look, as `waiting` asks it on every body pass of
        /// the view, where building the whole `day` would cost (added-pill review).
        var feedIn: @MainActor () -> Bool
        /// Your first name; nil before you've given one.
        var name: @MainActor () -> String?
        /// Your followed teams' finals read since a time (hello-drop 03), newest first.
        /// nil when the read failed.
        var finals: @MainActor (_ since: Date) async -> [TeamFinal]?
        /// Contacts who joined since a time, newest first (hello-drop 04); nil when it can't check.
        var joined: @MainActor (_ since: Date) async -> [Neighbor]?
        /// Friend requests you sent that were accepted since your last Friends page visit
        /// (hello-drop 06); nil when it can't read.
        var accepted: @MainActor () async -> [Neighbor]?
        /// What you follow, as the Following list reads it (`my_follows`): an "added" line's picture is its own
        /// follow's (added-pill 01). nil when the read failed.
        var follows: @MainActor () async -> [FollowRow]?
        /// Asks the feed's own loaders for pictures the pill will draw (the logo cache, the photo loader): an item's as
        /// it's found, a line's as it's decided (added-pill 05).
        var load: @MainActor (_ pictures: FeedPictures) -> Void
        /// Whether they're all in memory (a logo that failed counts): a line waits for it, 0.5 s at most.
        var loaded: @MainActor (_ pictures: FeedPictures) -> Bool
        /// Your Claims Jesse decided in the last 7 days (business-accounts 04); nil when the read failed or you have
        /// no account.
        var claims: @MainActor () async -> [HelloItem.Claim]? = { nil }
        /// Your Add your business request turned down in the last 7 days (business-accounts 21); nil as `claims`.
        var requests: @MainActor () async -> [HelloItem.Request]? = { nil }
        /// Your Events over in the last 7 days with 10 Going or more (business-accounts 28), less those `known`; nil
        /// as `claims`.
        var crowds: @MainActor (_ known: Set<String>) async -> [HelloItem.Crowd]? = { _ in nil }
        /// Your Going from a Town day to another, both included (backlog 83); nil when the read failed.
        var going: @MainActor (_ from: String, _ to: String) async -> [DailyEvent]? = { _, _ in nil }
    }

    /// What the day's line is worked out from: your Going, your groups, and the Town feed's cards
    /// and news as the screen shows them.
    struct Day {
        var going: [DailyEvent] = []
        var groups: [TownGroup] = []
        var town: [DailyEvent] = []
        var news: [TownNews] = []
    }

    /// The day's first open.
    struct Morning {
        let hello: String
        /// The very first open: the welcome, with confetti (hello-drop 02).
        let first: Bool
        /// The morning's reads, for tests.
        let reads: Task<Void, Never>
    }

    /// What goes on the pill.
    enum Say: Equatable {
        case line(HelloDrop.Message)
    }

    static let joinedSinceKey = "helloDrop.joinedSince"
    static let lastHelloKey = "helloDrop.lastHello"
    /// The day's line the last first open said, so a count isn't said two days running (hello-drop 08).
    static let lastLineKey = "helloDrop.lastLine"

    private let inbox: HelloInbox
    private let reads: Reads
    private let phone: UserDefaults
    private let clock: @MainActor () -> Date
    private let pause: @MainActor (Duration) async -> Void
    private let schedule: HelloSchedule

    /// The last open, as this morning's line reads it.
    private var seen: Date?
    /// The day's first open's reads are back: finals, acceptances and contacts.
    private var readsIn = false
    private var acceptedAt = Date.distantPast
    private var attendedAt = Date.distantPast
    /// The follows read is out: launch's first task and its active phase ask at once.
    private var askingFollows = false
    /// The item on the pill now, or coming down once its picture is in: told once its line shows (`shown`).
    private var saying: String?
    /// It came down by itself (`drop`), not with the morning's hello or as yours: it counts toward the day's 3 once
    /// its line shows.
    private var spends = false

    init(reads: Reads, inbox: HelloInbox, phone: UserDefaults, now: @escaping @MainActor () -> Date = { Date() },
         pause: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }) {
        self.reads = reads
        self.inbox = inbox
        self.phone = phone
        clock = now
        self.pause = pause
        schedule = HelloSchedule(store: phone, inbox: inbox)
    }

    /// The next item in the pill's memory; the view watches it, so one found while the app is open
    /// drops when it may. An "added" one isn't waiting while the Town feed isn't in (`next(town:)`), so on a later
    /// open the feed landing drops it (added-pill 05). Read on every body pass, so it never builds the day.
    var waiting: HelloItem? {
        guard let item = inbox.next else { return nil }
        if case .added = item.what, !reads.feedIn() { return nil }
        return item
    }

    /// The Town feed's cards, as they land: what you follow added since the last look joins the pill's memory
    /// (hello-drop 07), and asks for its pictures (added-pill 05).
    func look(at cards: [FeedCardItem]) {
        inbox.look(at: cards, now: clock())
        askPictures()
    }

    /// The day's first open says the hello once, as the day's first pill; nil when this open isn't
    /// it (a later open, or the last pill under an hour ago). A yes marks the day said, so the view
    /// checks its own guards first. The reads all start here, so a final, a first or an acceptance
    /// found this morning makes this pill.
    func morning() -> Morning? {
        let now = clock()
        guard schedule.shouldShow(now: now, forced: HelloDrop.forced) else { return nil }
        let lastSeen = phone.double(forKey: HelloDrop.lastSeenKey)
        // DEBUG `-hello-seen-days N`: as if the last open was N days ago, so recent news and finals show.
        let seen = HelloDrop.debugSeen(now: now)
            ?? (lastSeen > 0 && !HelloDrop.forcedWelcome ? Date(timeIntervalSince1970: lastSeen) : nil)
        self.seen = seen
        // A game day once the Town feed is in; one still loading leaves the plain hello.
        let gameDay = HelloDrop.gameDay(now: now, town: reads.day().town)
        let greeting = HelloDrop.hello(name: reads.name(), now: now, lastSeen: seen,
                                       yesterday: phone.string(forKey: Self.lastHelloKey) ?? "", gameDay: gameDay)
        phone.set(greeting.key, forKey: Self.lastHelloKey)
        readsIn = false
        Task { await reads.prepare() }
        let reading = Task {
            async let finals: Void = readFinals()
            async let accepted: Void = readAccepted()
            async let joined: Void = readJoined()
            async let follows: Void = readFollows()
            async let claims: Void = readClaims()
            async let attended: Void = readAttended()
            _ = await (finals, accepted, joined, follows, claims, attended)
            readsIn = true
        }
        return Morning(hello: greeting.text, first: seen == nil, reads: reading)
    }

    /// What goes on after the hello. It waits up to 1 s more for its reads, then says what it can:
    /// a final or an acceptance waiting takes the day's line (hello-drop
    /// 03, 06); a contact who joined or what you follow added comes after your own day. nil when
    /// there's nothing to say, or when cancelled (a swipe during the hello), which writes nothing.
    func afterHello() async -> Say? {
        var waited = 0
        while !(reads.ready() && readsIn), waited < 10 {
            await pause(.milliseconds(100))
            waited += 1
        }
        guard !Task.isCancelled else { return nil }
        let day = reads.day()
        let waiting = next(town: day.town)
        let waitingLine = waiting?.message(town: day.town, now: clock())
        if let waiting, !waiting.waitsForYourDay {
            phone.set(waitingLine?.text ?? "", forKey: Self.lastLineKey)
            return say(waiting)
        }
        guard let line = HelloDrop.message(now: clock(), lastSeen: seen, going: day.going, groups: day.groups,
                                           town: day.town, news: day.news, waiting: waitingLine,
                                           yesterday: phone.string(forKey: Self.lastLineKey) ?? "") else {
            phone.set("", forKey: Self.lastLineKey)
            return nil
        }
        phone.set(line.text, forKey: Self.lastLineKey)
        if let waiting, line == waitingLine { return say(waiting) }
        return .line(asked(line))
    }

    /// Something waiting, on a later open, once it's found, or once a pill goes back up: it drops
    /// straight to it while today's 3 aren't used and the last was an hour ago, and counts toward them once its line
    /// shows (`shown`). A first you made with a tap doesn't wait.
    func drop() -> Say? {
        guard let item = next(town: reads.day().town) else { return nil }
        guard item.yours || inbox.mayDrop(now: clock()) else { return nil }
        let said = say(item)
        spends = !item.yours
        return said
    }

    /// One item for the pill. It's told once its line shows (`shown`), so one sent away while its picture loads is
    /// still new (added-pill review).
    func say(_ item: HelloItem) -> Say? {
        saying = item.id
        spends = false
        // Your own Event: its card is read while the pill is up, so a tap opens it whole (inside-cards 29).
        switch item.what {
        case .posted, .attended: Task { await inbox.freshen() }
        default: break
        }
        return item.message(town: reads.day().town, now: clock()).map { Say.line(asked($0)) }
    }

    /// Before a line shows, what the closed pill draws of it is in memory: its photo or logo, a count's first three
    /// (added-pill 05). At most 0.5 s, so a slow picture never holds the pill up; sent away meanwhile, it stops.
    func waitForPicture(_ said: Say) async {
        guard case .line(let line) = said else { return }
        let drawn = line.pictures(rows: 3)
        var waited = 0
        while !reads.loaded(drawn), waited < 10, !Task.isCancelled {
            await pause(.milliseconds(50))
            waited += 1
        }
    }

    /// A line decided asks for its pictures at once: its own, or a count's and its list's rows.
    private func asked(_ line: HelloDrop.Message) -> HelloDrop.Message {
        reads.load(line.pictures())
        return line
    }

    /// Every item waiting asks for its line's pictures as it's found, so the pill comes down with them drawn, also on
    /// a later open after the app let go of its logos (added-pill 05). The loaders skip what they have.
    private func askPictures() {
        let town = reads.day().town
        let now = clock()
        for item in inbox.items where !item.told {
            if let line = item.message(town: town, now: now) { reads.load(line.pictures()) }
        }
    }

    /// The next item it can say. An "added" one none of whose Events is still on the Town feed is told unsaid
    /// (added-pill 02), so the one after comes; while the feed isn't in yet (none of it), it waits.
    private func next(town: [DailyEvent]) -> HelloItem? {
        while let item = inbox.next {
            guard case .added = item.what, item.message(town: town, now: clock()) == nil else { return item }
            guard !town.isEmpty else { return nil }
            inbox.tell(item.id)
        }
        return nil
    }

    /// A later open's reads, one after the other; what they find drops when it may.
    func readLater() async {
        await readFollows()
        await readFinals()
        await readAccepted()
        await readClaims()
        await readAttended()
    }

    /// The app left the screen: when, for the next hello. An item on the pill is gone before it
    /// could be read: still new, for the bell's dot and the next pill. True when there was one, so
    /// the view sends it away; the hello and a plain day's line stay up.
    func wentAway() -> Bool {
        phone.set(clock().timeIntervalSince1970, forKey: HelloDrop.lastSeenKey)
        guard let saying else { return false }
        inbox.tell(saying, false)
        return true
    }

    /// Its line is up: the item is told, and a drop counts toward the day's 3 (added-pill review). Sent away while its
    /// picture loaded, neither happened, so it waits for the next pill.
    func shown() {
        guard let saying else { return }
        inbox.tell(saying)
        if spends { inbox.dropped(now: clock()) }
        spends = false
    }

    /// The pill is back up, so leaving the app now un-tells nothing.
    func gone() {
        saying = nil
        spends = false
    }

    // MARK: The reads

    /// What you follow, through the session's one client and account (`Reads.follows`): once a session for the pill
    /// (a new account reads again), and on every visit to the bell's page (`again`). An "added" item kept, or found
    /// after, takes its own follow's picture. A failed read leaves the pictures as found and tries again on the next
    /// open; one that lands after the account changed is dropped (added-pill review).
    func readFollows(again: Bool = false) async {
        guard again || inbox.follows == nil, !askingFollows else { return }
        askingFollows = true
        defer { askingFollows = false }
        let account = inbox.accountChanges
        guard let read = await reads.follows(), inbox.accountChanges == account else { return }
        inbox.know(follows: read)
        askPictures()
    }

    /// Your Claims Jesse decided, into the pill's memory at when he did: each once (business-accounts 04); then your
    /// Events' crowds, at when each was over (business-accounts 28).
    func readClaims() async {
        let now = clock()
        // Its own read: a failed Claims read leaves them for the next open.
        for crowd in await reads.crowds(Set(inbox.items.map(\.id))) ?? [] {
            inbox.add(.crowd(crowd), at: crowd.ended, now: now)
        }
        guard let read = await reads.claims() else { askPictures(); return }
        for claim in read { inbox.add(.claim(claim), at: claim.at, now: now) }
        for request in await reads.requests() ?? [] { inbox.add(.request(request), at: request.at, now: now) }
        askPictures()
    }

    /// The week's first Event you went to, once it's over: one item a week, its line drawn as it's found (backlog 83).
    /// Last week's too when it was over in the last day, so Sunday's isn't lost to Monday's open (review). Each week is
    /// said once on this phone (`AttendedLines.saidKey`). Launch brings both the first task and an active phase: one
    /// read is enough.
    func readAttended() async {
        let now = clock()
        guard now.timeIntervalSince(attendedAt) > 30 else { return }
        let weeks = AttendedLines.open(now: now, said: phone.stringArray(forKey: AttendedLines.saidKey) ?? [])
        guard let from = weeks.first, let going = await reads.going(Town.day(from), Town.day(now)) else { return }
        attendedAt = now
        for monday in weeks {
            guard let first = AttendedLines.first(going, week: monday, now: now) else { continue }
            let week = Town.day(monday)
            let line = AttendedLines.pick(AttendedLines.deck(first.item), phone: phone)
            inbox.add(.attended(HelloItem.Attended(first, week: week, line: line)), at: first.ends, now: now)
            AttendedLines.said(week, phone: phone)
        }
        askPictures()
    }

    #if DEBUG
    /// DEBUG `-hello-attended <kind>`: the Town feed's first Event of that kind (else its first) as the week's first
    /// Event you went to; nil while the feed isn't in.
    func sampleAttended(_ kind: String) -> HelloItem? {
        let town = reads.day().town
        guard let event = town.first(where: { AttendedLines.deck($0.item).rawValue == kind }) ?? town.first else {
            return nil
        }
        let line = AttendedLines.pick(AttendedLines.deck(event.item), phone: phone)
        let week = Town.day(AttendedLines.monday(of: clock()))
        return HelloItem(what: .attended(HelloItem.Attended(event, week: week, line: line)), at: clock())
    }
    #endif

    /// New finals since the last read, into the pill's memory, newest first.
    private func readFinals() async {
        let started = clock()
        guard let read = await reads.finals(schedule.finalsSince(now: started)) else { return }
        schedule.finalsRead(at: started)
        for final in read { if let said = HelloItem.Final(final) { inbox.add(.final(said), at: clock()) } }
        askPictures()
    }

    /// Friend requests you sent that were accepted, into the pill's memory at when they were, at
    /// most every 30 s: the read is the whole Friends page.
    private func readAccepted() async {
        guard clock().timeIntervalSince(acceptedAt) > 30 else { return }
        // Stamped only once a read came back, so one before the saved login is in tries again.
        guard let read = await reads.accepted() else { return }
        let now = clock()
        acceptedAt = now
        for person in read {
            inbox.add(.accepted(person), at: DateHelpers.timestamp(person.friendsSince) ?? now, now: now)
        }
        askPictures()
    }

    /// Today's check of who in your contacts joined this past week, into the pill's memory, newest
    /// first: once a day, since each check spends one of the Contacts page's 5.
    private func readJoined() async {
        #if DEBUG
        // Each check spends one of the Contacts page's 5 a day; a forced pill checks only when asked.
        if HelloDrop.forced, !LaunchFlags.has(.helloJoined) { return }
        #endif
        // ponytail: the cut-off and the memory are the phone's, not the account's; key them by account if two
        // people share a phone.
        let started = clock()
        let joinedSince = phone.double(forKey: Self.joinedSinceKey)
        // A week back at most, as long as the memory keeps one, so nobody it let go is new again.
        let since = max(joinedSince > 0 ? Date(timeIntervalSince1970: joinedSince) : started,
                        started.addingTimeInterval(-Double(HelloInbox.days) * 86_400))
        guard let read = await reads.joined(since) else { return }
        // Set on the first check that worked, so allowing Contacts later doesn't make old news new.
        if phone.double(forKey: Self.joinedSinceKey) == 0 { phone.set(started.timeIntervalSince1970, forKey: Self.joinedSinceKey) }
        inbox.keepJoined(Set(read.map(\.userId)))
        for person in read {
            inbox.add(.joined(person), at: DateHelpers.timestamp(person.since) ?? started, now: started)
        }
        askPictures()
    }
}

extension HelloPill.Reads {
    /// The session's models and its one client. Contacts read through `ContactsMatch`, as the
    /// Contacts page does.
    static func live(you: YouModel, groups: GroupsModel, townFeed: TownFeed, friendsBook: FriendsBook,
                     supabase: Supabase) -> Self {
        Self(
            prepare: {
                if you.going == nil { await you.refresh() }
                if groups.all == nil { await groups.read() }
            },
            ready: { townFeed.entries != nil && you.going != nil },
            day: {
                HelloPill.Day(going: you.going ?? [], groups: groups.all ?? [],
                              town: townFeed.events,
                              news: townFeed.shown.compactMap { entry -> TownNews? in
                                  if case .news(let post) = entry.item { post } else { nil }
                              })
            },
            feedIn: { townFeed.entries?.contains { $0.card != nil } == true },
            name: { YouPage.firstName(Interests.displayName()) },
            finals: { try? await CommunityAPI(supabase).myTeamFinals(since: $0) },
            joined: { await ContactsMatch.joined(since: $0) },
            // The Friends page's own read, so someone you blocked is never said (hello-drop 06).
            accepted: {
                await friendsBook.refresh()
                return friendsBook.loaded && !friendsBook.failed ? friendsBook.accepted : nil
            },
            follows: { try? await CommunityAPI(supabase).myFollows() },
            // The Town cards' own read-ahead, at the phone's scale (added-pill 05).
            load: { pictures in
                let window = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow
                pictures.readAhead(scale: window?.traitCollection.displayScale ?? 3)
            },
            loaded: { pictures in
                let cache = POILogoCache.shared
                return pictures.logos.allSatisfy { cache.images[$0] != nil || cache.failed.contains($0) }
                    && (pictures.photos.map(\.url) + pictures.faces).allSatisfy {
                        FeedCardImageLoader.shared.largest(for: $0) != nil
                    }
            },
            claims: { try? await ClaimAPI(db: supabase).decided() },
            requests: { try? await ClaimAPI(db: supabase).turnedDown() },
            crowds: { known in try? await ClaimAPI(db: supabase).crowds(known: known) },
            going: { from, to in
                try? await CommunityAPI(supabase).getMyGoing(from: from, to: to).compactMap(YouCalendar.event(from:))
            })
    }
}
