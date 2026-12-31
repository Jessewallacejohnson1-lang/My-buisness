//
//  AppSession.swift
//  Block Party — the models every tab shares, and what happens to them when the shell comes up,
//  the account changes, the app comes back or it goes away (BP app codebase-health 22). The shell
//  holds one.
//
//  A model that keeps an account's state joins here: a property, its line in `accountChanged`,
//  and its check in `AppSessionTests`, so the last account's Going or Liked never shows under
//  the next one.
//

import SwiftUI

@MainActor
final class AppSession {
    /// Each Event's Going, Heart and Save for the session, which the Town feed's reads set and
    /// every card and event page reads, so they agree (BP app docs/plans/real-life-actions).
    let actions: RealLifeActions
    /// The Town feed's events, kept here so coming back to Town shows the list it left while
    /// it reads again behind it.
    let townFeed: TownFeed
    /// Every game's newest score while it's played, for the Town feed's cards, an Event page from any
    /// tab and the map, on the app's one `club_events` connection (BP app codebase-health-2 08).
    let liveGames: LiveGames
    /// Search's places and recents, kept so the tab doesn't fetch the Town's places again each
    /// time it comes back.
    let searchModel: SearchModel
    /// The Event calendar's year (codebase-health-4 03), once, for Search, the Week at the top of Friends, the map,
    /// Place pages and Friends are going. Search's typing finds its Events.
    let calendar: EventCalendarModel
    /// The Town's Groups, once, for every screen that shows one (codebase-health-3 08). Each read tells `actions`
    /// who's in what, and each change Search's shelf.
    let groups: GroupsModel
    /// Friend requests, friends and the dot on the Friends tab, so a row and a person's page
    /// agree (BP app docs/plans/friends, ticket 03).
    let friendsBook: FriendsBook
    /// Your chats, the unread dot and their live updates (BP app five-tabs 05).
    let chats: ChatBook
    /// The You tab's three weeks of Going, kept like the Town feed's.
    let you: YouModel
    /// You's Liked list (inside-cards 16, Saved's before it), kept the same way.
    let likes: YouModel
    /// Event of the day, the Town feed's top (event-card 03; daily-tab 14).
    let eventOfTheDay: EventOfTheDay
    /// Event of the day for the next days, for You's empty day (daily-tab 16, first-look 06).
    let dayPicks: DailyDayPicks
    /// What the bell holds: Events you follow or are Going to that were canceled or moved (BP app
    /// docs/plans/school-activities, ticket 04).
    let notices: Notices
    /// Your profile (codebase-health-2 09): the You tab, the tab bar's photo, New post's name line.
    /// The root view makes it, since it reads while onboarding is up, before the shell exists.
    let profile: ProfileModel
    /// What the hello pill says next, and its reads (codebase-health-2 14). No line in `accountChanged`:
    /// it keeps no account's data, only when it last read and the phone's own cut-offs.
    let helloPill: HelloPill
    /// Where a tap goes: the shell's stack, the map and the business page over it (codebase-health-3 06).
    let opener: Opener
    /// The Place this account runs or waits on (business-accounts 03).
    let owner: OwnerModel
    private let hello: HelloInbox
    private let supabase: Supabase
    private let phone: UserDefaults

