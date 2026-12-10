//
//  DailyPage.swift
//  Block Party — the Block Party tab (Daily until BP app five-tabs 04): the neighbour's own page
//  for today. People you may know left it in five-tabs 04: Friends and Profiles hold them.
//
//  Top to bottom (`docs/plans/daily-tab/SPEC.md` in the BP app folder): the wordmark and the
//  Town's logo, the week, the topics (daily-tab 19, `DailyTop.swift`), Event of the
//  day as the Town tab's poster, then Friends are going, Suggestions, Following and For you,
//  on plain paper (no yellow: Jesse, 2026-10-21). Tap a day in the week and the page turns to it
//  (daily-tab 16).
//  A section with nothing in it is left out. Spotlight left the page on 2026-11-18 (Jesse: "remove
//  spotlight from app for now", BP app backlog 35). What you're Going
//  to lives on the You tab (BP app docs/plans/you-tab).
//

import SwiftUI

/// Daily's page sizes. The low sun, the tilt and the Spotlight card's sizes left with Spotlight
/// (BP app backlog 35).
nonisolated enum DailyMetric {
    static let side: CGFloat = 18
    /// Clears the floating tab bar: the same 96 the other tab scrollers reserve.
    static let tabBarClearance: CGFloat = 96

    /// The first section sits this far under the week's faces, or the topics under them. Picked on
    /// the Figma drafts (2026-10-21): no Reference has a week over a page like this one. Above the
    /// week, the wordmark and the Town's logo (`DailyTopMetric`, daily-tab 19).
    static let weekToSection: CGFloat = 24
    /// Another day's page: the last one fades out this fast, then the picked one fades in
    /// (guessed; no Reference recording).
    static let dayFadeOut: Double = 0.1
    static let dayFade: Double = 0.2
    /// The plain paper's height under the week on a day with nothing in it, or one still being read.
    static let emptyHeight: CGFloat = 420
    /// The clock's frosted edge comes in over this much scroll, as the week slides under the
    /// clock. At rest and pulled down it is gone. Picked.
    static let edgeFade: CGFloat = 20

    /// Between the sections, and from a section's label to what it labels: MEASURED from
    /// Airbnb's trips page (the gap between one trip's card and the next city's heading,
    /// and from that heading to its card), Daily's first Reference.
    static let eventSectionTop: CGFloat = 38
    /// Between Event of the day's posters on a busy day; the next one's edge shows by this
    /// much less than the page margin. Picked.
    static let eventGap: CGFloat = 10

    /// Following, MEASURED from Jesse's Reference: Instagram's activity rows
    /// (`references/daily-following/instagram-activity.jpg` in the BP app folder, an
    /// @3x 393pt screen): a 44pt round photo, 13pt to the words, a 44pt photo with 8pt
    /// corners on the right, rows 64pt apart. The rows start at `side` (18) where
    /// Instagram's start at 16, as the other Daily sections do.
    static let followingPhoto: CGFloat = 44
    static let followingPhotoRadius: CGFloat = 8
    static let followingGap: CGFloat = 13
    /// Above and below each row's 44pt photos, for Instagram's 64pt rows.
    static let followingRowInset: CGFloat = 10
    /// From the last row to the first post or News card under it, and between the cards (picked at
    /// daily-tab 23's Check-in 1; BP app `references/following-posts/SPEC.md`).
    static let followingCardGap: CGFloat = 12
}

#if DEBUG
/// `-daily-samples`: Daily's sample Event of the day, Suggestions and Following, for
/// design work. Without it a test build shows only what's real, as the App Store build does
/// (Jesse, 2026-10-20).
nonisolated enum DailySamples {
    static let on = LaunchFlags.has(.dailySamples)
}
#endif

/// The Town clock as Daily reads it: the low sun and Event of the day both run on it.
nonisolated enum DailyClock {
    static func now(_ date: Date) -> Date {
        #if DEBUG
        // `-daily-hour <h>` holds it at that hour of today in the Town, so morning and
        // evening can be shot at any time of day.
        if let hour = LaunchFlags.value(.dailyHour).flatMap({ Double($0) }) {
            let calendar = Town.gregorian
            return calendar.startOfDay(for: date).addingTimeInterval(hour * 3600)
        }
        #endif
        return date
    }
}

