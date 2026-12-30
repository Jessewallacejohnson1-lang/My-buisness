//
//  TownFeed.swift
//  Block Party — the Town feed: what's in it and in what order.
//
//  The database works both out (`get_town_feed`, the one function iOS and Android call;
//  BP app docs/plans/town-feed, ticket 05), so this never filters or re-sorts by its
//  own rules. It keeps the last good list across tab switches, failed refreshes and
//  relaunches, lets an event go once its leaves-at passes, and reads again then.
//
//  The order changes on a pull, or under the Splash screen, which waits for it and plays again after an
//  hour or more away (BP app backlog 138; `covered`). That open rolls a new top five too (`TownTop`,
//  town-feed 73). Once Town shows, any other read keeps the order on screen, and the poster, Going and
//  Today with it: cards update in place, and new ones wait for the next order.
//
//  It also counts what the feed showed (ticket 20): a card at least half on screen for
//  1 second is one view, once per card per feed load. Views and opens wait in `views`
//  (`FeedViews`) for the server.
//
//  What you took out (Not interested, Mute, Report; ticket 21) is `hides` (`FeedHides`):
//  the list leaves out whatever it says is hidden.
//
//  A game's card carries its newest score from Live games (`LiveGames`, BP app codebase-health-2 08),
//  which the feed holds its games with while it's on screen.
//

import Foundation

@MainActor @Observable
final class TownFeed {
    /// nil until there is a list to show, which the feed shows as its skeleton.
    private(set) var entries: [TownFeedEntry]?
    /// The last read failed. With no list the feed shows its retry; with one, it keeps
    /// the list and a pill says why (`fault`).
    private(set) var failed = false
    /// The last failed read found no connection on the phone; otherwise the server failed or
    /// was too slow to tell (BP app town-feed 68).
    private(set) var noSignal = false
    /// What the pill over a kept list says, or nil while the last read worked or no list shows.
    var fault: FeedFault? { failed && entries != nil ? (noSignal ? .offline : .server) : nil }
    /// When the list was last read or checked. Events that have left by then are hidden.
    private(set) var clock = Date()

    /// How far down the screen is scrolled (`scrolled(to:at:)`). Not observed, so scrolling
    /// re-renders nothing but the step on or off the top.
    @ObservationIgnored private(set) var scrollY: CGFloat = 0

    /// The screen scrolled to `y` at `now`: leaving the top holds the list and the poster there.
    func scrolled(to y: CGFloat, at now: Date = Date()) {
        scrollY = y
        guard atTop == holding else { return }
        if !atTop { heldClock = clock; heldAt = now }
        holding = !atTop
    }
    /// When the screen left the top: the Event of the day poster holds at what it showed then, as
    /// the list under it holds (event-card 03), and moves on back at the top.
    @ObservationIgnored private(set) var heldAt = Date()
    /// Scrolled down from the top: nothing leaves the list under the finger. A card whose
    /// time is up stays where it is until the top, a pull or a new order (Jesse,
    /// 2026-10-21: at 7 PM a finished game above dropped out and the feed jumped).
    private(set) var holding = false
    /// The clock the list goes by while holding: where it was when the screen left the top.
    @ObservationIgnored private var heldClock = Date()
    var atTop: Bool { scrollY <= 1 }
    /// Where the screen was when the feed went away, so coming back within the hour
    /// lands there. Kept apart from `scrollY`, which a rebuilt screen resets to 0
    /// before it can scroll back.
    @ObservationIgnored private(set) var returnY: CGFloat = 0
    /// The card that topped the screen when the feed went away: where a restart lands, since rows
    /// not yet measured would put `returnY` somewhere else.
    @ObservationIgnored private var returnCard: String?
    /// A restart brought this list back (`resume`), and the screen hasn't landed on it yet.
    @ObservationIgnored private var resumed = false

    /// Back inside this after iOS shut the app down, it opens as you left it (`LeftOff`).
    static let awayLimit: TimeInterval = 10 * 60

    /// Nobody sees the list change: the Splash screen is over it, or the app is just back from an hour or more away.
    /// Only then does an order land by itself; once Town shows, a pull, a retry or a new account brings one, and
    /// everything else updates the cards where they sit (Jesse, 2026-12-26: "i want everyth to be in the sameplace
    /// not moved", BP app backlog 138).
    private(set) var covered = true
    /// A read has come back, or failed, since the list was covered: the Splash screen waits for it.
    private(set) var landed = false
    /// What the column drew beside the list as Town came to show, held as an order is until the next one.
    @ObservationIgnored private var beside: Beside?
    private struct Beside {
        var picks: [DailyEvent]
        var going: [DailyEvent]
        var fits: Set<String>
    }