    init(actions: RealLifeActions, townFeed: TownFeed, searchModel: SearchModel, friendsBook: FriendsBook,
         you: YouModel, likes: YouModel, eventOfTheDay: EventOfTheDay, dayPicks: DailyDayPicks,
         notices: Notices, profile: ProfileModel, hello: HelloInbox,
         supabase: Supabase, liveGames: LiveGames? = nil, chats: ChatBook? = nil, groups: GroupsModel? = nil,
         phone: UserDefaults = .standard) {
        let groups = groups ?? GroupsModel(supabase: supabase)
        self.groups = groups
        self.actions = actions
        self.townFeed = townFeed
        self.liveGames = liveGames ?? LiveGames(listen: { _ in })
        let chats = chats ?? ChatBook(supabase: supabase)
        self.chats = chats
        actions.memberWritten = { member in
            Task { await chats.refresh() }
            // A private Group you left isn't yours to walk back into, and one still waiting goes (start-a-group 09).
            if !member { Task { await groups.read(fresh: true) } }
        }
        groups.onRead = { [weak actions] in actions?.read($0) }
        groups.isMember = { [weak actions] in actions?.member($0).isMember ?? $0.joined }
        groups.onChange = { [weak searchModel] in searchModel?.show($0) }
        searchModel.readGroups = { [weak groups] in await groups?.read() }
        // A hide leaves the calendar at once; once it reaches the server, which leaves it out too, the calendar reads again
        // (BP app backlog 20).
        townFeed.hides.hid = { [weak calendar = searchModel.calendar] in calendar?.drop($0) }
        townFeed.hides.landed = { [weak calendar = searchModel.calendar] in calendar?.reread() }
        self.searchModel = searchModel
        calendar = searchModel.calendar
        self.friendsBook = friendsBook
        friendsBook.blockChanged = { [weak townFeed, weak calendar = searchModel.calendar] id, blocked in
            calendar?.reread()
            Task { await townFeed?.blockChanged(id, blocked) }
        }
        self.you = you
        self.likes = likes
        self.eventOfTheDay = eventOfTheDay
        self.dayPicks = dayPicks
        self.notices = notices
        self.profile = profile
        self.hello = hello
        helloPill = HelloPill(reads: .live(you: you, groups: groups, townFeed: townFeed, friendsBook: friendsBook,
                                                    supabase: supabase),
                              inbox: hello, phone: phone)
        self.supabase = supabase
        self.phone = phone
        owner = OwnerModel(supabase: supabase, search: searchModel)
        opener = Opener(search: searchModel, feed: townFeed, actions: actions, groups: groups, friends: friendsBook)
        opener.readPost = { [api = CommunityAPI(supabase)] in await api.post($0) }
        opener.readInsight = { [api = InsightsAPI(db: supabase)] crowd in
            let mine = OwnerModel.Mine(target: crowd.target, state: .linked, kind: crowd.kind)
            return try? await api.read(mine, days: 90).items.first { $0.id == crowd.eventId }
        }
        opener.readChats = { [weak chats] in
            await chats?.refresh()
            return chats?.chats
        }
        // The pencil's sheet and a Profile open a chat on the shell's stack. Weak: `actions` holds `chats` already.
        chats.push = { [weak self] in self?.opener.push($0) }
        chats.eventsToSend = { [weak self] in await self?.eventsToSend() ?? [] }
    }

    /// A chat's +: your Going and your hearts, read now if nothing has read them yet, else the Town's.
    func eventsToSend(now: Date = Date()) async -> [FeedCardItem] {
        if you.going == nil { await you.refresh() }
        if likes.going == nil { await likes.refresh() }
        return ChatLook.eventsToSend(
            going: YouCalendar.going(read: you.going ?? [], tapped: Array(actions.goingTapped.values),
                                     isGoing: { self.actions.going($0).isGoing }, first: YouCalendar.firstDay(of: now)),
            liked: YouCalendar.liked(read: likes.going ?? [], tapped: Array(actions.likedTapped.values),
                                     isLiked: { self.actions.heart($0).isHearted }, now: now),
            town: townFeed.cards, now: now)
    }