/// What one day's page shows under the week, section by section.
struct DailyLists {
    var events: [DailyEvent]
    var friendsGoing: [DailyEvent]
    var suggestions: [DailyEvent]
    var following: [DailyFollowing]
    /// Under Following's rows (daily-tab 23): posts from who you follow and the followed places' News.
    var followingCards: [DailyFollowingCard]
    /// Under Following (daily-tab 25): the Town feed's Events of the week, posts and News for you,
    /// on today's page under Best of only. With any, Suggestions' row folds into it.
    var forYou: [TownFeedEntry] = []
    /// Today's page from 5 PM once its Event of the day is over: tomorrow's, under "Tomorrow" (BP app first-look 01, 11).
    var tomorrow: [DailyEvent] = []

    /// Suggestions' row shows only where For you doesn't take it in (Jesse at daily-tab 25's Check-in 1).
    var showsSuggestions: Bool { forYou.isEmpty }

    /// Every event on the page, for its topics.
    var items: [FeedCardItem] {
        (events + tomorrow + friendsGoing + suggestions).map(\.item) + following.map(\.event.item)
    }

    /// The hour (Town clock) from which today's page, its Event of the day over, shows tomorrow's: as soon as tonight's
    /// ends (Jesse at first-look 11, "yes it should"; 9 PM before).
    static let tomorrowFrom = 17

    /// `day`'s sections, `week` being today and the six days after it. Each leaves out what one
    /// above it shows (SPEC.md); a topic keeps only its own. `picks` are the day's Event of the day
    /// picks, `cards` the Town feed's, `posts` its neighbours' posts, `news` the followed places' News,
    /// `feed` the Town feed's whole list in its order, for For you. `games`: the Event calendar's (Search's read), where
    /// a Sports pick finds the day's games the Town feed leaves out (BP app game-card 38). `friendGames`: the calendar's
    /// games a friend is Going to that the feed leaves out, for Friends are going (game-card 42). `follows`: what you follow
    /// as the hello pill read it, for Following's pictures (nil before that read).
    static func make(day: DailyWeekDay, week: [DailyWeekDay], now: Date, picks: [DailyEvent],
                     tomorrowPicks: [DailyEvent] = [],
                     cards: [FeedCardItem], posts: [TownPost] = [], news: [TownNews] = [],
                     feed: [TownFeedEntry] = [], games: [DailyEvent] = [], friendGames: [FeedCardItem] = [],
                     follows: [FollowRow]? = nil,
                     interests: [String], topic: String?,
                     isGoing: (FeedCardItem) -> Bool, isHearted: (FeedCardItem) -> Bool) -> DailyLists {
        let isToday = day == week.first
        // Another day's sections read from its midnight, so all of that day is still to come.
        let clock = isToday ? now : day.start
        let fits = { (item: FeedCardItem) in topic.map { DailyTopic.matches(item, $0) } ?? true }
        let events = DailyEvent.showing(picks.filter { fits($0.item) }, now: clock, limit: 3)
        // At night today is over: the top looks to tomorrow (Jesse, first-look 01), and the page stays today's.
        let night = isToday && events.isEmpty && Town.gregorian.component(.hour, from: now) >= tomorrowFrom
        // Only ones that start tomorrow: a festival already on tonight would say Now under Tomorrow.
        let tomorrow = night ? DailyEvent.showing(tomorrowPicks.filter { fits($0.item) && Town.day($0.starts) > Town.day(now) },
                                                  now: clock, limit: 3) : []
        // Today looks a week ahead; a day picked in the week, that day (Jesse, daily-tab 21).
        let friendDays = Set(isToday ? week.map(\.id) : [day.id])
        // What you follow is Following's: what that section shows, no section above takes
        // (school-activities 03).
        let following = DailyFollowing.showing(
            DailyFollowing.today(from: cards, day: day.id, later: isToday ? Set(week.dropFirst().map(\.id)) : [],
                                 now: clock, follows: follows)
                .filter { row in topic.map { DailyTopic.matches(row, $0) } ?? true },
            now: clock, without: events + tomorrow, limit: 10)
        // The cards under the rows: today's page under Best of only; a topic, or another day in the week,
        // shows the rows alone (Jesse at daily-tab 23's Check-in 1).
        let followingCards = isToday && topic == nil
            ? DailyFollowingCard.today(posts: posts, news: news, rows: following.count, now: clock) : []
        // Only the day's own: Friends going looks a week ahead, and keeps a friend's Friday plan Following also lists.
        let followed = Set(following.filter { Town.day($0.event.starts) == day.id }.map(\.event.id))
        // A game reaches the Town feed only when you follow one of its teams or it is a Big game (BP app game-card 38,
        // Jesse 2026-11-30: "people can find games in bp tab"): a Sports pick gets the day's others back here, after
        // the feed's own in Suggestions and For you.
        let inFeed = Set(cards.map(\.id))
        let dayGames = interests.contains("watch_sports")
            ? games.filter { $0.item.game != nil && $0.item.eventDate == day.id && !inFeed.contains($0.id) } : []
        let cards = cards.filter { !followed.contains($0.id) }
        let friendsGoing = (DailyEvent.sampleFriendsGoing(now: clock)
            ?? DailyEvent.friendsGoing(from: cards + friendGames, days: friendDays, now: clock, without: events))
            .filter { fits($0.item) }
        // Suggestions never offer what you're Going to or hearted (SPEC.md; a heart is a save, BP app inside-cards 16).
        func left(_ item: FeedCardItem) -> Bool { fits(item) && !isGoing(item) && !isHearted(item) }
        let suggestions = DailyEvent.sampleSuggestions(now: clock).map {
            DailyEvent.showing($0.filter { left($0.item) }, now: clock, without: events + friendsGoing,
                               limit: DailyRowMetric.limit)
        } ?? Array((DailyEvent.suggestions(from: cards, day: day.id, interests: interests, now: clock,
                                           without: events + friendsGoing, left: left)
                    // Every one of the day's games, whatever its words: a swim meet names no Sports word.
                    + DailyEvent.suggestions(from: dayGames.map(\.item), day: day.id, interests: [], now: clock,
                                             without: events + friendsGoing, left: left))
            .prefix(DailyRowMetric.limit))
        // For you: today's page under Best of only, as Following's cards; nothing a section above shows.
        let forYou = isToday && topic == nil
            ? DailyForYou.picks(from: feed + dayGames.map { TownFeedEntry(card: $0.item, leavesAt: $0.ends) },
                                days: week.map(\.id), interests: interests,
                                shown: Set((events + tomorrow + friendsGoing).map(\.id)).union(followed)
                                    .union(followingCards.map(\.entryID)),
                                now: clock)
            : []
        return DailyLists(events: events, friendsGoing: friendsGoing, suggestions: suggestions, following: following,
                          followingCards: followingCards, forYou: forYou, tomorrow: tomorrow)
    }
}