    /// When the feed went off screen; a launch counts as long away.
    @ObservationIgnored private var awaySince: Date? = .distantPast
    /// Another tab or page, or another app, is over the feed.
    var isAway: Bool { awaySince != nil }
    /// The top five's roll (town-feed 73); nil, no top.
    private let top: TownTop?
    /// Goes up each time a roll's new top lands: the screen goes to the top with it.
    private(set) var rolls = 0
    /// A roll's read is due: it lands with the next order, and stays due through any other read (break-it 36: it
    /// landed partway down, after a scroll, and took the reader up).
    @ObservationIgnored private var rollDue = false
    @ObservationIgnored private var keptChecked = false
    /// Numbers each read, so only the newest one's answer is kept.
    @ObservationIgnored private var latestRead = 0
    /// The read out now and when it left. `refresh` shares it: an open's triggers overlap (the feed
    /// opening, the foreground, the leave timer), and one read costs the server a second or more
    /// (BP app town-feed 48).
    @ObservationIgnored private var readOut: (task: Task<Void, Never>, since: Date)?
    /// A read out this long may be dying (the phone slept mid-read), so a refresh asks again.
    static let joinFor: TimeInterval = 10
    /// When the feed last came on screen, for the speed log.
    @ObservationIgnored private var cameBackAt: Date?

    /// A card at least half on screen this long is one view (ticket 20).
    static let viewAfter: TimeInterval = 1

    /// Cards half on screen now, and since when (reset when the feed comes back).
    @ObservationIgnored private var onScreen: [String: Date] = [:]
    /// Cards already counted in this feed load: a view is once per card per load.
    @ObservationIgnored private var viewed: Set<String> = []
    /// Views and opens on their way to the server.
    let views: FeedViews
    /// Not interested, Mute, Report and their Undo, and the Muted list.
    let hides: FeedHides

    private let read: () async throws -> [TownFeedEntry]
    private let kept: () -> [TownFeedEntry]?
    /// The same list unpacked off the main thread, for the first read at launch: unpacked on it,
    /// it froze the launch's ball for 90 ms (Jesse's phone, 2026-11-07). nil: `kept`.
    private let keptLater: (() async -> [TownFeedEntry]?)?
    /// Told each Event's Going and Heart from every list the feed takes, in the same
    /// turn, so a card and its Event page never disagree for a frame.
    private let actions: RealLifeActions?
    /// Every game's newest score: the feed holds its games there while it's on screen, and its cards
    /// carry what it says (codebase-health-2 08). nil in tests that don't need it.
    private let live: LiveGames?
    /// Past the ranked list, the mix (town-feed 92): the later Events and ads, and each round's order given the round, the
    /// Events this phone holds (the list's in its order, then the later ones) and the last ones the column showed.
    private let readLater: () async throws -> [TownFeedEntry]
    private let readMore: (Int, [String], [String]) async throws -> [TownMoreRow]
    /// Waits out `retryWait` before a failed round is asked once more by itself; a test's comes back at once.
    private let waitToRetry: (TimeInterval) async -> Void
    /// Keeps which Events of the day have had their one showing (town-feed 41), on the phone for the day.
    private let keepPosters: ([String]) -> Void
    /// Those shown so far, and those that have left the top: they go only when a new order lands, so
    /// nothing changes under the finger.
    @ObservationIgnored private var postersShown: Set<String>
    private var postersGone: Set<String>
    /// The pick on top now: its view is its showing.
    @ObservationIgnored private var posterOnTop: String?

    /// `kept` is the list the last session left on the phone, asked for once, at the
    /// first read, so it is built with the account that read sees.
    init(read: @escaping () async throws -> [TownFeedEntry],
         kept: @escaping () -> [TownFeedEntry]? = { nil },
         keptLater: (() async -> [TownFeedEntry]?)? = nil,
         actions: RealLifeActions? = nil,
         send: @escaping ([FeedAction]) async throws -> Void = { _ in },
         choose: @escaping (FeedChoice) async throws -> String? = { _ in nil },
         readMuted: @escaping () async throws -> [MutedHost] = { [] },
         live: LiveGames? = nil,
         readLater: @escaping () async throws -> [TownFeedEntry] = { [] },
         readMore: @escaping (Int, [String], [String]) async throws -> [TownMoreRow] = { _, _, _ in [] },
         waitToRetry: @escaping (TimeInterval) async -> Void = { try? await Task.sleep(for: .seconds($0)) },
         deletePost: @escaping (TownPost) async throws -> Void = { _ in },
         postersShown: [String] = [],
         keepPosters: @escaping ([String]) -> Void = { _ in },
         top: TownTop? = nil) {
        self.top = top
        self.keepPosters = keepPosters
        self.postersShown = Set(postersShown)
        postersGone = Set(postersShown)
        self.read = read
        self.kept = kept
        self.keptLater = keptLater
        self.actions = actions
        self.live = live
        self.readLater = readLater
        self.readMore = readMore
        self.waitToRetry = waitToRetry
        hides = FeedHides(choose: choose, readMuted: readMuted, deletePost: deletePost)
        views = FeedViews(send: send)
    }