    /// The live models, or the DEBUG samples each one's launch flags pick. Every one reads and
    /// writes through `supabase`, the app's one client (`Supabase.app`) unless a test hands it a
    /// fake, so none of them can go around the account the session is on. `phone` is where the
    /// models keep what stays on the phone; a test hands its own.
    convenience init(profile: ProfileModel, supabase: Supabase? = nil, phone: UserDefaults? = nil) {
        let supabase = supabase ?? .app
        let actions = RealLifeActions(supabase: supabase)
        let live = LiveGames(supabase: supabase)
        // The Event calendar is the session's; Search's typing reads it.
        let calendar = EventCalendarModel(supabase: supabase)
        self.init(actions: actions, townFeed: TownFeed(supabase: supabase, actions: actions, live: live),
                  searchModel: SearchModel(supabase: supabase, defaults: phone ?? .standard, actions: actions,
                                           calendar: calendar),
                  friendsBook: FriendsBook(supabase: supabase, keep: phone ?? .standard), you: YouModel(supabase: supabase),
                  likes: YouModel.likes(supabase: supabase), eventOfTheDay: EventOfTheDay(supabase: supabase),
                  dayPicks: DailyDayPicks(supabase: supabase),
                  notices: Notices(supabase: supabase, keep: phone ?? .standard),
                  profile: profile,
                  hello: phone.map { HelloInbox(keep: $0) } ?? .shared,
                  supabase: supabase, liveGames: live, chats: ChatBook(supabase: supabase, sockets: true),
                  phone: phone ?? .standard)
    }

    /// The shell came up: today's open and onboarding's follows, then its reads side by side, so a
    /// slow one holds up nothing. Runs for as long as the shell is up: the Town feed's views and
    /// opens go up every 30 seconds, on any tab and under a pushed page (ticket 20), and the shell
    /// going cancels the lot. The DEBUG demo screens outside the shell never send.
    func launched(sendEvery: Duration = .seconds(FeedViews.sendEvery)) async {
        // Who the share sheet's people row lists and sends through (BP app share-sheet 01). Here, not at `init`: the
        // shell's view makes a session each time it is drawn and keeps only the first, and the share sheet holds these
        // weakly.
        ShareCenter.shared.chats = chats
        ShareCenter.shared.friends = friendsBook
        ShareCenter.shared.groups = groups
        // An alert for the chat on screen drops no banner (notifications 03); here for the same reason, a global.
        Push.openChatID = { [weak chats] in chats?.open?.chatID }
        recordOpen()
        takeFollows()
        await withDiscardingTaskGroup { jobs in
            // Search's places, so a Place host opens its page from the first tap.
            jobs.addTask { @MainActor in if !self.searchModel.placesLoaded { await self.searchModel.load() } }
            jobs.addTask { await self.friendsBook.refreshDot() }
            jobs.addTask { await self.owner.refresh() }
            // Canceled or moved since you last looked.
            jobs.addTask { await self.notices.refresh() }
            jobs.addTask {
                while !Task.isCancelled {
                    try? await Task.sleep(for: sendEvery)
                    await self.townFeed.views.send()
                }
            }
        }
    }

    /// The account changed (`AuthStore.accountKey`): another one, none, or the same one logged in
    /// for real. Every model lets go of the last account here, in this turn, before anything is
    /// read for the new one. Answers once the new account's reads are done, for tests.
    @discardableResult
    func accountChanged(from old: String?, to new: String?, signedIn: Bool) -> Task<Void, Never> {
        var reads: [Task<Void, Never>] = []
        if old != new {
            // The last one's acceptances leave the hello pill and the bell (hello-drop 06); the
            // launch's saved account coming in is not another one.
            if old != nil { hello.forgetAccount() }
            // Nor the Group get-togethers it put on its Agenda (rsvp-and-groups 09).
            if old != nil { GroupAgenda.shared.clear() }
            // First, and animated, so the heart and the going line come in rather than pop.
            withAnimation(Motion.snappy) { actions.accountChanged(signedIn: signedIn) }
            // Views made before the first quiet account go up under it; another account's never do.
            if old != nil { townFeed.accountChanged() }
            if old != nil { calendar.accountChanged() }
            PollVotes.shared.accountChanged()
            you.accountChanged()
            groups.accountChanged()
            likes.accountChanged()
            eventOfTheDay.accountChanged()
            dayPicks.accountChanged()
            notices.reset()
            owner.accountChanged()
            reads.append(Task { await owner.refresh() })
            // Only lets go: the root view's read is the one for each new account (it runs while
            // onboarding is up too, before this shell exists).
            profile.accountChanged()
            // A first launch makes its account after the shell appears: today's open.
            if old == nil, signedIn { recordOpen() }
            // The feed reads again for who's going as this account sees it.
            reads.append(Task { await townFeed.reload() })
            reads.append(Task { await you.refresh() })
            // Whether you're in each Group, and your asks, this account's.
            reads.append(Task { await groups.read() })
            reads.append(Task { await eventOfTheDay.refresh() })
            reads.append(Task { await notices.refresh() })
            // The Event calendar's cards name this account's friends Going (BP app game-card 42) and its own Going.
            reads.append(Task { await calendar.load() })
        }
        // Friends are a real account's, so the same one logging in for real starts them over too.
        friendsBook.reset()
        reads.append(Task { await friendsBook.refreshDot() })
        // So are chats: nothing of the last account's stays, and this one's go live.
        chats.accountChanged()
        chats.start()
        reads.append(Task { await chats.refresh() })
        // After `actions` let the last account go; the same one logging in for real can take them.
        takeFollows()
        return Task { for read in reads { await read.value } }
    }