struct DailyPage: View {
    /// Today's Event of the day picks as read (`EventOfTheDay`); the page leaves out what's over.
    let events: [DailyEvent]
    /// The day picked in the week, nil for today. Kept in `MainTabsView`, so it stays while you
    /// switch tabs, and a new launch opens on today.
    @Binding var picked: String?
    /// The week's other days' picks.
    let dayPicks: DailyDayPicks
    /// The friends going each day (`DailyWeek.friendsGoing`).
    let friends: [String: [FeedFriend]]
    /// The Town feed's cards, which Friends are going and Suggestions read (daily-tab 20 and 21).
    let cards: [FeedCardItem]
    /// The Town feed's posts and the followed places' News (`FollowingNews`), for Following's cards
    /// (daily-tab 23).
    var posts: [TownPost] = []
    var news: [TownNews] = []
    /// The Town feed's whole list in its order, for For you (daily-tab 25).
    var feed: [TownFeedEntry] = []
    /// The Event calendar's games a friend is Going to that the feed leaves out (`DailyEvent.friendGames`, BP app
    /// game-card 42), for Friends are going.
    var friendGames: [FeedCardItem] = []
    /// The Event calendar's Events by day (`SearchModel.calendarDays`), the week's photo circles; nil until read.
    var calendar: [Date: [DailyEvent]]? = nil
    /// The week's calendar button: the Event calendar on its own page, on the day the week shows (five-tabs 13).
    var openCalendar: (Date) -> Void = { _ in }
    /// A pull to refresh: today's picks and Following read again (backlog 20; Jesse, 2026-12-02).
    var refresh: () async -> Void = {}
    @Environment(RealLifeActions.self) private var actions
    /// Its hides and mutes, for the calendar's games (BP app game-card 38).
    @Environment(TownFeed.self) private var townFeed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// How far the page has scrolled, held only up to `edgeFade`.
    @State private var scrolled: CGFloat = 0
    /// The topic picked under the week (daily-tab 19), nil for "Best of": everything.
    @State private var topic: String?
    /// How far the page is pulled, and the read out now: the Town feed's loop reads it (town-feed 69).
    @State private var refreshPull = RefreshPull()
    /// When the page came on screen or was last pulled: its lists hold what they showed then (first-look 10).
    @State private var heldAt: Date?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = DailyClock.now(context.date)
            let days = DailyWeek.days(from: now)
            page(now: now, listsAt: Self.listsAt(held: heldAt.map(DailyClock.now), now: now), days: days,
                 shown: DailyWeek.shown(picked: picked, today: days[0].id))
        }
        // The clock stays black over the posters, as on the Town feed
        // (taste.md: the status bar stays dark along with the bar; daily-tab 26).
        .onScreen {
            heldAt = .now
            AppearanceStore.shared.holdClock("daily", true)
        } disappear: {
            heldAt = nil
            AppearanceStore.shared.holdClock("daily", false)
        }
        // Back from the background is an open too: what ended meanwhile leaves.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, heldAt != nil { heldAt = .now }
        }
    }

    /// The clock the lists are made at: the minute the page came on screen or was pulled, so nothing ending drops
    /// out from under a reader and moves the cards (Instagram's feed holds still, first-look 10); the words under
    /// them still count each minute. Held from the minute's start, as the timeline's `now` is, so nothing leaves at
    /// the first tick; past midnight with the page still open, from the new Town day's start.
    static func listsAt(held: Date?, now: Date) -> Date {
        guard let held else { return now }
        let minute = Town.gregorian.dateInterval(of: .minute, for: held)?.start ?? held
        guard Town.day(minute) == Town.day(now) else { return Town.gregorian.startOfDay(for: now) }
        return min(minute, now)
    }

    private func page(now: Date, listsAt: Date, days: [DailyWeekDay], shown: String) -> some View {
        let day = days.first { $0.id == shown } ?? days[0]
        let isToday = day == days[0]
        let interests = Interests.get()
        func lists(_ topic: String?) -> DailyLists {
            DailyLists.make(day: day, week: days, now: listsAt, picks: isToday ? events : dayPicks.picks[day.id] ?? [],
                            tomorrowPicks: isToday && days.count > 1 ? dayPicks.picks[days[1].id] ?? [] : [],
                            cards: cards, posts: posts, news: news, feed: feed,
                            // The day's Events, for a Sports pick's games (BP app game-card 38); one you hid or whose
                            // host you muted stays out, as on Town.
                            games: (calendar?[day.start] ?? []).filter { !townFeed.hides.isHidden($0.item) },
                            friendGames: friendGames,
                            follows: HelloInbox.shared.follows,
                            interests: interests, topic: topic,
                            isGoing: { actions.going($0).isGoing }, isHearted: { actions.heart($0).isHearted })
        }
        let all = lists(nil)
        // The day's topics come from all it has. A topic the day lacks reads as "Best of" there and
        // comes back on a day that has it: the topic stays picked across the week (picked).
        let topics = DailyTopic.topics(for: all.items, mine: interests)
        let topic = self.topic.flatMap { topics.contains($0) ? $0 : nil }
        let onPage = topic == nil ? all : lists(topic)
        // A day still being read, offline, or with nothing in it shows plain paper under the week, with
        // no words; it fills in once a read answers (Jesse, BP app daily-tab 29).
        let blank = (!isToday && dayPicks.picks[day.id] == nil)
            || (onPage.items.isEmpty && onPage.following.isEmpty
                && onPage.followingCards.isEmpty && onPage.forYou.isEmpty)
        return ZStack {
            Hue.paper.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    // The Town feed's pull-to-refresh loop, in the gap above the masthead.
                    RefreshLoop(pull: refreshPull, held: 0)
                    DailyMasthead()
                    DailyWeekRow(days: days, shown: shown, friends: friends,
                                 events: DailyWeek.photoFirst(days, in: calendar)) { tapped in
                        withAnimation(reduceMotion ? nil : Motion.select) {
                            picked = tapped == days[0] ? nil : tapped.id
                        }
                    } openCalendar: {
                        openCalendar(day.start)
                    }
                    .padding(.top, DailyTopMetric.toWeek)
                    // The system's selection tick on a tap, and only then (not at midnight).
                    .sensoryFeedback(.selection, trigger: picked)
                    // Always there, "Best of" alone on a day with no topics, so the page under it
                    // never jumps while another day reads.
                    DailyTopicRow(topics: topics, picked: topic) { tapped in
                        withAnimation(reduceMotion ? nil : Motion.select) { self.topic = tapped }
                    }
                    .padding(.top, DailyTopMetric.toTopics - DailyTopMetric.topicTapExtra)
                    .sensoryFeedback(.selection, trigger: self.topic)
                    // The last day's page fades out, then the picked day's fades in, in the same
                    // spot, so the two never sit on top of each other.
                    ZStack(alignment: .top) {
                        // The cards' chips count from now ("In 3 days"), though the day's are
                        // picked from its midnight.
                        sections(lists: onPage, blank: blank, now: now)
                            .id("\(day.id) \(topic ?? "")")
                            .transition(reduceMotion ? .identity : .asymmetric(
                                insertion: .opacity.animation(.easeOut(duration: DailyMetric.dayFade).delay(DailyMetric.dayFadeOut)),
                                removal: .opacity.animation(.easeIn(duration: DailyMetric.dayFadeOut))))
                    }
                    Color.clear.frame(height: DailyMetric.tabBarClearance)
                }
            }
            .scrollRun()
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                min(max(geometry.contentOffset.y + geometry.contentInsets.top, 0), DailyMetric.edgeFade)
            } action: { _, offset in scrolled = offset }
            .onScrollGeometryChange(for: RefreshPull.Scroll.self) { geometry in
                RefreshPull.Scroll(top: -geometry.contentOffset.y, inset: geometry.contentInsets.top)
            } action: { _, scroll in
                refreshPull.scrolled(scroll)
            }
            // Apple's pull and held gap, its swirl hidden by the loop; its own task, as the Town feed's, so the
            // lap isn't cut short when the new picks land.
            .refreshable {
                await Task { await read(day: day, isToday: isToday) }.value
            }
        }
        // Today's are `EventOfTheDay`'s; a picked day reads at once, and the rest of the week reads
        // behind it, one day at a time, so a tap usually finds its day already there.
        .visitTask(id: day.id) { if !isToday { await dayPicks.refresh(day) } }
        .visitTask(id: days[0].id) {
            for other in days.dropFirst() {
                // Leaving Daily calls the rest off; they read when Daily opens again.
                guard !Task.isCancelled else { return }
                await dayPicks.refresh(other)
            }
        }
        // The Town feed's frosted band behind the clock, so the page blurs under it;
        // it comes in with the first bit of scroll.
        .statusEdge(opacity: scrolled / DailyMetric.edgeFade)
    }

    /// A pull's read, as the Town feed's: today and Following, and the picked day, then the rest of one lap.
    private func read(day: DailyWeekDay, isToday: Bool) async {
        guard refreshPull.reading == nil else { return }
        refreshPull.reading = .pull
        let began = Date.now
        await refresh()
        if !isToday { await dayPicks.refresh(day, force: true) }
        // What's over leaves with the pull.
        heldAt = .now
        try? await Task.sleep(for: .seconds(LoopRide.rest(afterReading: Date.now.timeIntervalSince(began))))
        refreshPull.reading = nil
    }

    @ViewBuilder
    private func sections(lists: DailyLists, blank: Bool, now: Date) -> some View {
        if blank {
            Color.clear.frame(height: DailyMetric.emptyHeight)
        } else {
            VStack(spacing: DailyMetric.eventSectionTop) {
                // Event of the day first (Jesse, daily-tab 18).
                if !lists.events.isEmpty { EventOfTheDaySection(events: lists.events, now: now) }
                else if !lists.tomorrow.isEmpty {
                    EventOfTheDaySection(events: lists.tomorrow, now: now, chip: "Tomorrow")
                        // Tomorrow's read can land after the page: it fades in rather than pops.
                        .transition(.opacity)
                }
                if !lists.friendsGoing.isEmpty { FriendsGoingSection(events: lists.friendsGoing, now: now) }
                if lists.showsSuggestions, !lists.suggestions.isEmpty {
                    SuggestionsSection(events: lists.suggestions, now: now)
                }
                if !lists.following.isEmpty || !lists.followingCards.isEmpty {
                    FollowingSection(items: lists.following, cards: lists.followingCards, now: now)
                }
                if !lists.forYou.isEmpty { ForYouSection(entries: lists.forYou) }
            }
            .animation(reduceMotion ? nil : Motion.smooth, value: lists.tomorrow.map(\.id))
            .padding(.top, DailyMetric.weekToSection)
        }
    }
}

/// A section's small label, centred: SF Mono, as in the Reference's typewriter-style
/// label (Jesse, 2026-09-30). The names are working names; Jesse writes the final words.
struct DailySectionLabel: View {
    let title: String
    let ink: Color

    var body: some View {
        Text(title.uppercased())
            .font(.monoMedium(11).monospaced()).tracking(1.5)
            .foregroundStyle(ink)
            .accessibilityAddTraits(.isHeader)
    }
}