    /// The live feed, or under DEBUG `-town-samples` the sample events, which the client answers in the server's
    /// shape (`TownFixtures.feedRows`, and past the line `laterRows` and the mix's rounds), so design work has photos
    /// under the chrome and never reads the live database; `-town-offline` keeps the samples on screen as from a last
    /// visit, with every read failing as the client says. Every read and write goes through `supabase`, the session's
    /// one client (`AppSession`), which alone knows which it is.
    convenience init(supabase: Supabase, actions: RealLifeActions? = nil, live: LiveGames? = nil) {
        let api = CommunityAPI(supabase)
        let readLater: () async throws -> [TownFeedEntry] = { try await api.getTownFeedLater().map(TownFeed.entry) }
        let readMore: (Int, [String], [String]) async throws -> [TownMoreRow] = {
            try await api.getTownMore(round: $0, shown: $1, last: $2)
        }
        #if DEBUG
        if supabase.mode != .live {
            // Mute and the Muted list kept in memory, so the Eyes pass shows both (ticket 21).
            let mutes = SampleMutes()
            self.init(read: { try await api.getTownFeed().map(TownFeed.entry) },
                      kept: { supabase.mode.keepsSamples ? TownFixtures.townEntries() : nil }, actions: actions,
                      choose: mutes.choose, readMuted: { mutes.list }, live: live, readLater: readLater, readMore: readMore)
            return
        }
        #endif
        // A test run never records views for whatever account the simulator kept. A plain
        // closure, not a choice between one and the live send: Xcode 26.6's compiler, which
        // GitHub's check builds with, gave up on that (red from 2026-10-13).
        let testRun = AuthStore.isTestRun
        let top = TownTop()
        self.init(read: { try await api.getTownFeed(top: top.args).map(TownFeed.entry) }, kept: Self.keptOnDisk,
                  keptLater: { await Self.keptLines()?.map(TownFeed.entry) }, actions: actions,
                  send: { batch in if !testRun { try await api.recordFeedActions(batch) } },
                  choose: { try await api.feedChoice($0) },
                  readMuted: { try await api.mutedHosts() },
                  live: live,
                  readLater: readLater,
                  readMore: readMore,
                  deletePost: { try await api.deletePost($0.id, photos: $0.photos.count) },
                  postersShown: TownFeedCache.postersShown(),
                  keepPosters: { TownFeedCache.save(postersShown: $0) },
                  top: top)
    }

    /// A neighbour's post the feed shows, by its id: your post's pill and bell row open it (BP app backlog 64).
    func post(_ id: String) -> TownPost? { shown.lazy.compactMap(\.post).first { $0.id == id } }

    /// What's still on, events and news, in the database's order: not an event you hid, nor
    /// anything from a host you muted (ticket 21). A game's card carries its newest score.
    var shown: [TownFeedEntry] {
        (entries ?? []).compactMap { entry in
            guard entry.leavesAt > (holding ? heldClock : clock) else { return nil }
            switch entry.item {
            case .event(let card):
                guard !hides.isHidden(card) else { return nil }
                guard let live, let game = live.game(card), game != card.game else { return entry }
                var card = card
                card.game = game
                return TownFeedEntry(card: card, leavesAt: entry.leavesAt)
            case .news(let news): return hides.isHidden(id: news.id, host: news.place) ? nil : entry
            case .post(let post): return hides.isHidden(post) ? nil : entry
            }
        }
    }

    /// The clock the Event of the day poster goes by: `now` at the top; scrolled down, when the
    /// feed left the top, so it holds as the list under it does (event-card 03).
    func posterClock(at now: Date) -> Date {
        DailyClock.now(holding ? heldAt : now)
    }

    /// The clock a small card's time line goes by ("In 20 min", HAPPENING NOW): `now` wherever the screen is
    /// scrolled, as a big card's own minute clock. The hold keeps cards from leaving under the finger; it never
    /// stops their times (BP app break-it 12).
    func cardClock(at now: Date) -> Date {
        DailyClock.now(now)
    }