    /// An alert came while the app was open, or the app came back (notifications 03): the dots it can change read
    /// again.
    func pushArrived() {
        Task { await friendsBook.refreshDot() }
        // Jesse may have decided your Claim (business-accounts 04): your Place's page, You and the tab bar follow.
        Task { await owner.refresh() }
        Task { await notices.refresh() }
        Task { await chats.refresh() }
        // Review may have decided your Event (BP app break-it 03): the bell's row and the pill say it.
        Task { await HelloInbox.shared.freshen() }
    }

    /// The app is coming to the front, before it draws: true after an hour or more away, when Town's new list may land.
    func comingForward() -> Bool {
        guard townFeed.comingForward() else { return false }
        eventOfTheDay.comingForward()
        return true
    }

    /// Back to the app: today's open, the friends dot and the bell.
    func cameForward(on tab: Tab) {
        LeftOff.clear()
        liveGames.away(false)
        recordOpen()
        pushArrived()
        // An alert shown while the app was open set the icon's number itself; back from away, read it again.
        Task { await Push.badge() }
        chats.start()
        // Back the next day on Search: today's Events, not yesterday's (five-tabs 04).
        if tab == .search { Task { await townFeed.refresh() } }
    }

    /// Back after iOS shut the app down: the feed you left, and the Event page on top while the feed still has it
    /// (`LeftOff`).
    func resume(_ left: LeftOff) {
        townFeed.resume(left)
        eventOfTheDay.showKept()
        you.showKept()
        calendar.showKeptFits()
        opener.reopen(left.event)
    }

    /// Off to the background: the Town feed's views and opens go up now.
    func wentAway() {
        liveGames.away(true)
        chats.stop()
        Task { await townFeed.views.send(always: true) }
    }

    /// Where you were stays on the phone, in case iOS shuts the app down while it's away (`LeftOff`).
    func keepSpot(on tab: Tab) {
        guard let scene = UIApplication.shared.connectedScenes.first(where: { $0 is UIWindowScene })?
            .session.persistentIdentifier else { return }
        let spot = townFeed.spot
        LeftOff.save(LeftOff(at: Date(), scene: scene, tab: tab.rawValue,
                             event: LeftOff.page, eventY: LeftOff.page.flatMap { LeftOff.pageY[$0] } ?? 0,
                             feed: spot.feed, top: spot.top, feedY: spot.y, poster: spot.poster))
    }

    /// Today's open, for the weekly numbers' reach (town-feed 26); a failed one is dropped.
    private func recordOpen() {
        guard supabase.auth.userId != nil else { return }
        let api = CommunityAPI(supabase)
        Task { try? await api.recordOpen() }
    }

    /// Onboarding's Follow 3 picks wait on the phone until a signed-up account can take them (BP
    /// app onboarding 22): at launch, and when one arrives.
    private func takeFollows() {
        guard actions.hasAccount else { return }
        for target in OnboardingStore.takeFollows(phone) { actions.followOn(target) }
    }
}
