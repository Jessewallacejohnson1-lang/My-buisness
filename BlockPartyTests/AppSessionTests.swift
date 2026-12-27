//
//  AppSessionTests.swift
//  BlockPartyTests — an account switch lets go of the last account in every model the shell
//  shares, in the same turn, before anything is read for the next one; then every read goes as
//  the next one (BP app codebase-health 22). Reads go through ticket 16's client to its fake
//  server, so nothing leaves the phone; the shell's real models are handed that client too, and
//  every read of theirs arrives there as the new account. The shell coming up runs each launch job
//  once, through the session.
//

import XCTest
@testable import BlockParty

@MainActor
final class AppSessionTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    private lazy var server = FakeServer()
    /// A phone of its own for each test, emptied when it ends.
    private lazy var phoneName: String = {
        let name = "AppSessionTests.\(UUID().uuidString)"
        addTeardownBlock {
            UserDefaults(suiteName: name)?.removePersistentDomain(forName: name)
        }
        return name
    }()
    private lazy var phone = UserDefaults(suiteName: phoneName)!

    /// One read through the app's one client, answering the account it went as.
    private func read(_ function: String) async throws -> String {
        let who = auth.userId ?? ""
        try await Supabase(auth: auth, send: server.send).rpc(function)
        return who
    }

    /// The day every read's Events are on.
    private var eventDay = "2026-10-12"
    /// The Town's Events, in the order the next read answers.
    private var townIDs = ["e1"]

    private func event(_ id: String, going: Bool = false) -> UpcomingEvent {
        UpcomingEvent(id: id, title: "Trivia night", eventDate: eventDay, startTime: "7 PM", location: nil,
                      goingCount: going ? 1 : 0, createdAt: "2026-10-06T16:08:20+00:00", rsvpd: going)
    }

    /// The shell's models, each reading for whoever is signed in: account a is Going to e1, b isn't.
    /// `groups` is what each Groups read answers.
    private func session(actions: RealLifeActions? = nil, groups: [TownGroup] = []) -> AppSession {
        let actions = actions ?? RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                                 setGoing: { _, _ in }, setHeart: { _, _ in })
        return AppSession(
            actions: actions,
            townFeed: TownFeed(read: {
                let who = try await self.read("get_town_feed")
                return self.townIDs.map { TownFeedEntry(card: FeedCardItem(self.event($0, going: who == "a")), leavesAt: .distantFuture) }
            }, actions: actions),
            searchModel: SearchModel(supabase: Supabase(auth: auth, send: server.send), defaults: phone, actions: actions),
            friendsBook: FriendsBook(read: { [] }, readDot: { _ = try await self.read("friends_dot"); return true },
                                     markSeen: {}, write: { _, _ in .stranger }, hasAccount: { true }),
            you: YouModel(read: { _, _ in
                let who = try await self.read("get_my_going")
                return [self.event("going-\(who)")]
            }),
            likes: YouModel(read: { _, _ in
                let who = try await self.read("get_my_likes")
                return [self.event("liked-\(who)")]
            }),
            eventOfTheDay: EventOfTheDay(read: { _ = try await self.read("get_event_of_the_day"); return [] }),
            dayPicks: DailyDayPicks(read: { _ in _ = try await self.read("get_event_of_the_day"); return [] }),
            notices: Notices(read: { _ = try await self.read("get_my_changes"); return [] }, keep: phone),
            // Never read here (a switch only clears it; the root view reads), but on the session's
            // client like the rest.
            profile: ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone),
            hello: HelloInbox(keep: phone),
            supabase: Supabase(auth: auth, send: server.send), groups: {
                server.answers["rpc/get_groups"] = .groups(groups)
                return GroupsModel(supabase: Supabase(auth: auth, send: server.send))
            }(), phone: phone)
    }

    private func signIn(_ id: String) {
        auth.userId = id
        auth.token = "token-\(id)"
    }

    private func functions(from index: Int) -> [String] {
        server.requests[index...].map { $0.url!.lastPathComponent }
    }

    func testAnotherAccountKeepsNothingOfTheLastOne() async throws {
        signIn("a")
        let session = session()
        await session.accountChanged(from: nil, to: "a", signedIn: true).value
        // Account a's day: Going to e1, a Heart tapped, a card hidden, a view waiting to go up,
        // the You tab, the Liked list, the bell, the friends dot and the hello pill's look.
        await session.likes.refresh()
        let card = try XCTUnwrap(session.townFeed.cards.first)
        XCTAssertTrue(session.actions.going(card).isGoing)
        session.actions.toggleHeart(card)
        XCTAssertTrue(session.actions.heart(card).isHearted)
        XCTAssertEqual(session.actions.likedTapped.keys.sorted(), [card.id])
        await session.townFeed.hides.hide(id: "e2", host: "Library", mute: false)
        session.townFeed.views.opened(card.id)
        phone.set(["e1"], forKey: HelloInbox.seenKey)
        XCTAssertEqual(session.you.going?.map(\.id), ["going-a"])
        XCTAssertEqual(session.likes.going?.map(\.id), ["liked-a"])
        XCTAssertNotNil(session.groups.all)
        XCTAssertNotNil(session.notices.list)
        XCTAssertTrue(session.friendsBook.dot)
        XCTAssertFalse(session.eventOfTheDay.needsRead(now: Date()))
        XCTAssertNotNil(session.chats.chats, "a's chats")
        session.profile.avatarUrl = "photo-a"   // a's read: the root view's, not the session's
        var game = FeedCardItem(event("g1"))
        game.friendsGoing = [FeedFriend(name: "Avery", photo: nil)]
        session.calendar.show([try XCTUnwrap(YouCalendar.event(from: game))])  // a's friend's game

        signIn("b")
        let sent = server.requests.count
        let reads = session.accountChanged(from: "a", to: "b", signedIn: true)

        // In the same turn, before anything is read for b, every model has let a go.
        XCTAssertEqual(server.requests.count, sent, "nothing is read for b before every model lets a go")
        XCTAssertFalse(session.actions.heart(card).isHearted, "a's Heart")
        XCTAssertTrue(session.actions.likedTapped.isEmpty, "a's Hearts this session")
        XCTAssertNil(session.you.going, "a's You tab")
        XCTAssertNil(session.groups.all, "a's groups")
        XCTAssertNil(session.likes.going, "a's Liked list")
        XCTAssertTrue(session.eventOfTheDay.needsRead(now: Date()), "a's Event of the day reads again")
        XCTAssertNil(session.notices.list, "a's bell")
        XCTAssertFalse(session.friendsBook.dot, "a's friends dot")
        XCTAssertNil(session.chats.chats, "a's chats")
        XCTAssertNil(session.owner.mine, "a's Place")
        XCTAssertNil(session.owner.asked, "a's request")
        XCTAssertNil(session.profile.avatarUrl, "a's photo")
        XCTAssertEqual(session.calendar.events?.flatMap(\.item.friendsGoing), [], "a's friends Going (game-card 42)")
        XCTAssertTrue(session.townFeed.views.unsent.isEmpty, "a's views never go up as b")
        XCTAssertTrue(session.townFeed.hides.hiddenIDs.isEmpty, "a's hidden cards")
        XCTAssertNil(phone.object(forKey: HelloInbox.seenKey), "a's hello look")

        // Then b's reads, every one as b.
        await reads.value
        XCTAssertEqual(Set(functions(from: sent)), ["get_town_feed", "get_my_going", "get_groups",
                                                    "get_event_of_the_day", "get_my_changes",
                                                    "friends_dot", "get_chats",
                                                    // The Event calendar, for b's friends Going (BP app game-card 42),
                                                    // and its days in b's order (feed-learns 24).
                                                    "get_town_calendar", "get_calendar_order",
                                                    // b's own Claim, for its tab bar (business-accounts 03), and with
                                                    // none, b's open Add your business request (business-accounts 19).
                                                    "place_claims", "place_proposals"],
                       "no profile read: the root view's read is the one for each account")
        XCTAssertEqual(Set(server.requests[sent...].map { $0.value(forHTTPHeaderField: "Authorization") }),
                       ["Bearer token-b"])
        XCTAssertFalse(session.actions.going(card).isGoing, "a's Going left with b's feed")
        XCTAssertEqual(session.you.going?.map(\.id), ["going-b"])
        XCTAssertNotNil(session.notices.list)
        XCTAssertTrue(session.friendsBook.dot)
        XCTAssertFalse(session.eventOfTheDay.needsRead(now: Date()))
    }

    /// Your Profile stays between visits to You (`AppSession` keeps it), and another account never
    /// opens on the last one's name, photo, bio or switches (five-tabs 03).
    func testAnotherAccountOpensOnAnEmptyProfile() {
        signIn("a")
        let session = session()
        let profile = session.profile
        profile.displayName = "Account A"
        profile.avatarUrl = "photo-a"
        profile.bio = "a's bio"
        profile.sinceLabel = "October 2025"
        profile.plansToFriends = false
        profile.loaded = true

        signIn("b")
        session.accountChanged(from: "a", to: "b", signedIn: true)

        XCTAssertTrue(session.profile === profile, "one Profile for the session, kept between visits")
        XCTAssertEqual(profile.displayName, Interests.displayName(phone) ?? "")
        XCTAssertNil(profile.avatarUrl, "a's photo")
        XCTAssertEqual(profile.bio, "", "a's bio")
        XCTAssertNil(profile.sinceLabel)
        XCTAssertNil(profile.plansToFriends, "a's switch waits for b's row")
        XCTAssertFalse(profile.loaded, "b's cover shows only once b's row is read")
    }

    /// The first quiet account arriving after the first read is not another account: the views
    /// made before it go up under it.
    func testTheFirstAccountKeepsWhatCameBeforeIt() async {
        auth.userId = nil
        let session = session()
        session.townFeed.views.opened("e1")
        phone.set(["e1"], forKey: HelloInbox.seenKey)

        signIn("a")
        await session.accountChanged(from: nil, to: "a", signedIn: true).value

        XCTAssertEqual(session.townFeed.views.unsent.map(\.itemID), ["e1"])
        XCTAssertNotNil(phone.object(forKey: HelloInbox.seenKey))
        XCTAssertEqual(session.you.going?.map(\.id), ["going-a"])
    }

    /// The saved account comes in as the app opens: under the Splash screen its read is the new order; once that has
    /// lifted, the cards keep their places and only read as this account sees them (BP app backlog 138). Another account's
    /// own order lands whenever it comes.
    func testTheSavedAccountMovesNoCardOnceTownShows() async {
        auth.userId = nil
        townIDs = ["e1", "e2"]
        let session = session()
        await session.townFeed.refresh()

        signIn("a")
        townIDs = ["e2", "e1"]
        await session.accountChanged(from: nil, to: "a", signedIn: true).value
        XCTAssertEqual(session.townFeed.cards.map(\.id), ["e2", "e1"], "covered: the new order")

        session.townFeed.uncover()
        townIDs = ["e1", "e2"]
        await session.accountChanged(from: nil, to: "a", signedIn: true).value
        XCTAssertEqual(session.townFeed.cards.map(\.id), ["e2", "e1"], "on screen: nothing moves")

        signIn("b")
        await session.accountChanged(from: "a", to: "b", signedIn: true).value
        XCTAssertEqual(session.townFeed.cards.map(\.id), ["e1", "e2"], "b's own order")
    }

    /// A chat's + is the session's (codebase-health-4 04), not the shell's: it reads your Going and your hearts through
    /// the session when nothing has yet, and with neither offers the Town's Events.
    func testAChatsPlusOffersYourEventsElseTheTowns() async throws {
        signIn("a")
        eventDay = Town.day(Date().addingTimeInterval(2 * 86_400))
        let session = session()
        await session.townFeed.refresh()
        let sent = server.requests.count
        let eventsToSend = try XCTUnwrap(session.chats.eventsToSend, "the session hands Chat its +")

        let offered = await eventsToSend()

        XCTAssertEqual(functions(from: sent).sorted(), ["get_my_going", "get_my_likes"], "read once, as nothing had")
        XCTAssertEqual(offered.map(\.id), ["e1"], "nothing in your Going or hearts: the Town's")
        let again = server.requests.count
        _ = await eventsToSend()
        XCTAssertEqual(server.requests.count, again, "read already: not again")
    }

    /// The same account logging in for real keeps its taps and lists; only friends start over.
    func testLoggingInForRealStartsOnlyFriendsAndChatsOver() async throws {
        signIn("a")
        let session = session()
        await session.accountChanged(from: nil, to: "a", signedIn: true).value
        let card = try XCTUnwrap(session.townFeed.cards.first)
        session.actions.toggleHeart(card)

        let sent = server.requests.count
        await session.accountChanged(from: "a", to: "a", signedIn: true).value

        XCTAssertTrue(session.actions.heart(card).isHearted)
        XCTAssertEqual(session.you.going?.map(\.id), ["going-a"])
        XCTAssertEqual(functions(from: sent), ["friends_dot", "get_chats"])
    }

    /// The shell coming up runs each launch job once, side by side, and they all stop when it goes.
    func testLaunchRunsEachJobOnceAndStopsWithTheShell() async throws {
        signIn("a")
        let client = Supabase(auth: auth, send: server.send)
        let session = AppSession(profile: ProfileModel(supabase: client, phone: phone), supabase: client,
                                 phone: phone)
        addTeardownBlock { TownFeedCache.clear() }
        session.townFeed.views.opened("e1")

        let launch = Task { await session.launched(sendEvery: .milliseconds(10)) }
        // Your own Claim, for the tab bar's Create (business-accounts 03); with none, your open Add your business
        // request (business-accounts 19).
        // The bell's read brings the posts that name you with its changes (BP app town-feed 60), and the comments on
        // yours or naming you (backlog 38); Search reads its
        // activities' next days beside its schools (school-search 06), and what only typing finds: the Event calendar and the
        // Town's two pages (search-helpful 07).
        let jobs = ["places", "place_photos", "place_names", "get_groups", "teams", "team_activities", "activities_next",
                    "friends_dot", "get_my_changes", "get_my_mentions", "get_my_comment_notices", "get_town_calendar",
                    "get_calendar_order", "town_page", "town_page", "place_claims", "place_proposals"]
        try await waitWhile(!Set(self.functions(from: 0)).isSuperset(of: jobs) || !session.townFeed.views.unsent.isEmpty)

        XCTAssertEqual(functions(from: 0).sorted(), jobs.sorted(), "each read once, and nothing else")
        XCTAssertTrue(session.townFeed.views.unsent.isEmpty, "the wait for the send loop's first turn")
        XCTAssertTrue(session.searchModel.placesLoaded)

        // Never answering here would fail by hanging: the send loop has to end with the shell.
        launch.cancel()
        await launch.value

        // Back up with the places in: Search doesn't read them again.
        let sent = server.requests.count
        let again = Task { await session.launched(sendEvery: .seconds(60)) }
        try await waitWhile(self.server.requests.count < sent + 6)
        again.cancel()
        await again.value
        XCTAssertEqual(functions(from: sent).sorted(), ["friends_dot", "get_my_changes", "get_my_comment_notices",
                                                                  "get_my_mentions", "place_claims", "place_proposals"])
    }

    /// Onboarding's follows wait through the quiet account and go up once, when a real one arrives.
    func testAWaitingFollowGoesUpOnceARealAccountArrives() async throws {
        let picked = FollowTarget(type: .place, id: "p1")
        let store = OnboardingStore(defaults: phone)
        store.toggleFollow(picked)
        store.finish()
        signIn("a")
        auth.isAnonymous = true
        var written: [FollowTarget] = []
        let actions = RealLifeActions(signedIn: true, needsAccount: true, realAccount: { !self.auth.isAnonymous },
                                      hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in },
                                      setFollow: { target, _ in written.append(target) })
        let session = session(actions: actions)

        // At launch, and when the quiet account comes in: it can't take them.
        let launch = Task { await session.launched() }
        await session.accountChanged(from: nil, to: "a", signedIn: true).value
        XCTAssertEqual(written, [])
        XCTAssertFalse(actions.hasAccount)

        // The same account logs in for real: this is the one that takes them.
        auth.isAnonymous = false
        await session.accountChanged(from: "a", to: "a", signedIn: true).value
        try await waitWhile(written.isEmpty)
        XCTAssertEqual(written, [picked])
        XCTAssertTrue(actions.follow(picked).isFollowing)

        // Taken once: another account, or the next launch, finds none left.
        signIn("b")
        await session.accountChanged(from: "a", to: "b", signedIn: true).value
        launch.cancel()
        await launch.value
        let next = Task { await session.launched() }
        next.cancel()
        await next.value
        XCTAssertEqual(written, [picked])
    }

    /// Someone who signed up in onboarding reaches the shell with a real account: no account change
    /// comes, so the launch itself takes their follows.
    func testAWaitingFollowGoesUpAtLaunchWithARealAccount() async throws {
        let picked = FollowTarget(type: .place, id: "p1")
        let store = OnboardingStore(defaults: phone)
        store.toggleFollow(picked)
        store.finish()
        signIn("a")
        var written: [FollowTarget] = []
        let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in },
                                      setFollow: { target, _ in written.append(target) })
        let session = session(actions: actions)

        let launch = Task { await session.launched() }
        try await waitWhile(written.isEmpty)
        launch.cancel()
        await launch.value

        XCTAssertEqual(written, [picked])
    }

    /// The session wires the Groups read to its actions and to Search: a fresh read says who's in what, and an
    /// Admin's edit reaches Search's shelf at once, with no caller passing either on (codebase-health-3 08).
    func testAGroupsReadTellsTheSessionWhosInWhat() async {
        signIn("a")
        var lions = TownGroup(id: "lions", name: "Lions Club", memberCount: 9)
        lions.joined = true
        let session = session(groups: [lions])
        XCTAssertFalse(session.actions.member(groupID: "lions", inGroup: false).isMember, "the card's word, before a read")
        await session.searchModel.readGroups()
        XCTAssertTrue(session.actions.member(groupID: "lions", inGroup: false).isMember, "the read's word")
        XCTAssertEqual(session.searchModel.groups.map(\.name), ["Lions Club"], "Search's shelf, from the same read")
        XCTAssertEqual(functions(from: 0), ["get_groups"])

        lions.name = "St. Joe Lions"
        session.groups.saved(lions)
        XCTAssertEqual(session.searchModel.groups.map(\.name), ["St. Joe Lions"], "an edit, on Search at once")
    }

    /// The shell's real models, not stand-ins, handed the session's one client: after a switch
    /// every one's reads arrive at the fake server as the new account, so none goes around the
    /// session to the live network or the last account's token.
    func testEveryModelReadsThroughTheSessionsClient() async {
        signIn("a")
        let client = Supabase(auth: auth, send: server.send)
        let session = AppSession(profile: ProfileModel(supabase: client, phone: phone), supabase: client,
                                 phone: phone)
        addTeardownBlock { TownFeedCache.clear() }
        signIn("b")
        await session.accountChanged(from: "a", to: "b", signedIn: true).value
        // The reads a switch doesn't start: the Liked list, a day in Daily's week, a hide.
        await session.likes.refresh()
        await session.dayPicks.refresh(DailyWeek.days(from: Date())[1])
        // A real Event's id: a sample's sends nothing.
        await session.townFeed.hides.hide(id: UUID().uuidString, host: "Library", mute: false)
        // Your profile's read is the root view's, on the same client.
        await session.profile.read()

        let reached = Set(functions(from: 0))
        let every: Set = ["get_town_feed", "get_groups", "get_my_going", "get_my_likes",
                          "get_event_of_the_day", "get_my_changes", "friends_dot", "town_profiles",
                          "set_not_interested"]
        XCTAssertTrue(every.isSubset(of: reached), "never reached the session's client: \(every.subtracting(reached))")
        XCTAssertEqual(Set(server.requests.map { $0.value(forHTTPHeaderField: "Authorization") }), ["Bearer token-b"])
    }

    /// Profile reads through the client it is handed, as the account on it, and its sign-out is
    /// the one it is handed.
    func testProfileGoesThroughTheClientItIsHanded() async {
        signIn("b")
        var signedOut = false
        let model = ProfileModel(supabase: Supabase(auth: auth, send: server.send), signOut: { signedOut = true })
        await model.load()
        await model.signOut()

        // Its row first, then the counts and the Business & networking Going together (onboarding-fixes 08).
        XCTAssertEqual(functions(from: 0).first, "town_profiles")
        XCTAssertEqual(Set(functions(from: 0)), ["town_profiles", "get_profile", "event_rsvps"])
        XCTAssertEqual(Set(server.requests.map { $0.value(forHTTPHeaderField: "Authorization") }), ["Bearer token-b"])
        XCTAssertTrue(signedOut)
    }

    /// Your counts hold their place while `get_profile` is out, and let go when it answers or fails,
    /// never staying up; the quiet account never asks, so it never waits (BP app profile-middle).
    func testProfileCountsWaitOnlyWhileTheirReadIsOut() async {
        signIn("b")
        server.answers["rpc/get_profile"] = .init(body: #"[{"bio":null,"cover_url":null,"friends":3,"group_ids":[],"both_going":[],"following":2}]"#)
        let answered = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone)
        XCTAssertTrue(answered.countsLoading)
        await answered.load()
        XCTAssertFalse(answered.countsLoading)
        XCTAssertEqual(answered.extras?.following, 2)

        server.failure = URLError(.notConnectedToInternet)
        let failed = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone)
        await failed.load()
        XCTAssertFalse(failed.countsLoading, "a failed read lets the skeleton go")
        XCTAssertNil(failed.extras)

        auth.isAnonymous = true
        XCTAssertFalse(ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone).countsLoading)
    }
}