    /// The Town feed's column at `now`: your Event of the day on top, the first of `picks` still
    /// on or to come that hasn't had its one showing, unless you're Going (town-feed 41), never one you
    /// hid or whose host you muted (ticket 21); then the list, then past its line the mix (town-feed 92).
    /// Under the poster, the next `GoingSection.shown` of `going` (yours, soonest first) not over and not the poster's;
    /// under them, today's that bring you something (`TodaySection.events`, town-feed 96).
    /// All three as they were when Town came to show (`hold`), so none lands late and pushes the cards.
    func column(eventOfTheDay picks: [DailyEvent], now: Date, going: [DailyEvent] = [], fits: Set<String> = []) -> [TownFeedItem] {
        let held = hold(Beside(picks: picks, going: going, fits: fits))
        let picks = held.picks, going = held.going, fits = held.fits
        let top = DailyEvent.showing(picks.filter { !hides.isHidden($0.item) && (!postersGone.contains($0.id) || $0.item.isJoined) },
                                     now: posterClock(at: now), limit: 1).first
        posterOnTop = top?.id
        let ranked = shown
        let next = going.filter { $0.id != top?.id && !$0.isOver(posterClock(at: now)) }.prefix(GoingSection.shown)
        let above = Set([top?.id].compactMap { $0 } + next.map(\.id))
        let today = TodaySection.events(ranked.compactMap(\.card), leaving: above, fits: fits, now: posterClock(at: now))
        return TownFeedItem.town(ranked, eventOfTheDay: top, going: next.map(\.item), today: today) + past(ranked)
    }

    /// Covered, or with the first list just in: what has landed, kept. After that the kept one, each Event as it reads
    /// now, less what you left and with what you tapped Going to since.
    private func hold(_ read: Beside) -> Beside {
        guard !covered, var held = beside else {
            beside = read
            return read
        }
        let byID = Dictionary(read.picks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        held.picks = held.picks.map { byID[$0.id] ?? $0 }
        let had = Set(held.going.map(\.id))
        held.going = read.going.filter { had.contains($0.id) || actions?.goingTapped[$0.id] != nil }
        return held
    }

    /// The Splash screen lifts, or Town comes on screen: from here its cards keep their places.
    func uncover(at now: Date = Date()) {
        guard covered else { return }
        covered = false
        // Under the Splash screen nobody saw them: their second on screen starts now.
        for id in onScreen.keys { onScreen[id] = now }
    }

    // MARK: The mix (town-feed 92)

    /// The Events of the next 30 days not yet at their show-from day, and the ads of places you don't follow
    /// (town-feed 108), read once the ranked list's end comes near.
    private(set) var later: [TownFeedEntry] = []
    /// Each round of the mix, in `get_town_more`'s order: Events the list or `later` holds, and `later`'s ads.
    private(set) var rounds: [[TownMoreRow]] = []
    /// A round on its way: the column ends in a card's skeleton.
    private(set) var loadingMore = false
    /// Numbers the rounds' reads, so one that a new order or a new account overtook never lands.
    @ObservationIgnored private var moreRead = 0
    /// The last round put no card in the column: it came back empty (a town under 12 Events shows one round), or with
    /// only Events that have left or you hid. The end asks no more until a new order clears the rounds (town-feed 89).
    @ObservationIgnored private var lastRoundBlank = false
    /// When the last round failed: offline the end asks again only after `retryWait` (town-feed 89).
    @ObservationIgnored private var failedAt: Date?
    static let retryWait: TimeInterval = 5

    /// What shows past the ranked list: "You're all caught up", at once, so offline or between rounds the
    /// list still ends on it and it asks again when it comes back on screen; then the mix (town-feed 92), each round's
    /// Events in `get_town_more`'s order, drawn from the list's cards and the later ones, never one that has left or
    /// you hid or muted. Nothing past an empty list, which keeps its own quiet screen.
    func past(_ ranked: [TownFeedEntry]) -> [TownFeedItem] {
        guard !ranked.isEmpty else { return [] }
        let items = mix(ranked)
        if !rounds.isEmpty {
            switch items.last {
            case .again(_, let round)?, .ad(_, let round)?: lastRoundBlank = round != rounds.count - 1
            default: lastRoundBlank = true
            }
        }
        return [.caughtUp] + items
    }

    /// The mix's cards, round after round in `get_town_more`'s order, from `list`, the later Events and the ads: never one that
    /// has left or you hid or muted, or with `all` every one the phone holds, as `bigFrom` counts them.
    func mix(_ list: [TownFeedEntry], all: Bool = false) -> [TownFeedItem] {
        let at = holding ? heldClock : clock
        let on = later.filter { all || $0.leavesAt > at }
        let cards = Dictionary((list + on).compactMap(\.card).filter { all || !hides.isHidden($0) }.map { ($0.id, $0) },
                               uniquingKeysWith: { first, _ in first })
        let ads = Dictionary(on.compactMap(\.news).filter { all || !hides.isHidden(id: $0.id, host: $0.place) }
                                 .map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return rounds.enumerated().flatMap { round, rows in
            rows.compactMap { row -> TownFeedItem? in
                switch row.kind {
                case .again: cards[row.id].map { .again($0, round: round) }
                case .news: ads[row.id].map { .ad($0, round: round) }
                case .unknown: nil
                }
            }
        }
    }

    /// What the column's one-big-in-six rule counts over (town-feed 87): the feed's whole read, then the mix before
    /// what has left or you hid, so a card that goes never turns another big or small under a finger.
    var bigFrom: [TownFeedItem] {
        TownFeedItem.town(entries ?? [], eventOfTheDay: nil) + mix(entries ?? [], all: true)
    }

    /// Near the end of the column: the mix's next round. The first reads the later Events, then its order.
    /// One at a time; none past a round that drew nothing (town-feed 89); a failed one is asked again
    /// when the end comes near again, once `retryWait` has passed, and once by itself then, for a reader already
    /// at the very end, where no card comes on screen to ask (town-feed 92). `retrying`: that once.
    func loadMore(at now: Date = Date(), retrying: Bool = false) async {
        guard !loadingMore, let entries, !entries.isEmpty, !lastRoundBlank,
              failedAt.map({ now.timeIntervalSince($0) >= Self.retryWait }) ?? true else { return }
        loadingMore = true
        let mine = moreRead, round = rounds.count
        do {
            let newLater = round == 0 ? try await readLater() : later
            // What the phone holds: the list's Events in its order (no News, no posts), then the later ones and the ads,
            // never one the list still shows. What the column showed last: the list's Events before the first round,
            // then the round before's; `get_town_more` keeps the tail it needs.
            let ranked = shown
            let listed = ranked.compactMap(\.card).map(\.id)
            let inList = Set(ranked.map(\.id))
            let held = listed + newLater.map(\.id).filter { !inList.contains($0) }
            let last = rounds.last.map { $0.filter { $0.kind == .again }.map(\.id) } ?? listed
            let rows = try await readMore(round, held, last)
            guard mine == moreRead else { return }
            if round == 0 {
                readActions(newLater)
                later = newLater
            }
            rounds.append(rows)
            lastRoundBlank = rows.isEmpty
            failedAt = nil
        } catch {
            guard mine == moreRead else { return }
            failedAt = now
            Log.network("TownFeed: round \(round) past the list: \(error)")
            loadingMore = false
            guard !retrying else { return }
            await waitToRetry(Self.retryWait)
            // Not if a new order or a new account came (`clearMore`), or the end asked again meanwhile.
            guard mine == moreRead, failedAt == now else { return }
            await loadMore(at: now.addingTimeInterval(Self.retryWait), retrying: true)
            return
        }
        loadingMore = false
    }

    /// A new order or another account: what was past the old list goes, and a round still on its
    /// way is dropped when it lands.
    private func clearMore() {
        moreRead &+= 1
        later = []
        rounds = []
        loadingMore = false
        lastRoundBlank = false
        failedAt = nil
    }

    /// The events still on, in the database's order.
    var cards: [FeedCardItem] { shown.compactMap(\.card) }

    /// A News the feed holds, hidden or not: a link someone sent opens it (share-sheet 04).
    func news(_ id: String) -> TownNews? {
        for case .news(let news) in (entries ?? []).map(\.item) where news.id.lowercased() == id { return news }
        return nil
    }

    /// The same, timed: the hello pill's and the bell's "added" counts read these (added-pill 07).
    var events: [DailyEvent] { cards.compactMap(YouCalendar.event(from:)) }

    /// The News still on, in the database's order: what Search's typing finds (search-helpful 07).
    var news: [TownNews] { shown.compactMap(\.news) }

    /// When the next card leaves: the feed reads again then.
    var nextLeave: Date? {
        entries?.lazy.map(\.leavesAt).filter { $0 > self.clock }.min()
    }

    /// The feed went off screen: another tab, the map, an Event page, or the app left the
    /// foreground. Cards on screen long enough count first (a first card you never scrolled past too:
    /// Jesse, 2026-11-05); timing stops while away.
    /// `viewGone`: the screen itself went (a tab switch rebuilds it), so its cards will
    /// never report going off; they are forgotten, and a rebuilt screen's report again.
    func left(at now: Date = Date(), viewGone: Bool = false) {
        guard awaySince == nil else {
            if viewGone { onScreen = [:] }
            return
        }
        countOnScreen(at: now)
        // Not when a tab's slide-out has already reported every card off (swift-traps).
        if let top = topOnScreen { returnCard = top }
        if viewGone { onScreen = [:] }
        awaySince = now
        top?.leftAt = now
        returnY = scrollY
        holdGames(at: now)
    }

    /// The first card half on screen, in the list's order.
    private var topOnScreen: String? {
        shown.first { onScreen[$0.id] != nil }?.id
    }

    /// What `LeftOff` keeps of the feed, whichever of the shell and the feed hears of leaving first.
    var spot: (feed: [String], top: String?, y: CGFloat, poster: String?) {
        (shown.map(\.id), topOnScreen ?? returnCard, awaySince == nil ? scrollY : returnY, posterOnTop)
    }

    /// iOS shut the app down and you came back inside `awayLimit`: the list you left, in its order,
    /// minus what has left or you hid since, with what shows at launch here rather than a read's
    /// worth later. No Splash screen covers it, so what reads behind it moves nothing.
    func resume(_ left: LeftOff, at now: Date = Date()) {
        covered = false
        awaySince = left.at
        returnY = left.feedY
        returnCard = left.top
        resumed = true
        if let poster = left.poster { postersGone.remove(poster) }
        keptChecked = true
        guard let kept = kept() else { return }
        let byID = Dictionary(kept.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        showKept(left.feed.compactMap { byID[$0] }, at: now)
    }

    /// A kept list goes on screen while some card in it is still on, its hearts read first.
    private func showKept(_ list: [TownFeedEntry], at now: Date) {
        guard list.contains(where: { $0.leavesAt > now }) else { return }
        readActions(list)
        entries = list
        clock = now
    }

    /// What you did on each card, post and News in a list, read in the same turn it goes on
    /// screen so no heart disagrees with its page for a frame.
    private func readActions(_ list: [TownFeedEntry]) {
        actions?.read(list.compactMap(\.card))
        actions?.read(posts: list.compactMap(\.post))
        actions?.read(news: list.compactMap(\.news))
    }

    /// Whether this screen is the first after a restart: it draws as it was, with no rise-in. Once,
    /// so a tab switch later rises as ever.
    func takeResumed() -> Bool {
        defer { resumed = false }
        return resumed
    }

    /// The row `returnCard` is, as the column names it; nil once it's gone or past the kept list.
    var returnRow: String? {
        TownFeedItem.town(shown, eventOfTheDay: nil).first { $0.seenID == returnCard }?.id
    }

    /// The feed is back on screen, where it was; after an hour or more away, a relaunch too, a new top five is due.
    func cameBack(at now: Date = Date()) {
        guard let since = awaySince else { return }
        awaySince = nil
        // Cards still half on screen start their second over.
        for id in onScreen.keys { onScreen[id] = now }
        cameBackAt = now
        if hourAway(since, now) { roll(at: now) }
        holdGames(at: now)
    }

    /// The app is coming to the front. After an hour or more the list is covered again and a new top five due, which
    /// the read about to go out may land by itself: true, and the Splash screen plays over it (Jesse, 2026-12-26).
    func comingForward(at now: Date = Date()) -> Bool {
        guard let since = awaySince, hourAway(since, now) else { return false }
        covered = true
        landed = false
        roll(at: now)
        awaySince = now
        return true
    }

    private func hourAway(_ since: Date, _ now: Date) -> Bool {
        now.timeIntervalSince(max(since, top?.leftAt ?? .distantPast)) >= TownTop.after
    }

    /// The next order starts with a new top five, from the top.
    private func roll(at now: Date) {
        returnY = 0
        guard let top else { return }
        top.roll()
        rollDue = true
    }

    /// Reads behind the list on screen (coming back, a card leaving).
    func refresh(at now: Date = Date()) async {
        if let readOut, now.timeIntervalSince(readOut.since) < Self.joinFor {
            await readOut.task.value
            // That read left earlier, and this caller may be the leave timer: a card whose time is
            // up still goes, though no read carried this moment.
            clock = max(clock, now)
            return
        }
        await readAgain(at: now, freshOrder: false)
    }

    /// A neighbor blocked or unblocked: their posts go or may come back, and the list, with the one kept on the phone,
    /// is read again for their Events' cards. Never joins a read already out: it left before the block.
    func blockChanged(_ id: String, _ blocked: Bool, at now: Date = Date()) async {
        hides.blockChanged(id, blocked)
        await readAgain(at: now, freshOrder: false)
    }

    /// Retry, a new account: the new order, whatever is on screen. With no list, the skeleton shows
    /// while it reads; a quiet read (`refresh`) keeps the retry up instead (town-feed 47).
    func reload(at now: Date = Date()) async {
        if entries == nil { failed = false }
        await readAgain(at: now, freshOrder: true)
    }

    /// Your post is up: the new order, asked again up to 3 times while it comes without the post (a weak signal). A quiet
    /// read adds no card, so the post was in Town only after a pull.
    func reload(for post: String) async {
        await reload()
        for _ in 0..<3 where self.post(post) == nil {
            await waitToRetry(Self.retryWait)
            await reload()
        }
    }

    /// Pull to refresh: what you just saw goes up first, so the new order knows it, without holding
    /// the read up on a bad network. `beside`: the reads the column draws from beside the list, in before the new
    /// order lands and takes them with it.
    func pulled(at now: Date = Date(), beside: () async -> Void = {}) async {
        countOnScreen(at: now)
        let sending = Task { await views.send(at: now, always: true) }
        let giveUp = Task {
            try? await Task.sleep(for: FeedViews.sendWait)
            sending.cancel()
        }
        await beside()
        await sending.value
        giveUp.cancel()
        await reload(at: now)
    }

    /// A failed read keeps the list already showing, minus what has left; with no
    /// list, the feed shows its retry.
    ///
    /// The clock moves only once the read is done, and nothing is awaited after the
    /// list changes: `nextLeave` reads both, and the feed's leave timer is keyed on
    /// it, so changing either first cancelled the very read the timer had started.
    private func readAgain(at now: Date, freshOrder: Bool) async {
        // Reads overlap (the feed opening, the foreground, a new account): a slow one
        // that lands last must not overwrite a newer one's answer.
        latestRead &+= 1
        let thisRead = latestRead
        // Its own task, not the caller's: a view going away must not end a read others share.
        let task = Task { await land(thisRead, at: now, freshOrder: freshOrder) }
        readOut = (task, now)
        // The kept list shows while the read is out. It's looked for after the read is set up, so a
        // caller arriving while it unpacks joins this read rather than starting a second one.
        if entries == nil, !keptChecked {
            keptChecked = true
            let list = if let keptLater { await keptLater() } else { kept() }
            // A read may have landed while it was unpacked: then that read's list stands.
            if entries == nil, let list { showKept(list, at: now) }
        }
        await task.value
    }

    private func land(_ thisRead: Int, at now: Date, freshOrder: Bool) async {
        do {
            let new = try await read()
            guard thisRead == latestRead else { return }
            if let cameBackAt {
                let ms = Int(Date().timeIntervalSince(cameBackAt) * 1000)
                Log.ui("TownFeed: read in \(ms) ms after the feed opened, \(entries == nil ? "nothing" : "a kept list") on screen meanwhile")
                self.cameBackAt = nil
            }
            readActions(new)
            // A fresh read's comment counts, for each post and News whose comments were opened (BP app break-it 29);
            // never a kept list's, which is older than what the sheet left.
            CommentThread.read(posts: new.compactMap(\.post))
            CommentThread.read(news: new.compactMap(\.news))
            if entries == nil || freshOrder || covered {
                if rollDue {
                    top?.landed(new.map(\.id))
                    rollDue = false
                    rolls += 1
                }
                entries = new
                viewed = []  // a new feed load: each card may count once more
                clearMore()
                postersGone = postersShown
                beside = nil
            } else {
                let byID = Dictionary(new.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                // Scrolled down, a card the read no longer has (called off, say) keeps its place,
                // marked to leave at the top with the finished ones. At the top one on screen stays, and goes with a
                // read once it is off it; one below the screen goes now, which moves nothing you see.
                // A neighbor you blocked goes now, wherever you are: their Friends Event is one the read no longer has.
                entries = entries?.compactMap {
                    if byID[$0.id] == nil, let host = $0.card?.host, host.targetType == .profile,
                       hides.blockedIDs.contains(host.targetId) { return nil }
                    return byID[$0.id] ?? (holding ? TownFeedEntry(item: $0.item, leavesAt: min($0.leavesAt, now))
                                        : onScreen[$0.id] != nil ? $0 : nil)
                }
            }
            failed = false
            holdGames(at: now)
        } catch {
            guard thisRead == latestRead else { return }
            Log.network("TownFeed: \(error)")
            noSignal = SupabaseHTTP.noSignal(error)
            failed = true
        }
        clock = now
        landed = true
        readOut = nil
    }

    // MARK: Live scores (codebase-health-2 08)

    /// The feed's games to Live games while the feed is on screen, so it listens while one is played;
    /// none once it's gone. An Event page holds its own.
    private func holdGames(at now: Date) {
        let games = awaySince == nil ? (entries ?? []).compactMap(\.card).filter { $0.game != nil } : []
        live?.hold("town", games, at: now)
    }

    // MARK: Views and opens (ticket 20)

    /// Cards on screen long enough count now, as they would going off.
    private func countOnScreen(at now: Date) {
        for (id, since) in onScreen where now.timeIntervalSince(since) >= Self.viewAfter { counted(id) }
    }

    /// A card crossed half on screen, either way (`onScrollVisibilityChange`). Off after a
    /// second or more on screen, with the feed showing, is one view.
    func cardOnScreen(_ id: String, _ on: Bool, at now: Date = Date()) {
        if on {
            if onScreen[id] == nil { onScreen[id] = now }
        } else if let since = onScreen.removeValue(forKey: id), awaySince == nil,
                  now.timeIntervalSince(since) >= Self.viewAfter {
            counted(id)
        }
    }

    /// Once per card per feed load, and only for a card still in the list or on top as the poster.
    private func counted(_ id: String) {
        // Under the Splash screen nobody saw it.
        guard !covered, !viewed.contains(id) else { return }
        if id == posterOnTop {
            postersShown.insert(id)
            keepPosters(postersShown.sorted())
        }
        // Only the list's: nothing past the line counts a view (town-feed 92).
        let here = shown.first { $0.id == id }
        guard here != nil || id == posterOnTop else { return }
        viewed.insert(id)
        views.viewed(id, news: here?.isNews == true)
    }

    /// A new account: the last one's waiting views and hidden cards are not this one's.
    func accountChanged() {
        // The read out now was the old account's: it never lands, and nothing shares it.
        latestRead &+= 1
        readOut = nil
        // Its own poster, Going and Today come in with its list.
        covered = true
        landed = false
        beside = nil
        clearMore()
        views.reset()
        viewed = []
        onScreen = [:]
        keepPosters([])
        postersShown = []
        postersGone = []
        hides.reset()
    }

    // MARK: Not interested and Mute (ticket 21)

    /// Unmute from the Muted list (`FeedHides.unmute`): the host's Events come back with a fresh read.
    func unmute(_ host: MutedHost, at now: Date = Date()) async {
        if await hides.unmute(host) { await reload(at: now) }
    }

    /// The list the last live read left on disk, or nil when there is none or it no
    /// longer decodes.
    private static func keptOnDisk() -> [TownFeedEntry]? {
        guard let data = TownFeedCache.load(),
              let lines = try? CommunityAPI.townFeedLines(from: data) else { return nil }
        return lines.map(entry)
    }

    /// The lines `keptOnDisk` reads, read and unpacked off the main thread (`keptLater`).
    @concurrent
    private nonisolated static func keptLines() async -> [TownFeedLine]? {
        TownFeedCache.load().flatMap { try? CommunityAPI.townFeedLines(from: $0) }
    }

    /// A line of the feed as its entry: an event's card, or news as it came (ticket 35).
    static func entry(_ line: TownFeedLine) -> TownFeedEntry {
        switch line {
        case .event(let row): entry(row)
        case .news(let news): TownFeedEntry(item: .news(news), leavesAt: news.leavesAt)
        case .post(let post): TownFeedEntry(item: .post(post), leavesAt: post.leavesAt)
        }
    }

    /// A row as the card a club's event gets. Whether its Going and Heart may be shown
    /// or changed is `RealLifeActions.canAct`'s, so a card read before the quiet account
    /// arrived offers Join and the heart once it has.
    static func entry(_ row: TownFeedRow) -> TownFeedEntry {
        TownFeedEntry(card: card(row), leavesAt: row.leavesAt)
    }

    static func card(_ row: TownFeedRow) -> FeedCardItem {
        var card = FeedCardItem(row.event)
        card.why = row.reason.flatMap { FeedCardMenu.line(reason: $0, name: row.reasonName) }
        card.followed = row.reason == "follow" ? row.reasonName : nil
        card.reasonIsYours = row.reason.map(TodaySection.reasons.contains) ?? false
        card.likeCount = row.heartCount
        card.isLiked = row.hearted
        card.groupID = row.groupID
        card.inGroup = row.inGroup
        return card
    }
}
