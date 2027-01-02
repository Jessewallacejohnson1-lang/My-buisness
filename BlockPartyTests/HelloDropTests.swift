//
//  HelloDropTests.swift
//  BlockPartyTests — the hello drop (BP app hello-drop 01): which hello the day's first open
//  says, and which one message follows it.
//

import XCTest
@testable import BlockParty

@MainActor
final class HelloDropTests: XCTestCase {
    /// "2026-10-21 15:00" in St. Joseph (a Wednesday).
    private func town(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Town.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    private func event(_ id: String, _ day: String, _ time: String?, friends: [String] = [],
                       added: Date? = nil, cancelled: Bool = false) -> DailyEvent {
        var card = FeedCardItem(UpcomingEvent(id: id, title: id, eventDate: day, startTime: time, location: nil,
                                              goingCount: 1, createdAt: "", rsvpd: true))
        card.friendsGoing = friends.map { FeedFriend(name: $0, photo: nil) }
        card.createdAt = added
        card.cancelled = cancelled
        return YouCalendar.event(from: card)!
    }

    private func hello(_ now: String, lastSeen: String? = "2026-10-20 20:00", yesterday: String? = nil) -> String {
        HelloDrop.hello(name: "Jesse", now: town(now), lastSeen: lastSeen.map(town), yesterday: yesterday).text
    }

    private func message(_ now: String, lastSeen: String? = nil, going: [DailyEvent] = [],
                         groups: [TownGroup] = [], town towns: [DailyEvent] = [], news: [TownNews] = [],
                         joined: Neighbor? = nil, yesterday: String = "") -> String? {
        HelloDrop.message(now: town(now), lastSeen: lastSeen.map(town), going: going,
                          groups: groups, town: towns, news: news, waiting: joined.map(HelloDrop.joined),
                          yesterday: yesterday)?.text
    }

    // MARK: The hello

    func testTheTimeOfDaySaysHello() {
        XCTAssertEqual(hello("2026-10-21 08:00"), "Morning, Jesse")
        XCTAssertEqual(hello("2026-10-21 11:00"), "Afternoon, Jesse")
        XCTAssertEqual(hello("2026-10-21 17:30"), "Evening, Jesse")
        XCTAssertEqual(hello("2026-10-21 22:15"), "Night owl, Jesse")
        XCTAssertEqual(hello("2026-10-21 02:00"), "Night owl, Jesse")
    }

    /// Never the same one two days running: an any-time hello stands in.
    func testYesterdaysHelloIsNeverSaidAgain() {
        let said = hello("2026-10-21 08:00", yesterday: "Morning")
        XCTAssertNotEqual(said, "Morning, Jesse")
        XCTAssertTrue(["Hi", "Hey", "Hello"]
            .map { "\($0), Jesse" }.contains(said))
    }

    func testSpecialDaysBeatTheTimeOfDay() {
        XCTAssertEqual(hello("2026-10-23 08:00"), "Happy Friday, Jesse")
        XCTAssertEqual(hello("2026-10-25 08:00", lastSeen: "2026-10-24 20:00"), "Happy Sunday, Jesse")
        XCTAssertEqual(hello("2026-10-31 08:00", lastSeen: "2026-10-30 20:00"), "Happy Halloween, Jesse")
        XCTAssertEqual(hello("2026-11-26 08:00", lastSeen: "2026-11-25 20:00"), "Happy Thanksgiving, Jesse")
        XCTAssertEqual(hello("2026-10-21 08:00", lastSeen: "2026-10-17 20:00"), "Welcome back, Jesse")
        XCTAssertEqual(hello("2026-10-21 08:00", lastSeen: nil), "Welcome to BlockParty, Jesse")
    }

    /// Never "neighbor": someone who hasn't given a name gets the hello alone (Jesse, 2026-11-15).
    func testNoNameIsTheHelloAlone() {
        XCTAssertEqual(HelloDrop.hello(name: nil, now: town("2026-10-21 08:00"),
                                       lastSeen: town("2026-10-20 20:00"), yesterday: nil).text, "Morning")
    }

    /// A fresh memory, its own store each test.
    private func inbox(_ name: String = #function) -> (HelloInbox, UserDefaults) {
        let keep = UserDefaults(suiteName: "HelloInboxTests.\(name)")!
        keep.removePersistentDomain(forName: "HelloInboxTests.\(name)")
        return (HelloInbox(keep: keep), keep)
    }

    /// The pill says the next one, then it's told.
    private func take(_ inbox: HelloInbox) -> HelloItem.What? {
        guard let next = inbox.next else { return nil }
        inbox.tell(next.id)
        return next.what
    }

    /// No firsts or milestones (BP app backlog 82): one saved before the update drops alone, the rest still load.
    func testAFirstSavedBeforeTheUpdateDropsAlone() throws {
        let (inbox, keep) = inbox()
        inbox.add(.joined(sam), at: town("2026-10-21 07:00"))
        let data = try XCTUnwrap(keep.data(forKey: HelloInbox.itemsKey))
        var saved = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        saved.insert(["what": ["moment": ["_0": "firstEvent"]], "at": saved[0]["at"] as Any, "told": false], at: 0)
        keep.set(try JSONSerialization.data(withJSONObject: saved), forKey: HelloInbox.itemsKey)
        let kept = HelloInbox(keep: keep, now: town("2026-10-21 09:00"))
        XCTAssertEqual(kept.items.map(\.id), ["joined:sam"])
    }

    // MARK: The pill's memory (hello-drop 05)

    private let sam = Neighbor(userId: "sam", displayName: "Sam Rivera", avatarUrl: "https://x/sam.jpg", since: nil,
                               relation: .stranger, mutualFriends: 0)

    /// At most 3 a day, an hour apart, and the hour holds over midnight.
    func testThreePillsADayAnHourApart() {
        let (inbox, keep) = inbox()
        XCTAssertTrue(inbox.mayDrop(now: town("2026-10-21 08:00")))
        inbox.dropped(now: town("2026-10-21 08:00"))
        XCTAssertFalse(inbox.mayDrop(now: town("2026-10-21 08:59")))
        XCTAssertTrue(inbox.mayDrop(now: town("2026-10-21 09:00")))
        inbox.dropped(now: town("2026-10-21 12:30"))
        inbox.dropped(now: town("2026-10-21 14:15"))
        XCTAssertFalse(inbox.mayDrop(now: town("2026-10-21 19:00")), "3 today")
        XCTAssertFalse(HelloInbox(keep: keep).mayDrop(now: town("2026-10-21 23:00")), "kept on the phone")
        inbox.dropped(now: town("2026-10-22 23:50"))
        XCTAssertFalse(inbox.mayDrop(now: town("2026-10-23 00:05")), "a new day, but 15 minutes on")
        XCTAssertTrue(inbox.mayDrop(now: town("2026-10-23 00:50")))
    }

    // MARK: Once a day (`HelloSchedule`)

    private func schedule(_ name: String = #function) -> HelloSchedule {
        let store = UserDefaults(suiteName: "HelloScheduleTests.\(name)")!
        store.removePersistentDomain(forName: "HelloScheduleTests.\(name)")
        return HelloSchedule(store: store, inbox: HelloInbox(keep: store))
    }

    /// The day's first open says hello; a second open the same day shows nothing, though the pill
    /// may drop again by then, and the phone remembers. DEBUG `-hello-drop` shows it every time.
    func testASecondOpenTheSameDayShowsNothing() {
        let hello = schedule()
        XCTAssertTrue(hello.shouldShow(now: town("2026-10-21 08:00")))
        XCTAssertFalse(hello.shouldShow(now: town("2026-10-21 08:00")))
        XCTAssertFalse(hello.shouldShow(now: town("2026-10-21 14:00")))
        XCTAssertFalse(HelloSchedule(store: hello.store, inbox: HelloInbox(keep: hello.store))
            .shouldShow(now: town("2026-10-21 20:00")), "kept on the phone")
        XCTAssertTrue(hello.shouldShow(now: town("2026-10-21 21:00"), forced: true))
    }

    /// The Town's midnight starts a new day, not UTC's: 11:30 PM in St. Joseph is already tomorrow
    /// in UTC.
    func testTownMidnightResetsIt() {
        let hello = schedule()
        XCTAssertTrue(hello.shouldShow(now: town("2026-10-21 18:00")))
        XCTAssertFalse(hello.shouldShow(now: town("2026-10-21 23:30")))
        XCTAssertTrue(hello.shouldShow(now: town("2026-10-22 00:30")))
    }

    /// The finals read looks back an hour from when the last one began (the finals job saves a
    /// final minutes after its run starts); before any, 36 hours.
    func testFinalsLookBackAnHour() {
        let hello = schedule()
        XCTAssertEqual(hello.finalsSince(now: town("2026-10-21 08:00")), town("2026-10-19 20:00"))
        hello.finalsRead(at: town("2026-10-21 08:00"))
        XCTAssertEqual(hello.finalsSince(now: town("2026-10-21 15:00")), town("2026-10-21 07:00"))
    }

    /// Finals, then who joined; oldest first within each; one found twice is one.
    func testTheHigherOneFirstAndEachOnce() {
        let (inbox, _) = inbox()
        let johnnies = HelloItem.Final(final([33, 23], mine: 0))!
        inbox.add(.joined(sam), at: town("2026-10-21 07:00"))
        inbox.add(.final(johnnies), at: town("2026-10-21 08:00"))
        inbox.add(.joined(sam), at: town("2026-10-21 10:00"))
        XCTAssertEqual(inbox.items.count, 2)
        XCTAssertEqual(take(inbox), .final(johnnies))
        XCTAssertEqual(take(inbox), .joined(sam))
        XCTAssertNil(inbox.next, "nothing new: no dot")
        // Said already: found again, it stays said.
        inbox.add(.joined(sam), at: town("2026-10-22 07:00"))
        XCTAssertNil(inbox.next)
    }

    /// Kept on the phone 7 days, newest first; the bell's page tells them all.
    func testTheBellKeepsAWeek() {
        let (inbox, keep) = inbox()
        inbox.add(.accepted(sam), at: town("2026-10-14 09:00"))
        inbox.add(.joined(sam), at: town("2026-10-20 09:00"))
        let kept = HelloInbox(keep: keep, now: town("2026-10-21 09:00"))
        XCTAssertEqual(kept.recent(now: town("2026-10-21 09:00")).map(\.id), ["joined:sam"], "a week old has gone")
        XCTAssertEqual(kept.next?.id, "joined:sam")
        kept.toldAll()
        XCTAssertNil(kept.next, "seen on the bell: the pill never says it")
        XCTAssertNil(HelloInbox(keep: keep).next)
        // Gone before it could be read: new again.
        kept.tell("joined:sam", false)
        XCTAssertEqual(kept.next?.id, "joined:sam")
        // Friends since, or blocked: today's check no longer has them, so they go.
        kept.keepJoined([])
        XCTAssertTrue(kept.items.isEmpty)
    }

    /// A contact is kept at when they joined, so the bell says how long ago; one who joined a
    /// week ago or more isn't new.
    func testAContactIsKeptAtTheirJoin() {
        let (inbox, _) = inbox()
        let now = town("2026-10-21 09:00")
        inbox.add(.joined(sam), at: town("2026-10-19 09:00"), now: now)
        XCTAssertEqual(inbox.recent(now: now).first?.at, town("2026-10-19 09:00"))
        let kate = Neighbor(userId: "kate", displayName: "Kate", avatarUrl: nil, since: nil, relation: .stranger,
                            mutualFriends: 0)
        inbox.add(.joined(kate), at: town("2026-10-13 09:00"), now: now)
        XCTAssertEqual(inbox.items.map(\.id), ["joined:sam"])
    }

    // MARK: A friend request accepted (hello-drop 06)

    private let kate = Neighbor(userId: "kate", displayName: "Kate Moore", avatarUrl: "https://x/kate.jpg", since: nil,
                                relation: .friends, mutualFriends: 0)

    func testAnAcceptedRequestAsThePillAndTheBellSayIt() {
        let item = HelloItem(what: .accepted(kate), at: Date())
        XCTAssertEqual(item.message(town: [])?.text, "Kate accepted your friend request")
        XCTAssertEqual(item.message(town: [])?.target, .person(kate))
        XCTAssertEqual(item.message(town: [])?.logo, URL(string: "https://x/kate.jpg"))
        XCTAssertEqual(item.message(town: [])?.photo, true)
        XCTAssertEqual(item.row(town: []).name, "Kate Moore")
        XCTAssertEqual(item.row(town: []).words, "accepted your friend request.")
        XCTAssertEqual(item.row(town: []).picture, .photo("https://x/kate.jpg"))
    }

    /// After a final, ahead of who joined.
    func testAnAcceptanceComesAfterAFinalAheadOfAContact() {
        let (inbox, _) = inbox()
        inbox.add(.joined(sam), at: town("2026-10-21 07:00"))
        inbox.add(.accepted(kate), at: town("2026-10-21 08:00"))
        let johnnies = HelloItem.Final(final([33, 23], mine: 0))!
        inbox.add(.final(johnnies), at: town("2026-10-21 09:00"))
        XCTAssertEqual(take(inbox), .final(johnnies))
        XCTAssertEqual(take(inbox), .accepted(kate))
        XCTAssertEqual(take(inbox), .joined(sam))
        XCTAssertNil(inbox.next)
    }

    /// Seen on the Friends page: never said. Blocked: gone. Another account: its acceptances go.
    func testTheFriendsPageABlockAndAnotherAccount() {
        let (inbox, _) = inbox()
        let now = town("2026-10-21 09:00")
        inbox.add(.accepted(kate), at: now)
        inbox.add(.joined(sam), at: now)
        inbox.tellAccepted(["kate"])
        XCTAssertEqual(inbox.next?.id, "joined:sam")
        XCTAssertTrue(inbox.unseen(now: now), "the bell's dot")
        inbox.forget("sam")
        XCTAssertFalse(inbox.unseen(now: now))
        XCTAssertEqual(inbox.items.map(\.id), ["accepted:kate"])
        inbox.forgetAccount()
        XCTAssertTrue(inbox.items.isEmpty)
        // One accepted 9 days ago isn't new.
        inbox.add(.accepted(kate), at: town("2026-10-12 09:00"), now: now)
        XCTAssertTrue(inbox.items.isEmpty)
    }

    // MARK: What you follow added (hello-drop 07)

    private func card(_ id: String, followed: String?, found: String, day: String = "2026-10-23",
                      cancelled: Bool = false) -> FeedCardItem {
        var card = FeedCardItem(UpcomingEvent(id: id, title: "Board Game Night", eventDate: day, startTime: "6 PM",
                                              location: nil, goingCount: 0, createdAt: ""))
        card.followed = followed
        card.createdAt = town(found)
        card.cancelled = cancelled
        return card
    }

    /// Who puts it on, in a pill and a Block Party row: the host its card's mark shows and a tap opens
    /// (codebase-health-3 25), not the picture found by the card's source name.
    func testAPillsHostPictureIsTheHostItsCardOpens() {
        var item = card("e1", followed: nil, found: "2026-10-23 09:00")
        item.hostName = "Jindo Music Bingo"
        item.hostPicture = PlacePicture(url: URL(string: "https://x/jindo.webp")!, kind: .logo)
        XCTAssertEqual(HelloItem.Added.picture(item)?.url, URL(string: "https://x/jindo.webp"), "no host carried: the card's")

        item.host = FollowRow(targetType: .place, targetId: "h", name: "Bad Habit Brewing", kind: nil,
                              picture: "https://x/bad-habit.webp", pictureKind: "logo")
        let picture = HelloItem.Added.picture(item)
        XCTAssertEqual(picture?.url, URL(string: "https://x/bad-habit.webp"))
        XCTAssertEqual(picture?.photo, false, "a logo")
    }

    /// The Town feed's Events as the screen shows them, as `HelloPill.Day.town` has them.
    private func feed(_ cards: [FeedCardItem]) -> [DailyEvent] {
        cards.compactMap(YouCalendar.event(from:))
    }

    /// Only what you follow, not called off: one item a name, the newest found first.
    func testNewEventsOfWhatYouFollowAreOneItemEach() {
        let now = town("2026-10-21 09:00")
        let cards = [card("a", followed: "Clemens Library", found: "2026-10-21 06:00"),
                     card("b", followed: "Clemens Library", found: "2026-10-21 07:00"),
                     card("c", followed: nil, found: "2026-10-21 07:00"),
                     card("e", followed: "Bad Habit Brewing", found: "2026-10-21 08:00", cancelled: true)]
        let found = HelloItem.Added.found(cards, now: now)
        XCTAssertEqual(found.map(\.name), ["Clemens Library"])
        XCTAssertEqual(found.first?.count, 2)
        XCTAssertEqual(found.first?.eventId, "b", "the newest")
        let item = HelloItem(what: .added(found[0]), at: now)
        XCTAssertEqual(item.message(town: feed(cards), now: now)?.text, "Clemens Library added 2 events")
        XCTAssertEqual(item.row(now: now, town: feed(cards)).words, "added 2 events.")
        XCTAssertEqual(item.id, "added:Clemens Library:2026-10-21", "one item a day for each")
        let one = HelloItem(what: .added(HelloItem.Added.found(Array(cards.prefix(1)), now: now)[0]), at: now)
        XCTAssertEqual(one.message(town: feed(cards), now: now)?.text, "Clemens Library added an event")
        XCTAssertEqual(one.row(now: now, town: feed(cards)).words, "added an event: Board Game Night, Fri 6 PM.")
    }

    /// Following ROCORI is not following its gymnastics (added-pill 09; Jesse, 2027-01-01): a school followed whole
    /// says only its own Events, like a parade. A starred activity's come named for it, unmarked.
    func testASchoolsOneActivityEventsAddNoItem() {
        let now = town("2026-10-21 09:00")
        var gymnastics = card("g", followed: "ROCORI", found: "2026-10-21 08:00")
        gymnastics.oneActivity = true
        XCTAssertEqual(HelloItem.Added.found([gymnastics], now: now), [], "no pill, no bell row")

        let parade = card("p", followed: "ROCORI", found: "2026-10-21 07:00")
        let starred = card("s", followed: "ROCORI Volleyball (girls)", found: "2026-10-21 06:00")
        let found = HelloItem.Added.found([gymnastics, parade, starred], now: now)
        XCTAssertEqual(found.map(\.name), ["ROCORI", "ROCORI Volleyball (girls)"])
        XCTAssertEqual(found.first?.ids, ["p"], "the parade alone, not the meet found after it")
        XCTAssertEqual(HelloItem(what: .added(found[1]), at: now).message(town: feed([starred]), now: now)?.text,
                       "ROCORI Volleyball added an event")
        XCTAssertEqual(HelloItem(what: .added(found[1]), at: now).row(now: now, town: feed([starred])).name, "ROCORI Volleyball")
        let gender = HelloItem.Added.found([card("b", followed: "ROCORI Basketball - Girls", found: "2026-10-21 06:00")], now: now)
        XCTAssertEqual(gender.first?.spoken, "ROCORI Basketball - Girls", "boys play it too: whose stays said")
    }

    /// An item saved before its Event was known to be one activity's leaves the bell at the next look; the rest stay.
    func testASavedItemOfOneActivityLeavesTheBell() {
        let (inbox, _) = inbox()
        var gymnastics = card("g", followed: "ROCORI", found: "2026-10-21 08:00")
        let library = card("l", followed: "Clemens Library", found: "2026-10-21 08:00")
        let old = card("o", followed: nil, found: "2026-10-01 06:00")
        inbox.look(at: [old], now: town("2026-10-21 07:00"))
        inbox.look(at: [old, gymnastics, library], now: town("2026-10-21 09:00"))
        XCTAssertEqual(Set(inbox.items.map(\.id)), ["added:ROCORI:2026-10-21", "added:Clemens Library:2026-10-21"])
        gymnastics.oneActivity = true
        inbox.look(at: [old, gymnastics, library], now: town("2026-10-21 10:00"))
        XCTAssertEqual(inbox.items.map(\.id), ["added:Clemens Library:2026-10-21"])
    }

    /// The bell's row says the pill's number (added-pill 07): only the item's Events still on the Town feed, each once.
    /// One left reads as that Event, not the newest kept; none left names no number.
    func testTheBellRowCountsWhatThePillCounts() {
        let now = town("2026-10-21 09:00")
        var five = (1...5).map { card("r\($0)", followed: "ROCORI", found: "2026-10-21 0\($0):00") }
        five[0] = FeedCardItem(UpcomingEvent(id: "r1", title: "Fish Fry", eventDate: "2026-10-22", startTime: "5 PM",
                                             location: nil, goingCount: 0, createdAt: ""))
        five[0].followed = "ROCORI"
        five[0].createdAt = town("2026-10-21 01:00")
        guard let added = HelloItem.Added.found(five, now: now).first else { return XCTFail("one item") }
        XCTAssertEqual(added.ids.count, 5)
        let item = HelloItem(what: .added(added), at: now)

        let two = feed([five[1], five[3], five[3]])
        XCTAssertEqual(item.message(town: two, now: now)?.text, "ROCORI added 2 events")
        XCTAssertEqual(item.row(now: now, town: two).words, "added 2 events.")

        let one = feed([five[0]])
        XCTAssertEqual(item.message(town: one, now: now)?.text, "ROCORI added an event")
        XCTAssertEqual(item.row(now: now, town: one).words, "added an event: Fish Fry, Tomorrow 5 PM.",
                       "the one still on the feed, not the newest kept")

        XCTAssertNil(item.message(town: [], now: now))
        XCTAssertEqual(item.row(now: now, town: []).words, "added events.", "none left: no number")
    }

    /// The bell's when stays short: the day word, the weekday within the week, else the date.
    func testTheAddedRowsWhenIsShort() {
        let now = town("2026-10-21 09:00")
        func when(_ day: String, _ time: String?) -> String? {
            HelloItem.Added(name: "x", day: "", eventId: "", title: "", eventDate: day, startTime: time, count: 1,
                            picture: nil, pictureIsPhoto: false, photo: nil).when(now: now)
        }
        XCTAssertEqual(when("2026-10-21", "7 PM"), "Tonight 7 PM")
        XCTAssertEqual(when("2026-10-22", "6 PM"), "Tomorrow 6 PM")
        XCTAssertEqual(when("2026-10-23", "6 PM"), "Fri 6 PM")
        XCTAssertEqual(when("2026-10-24", nil), "Sat")
        XCTAssertEqual(when("2026-11-20", "6 PM"), "Nov 20")
    }

    /// The first look only notes the feed. After it, a card that wasn't there is new, however long
    /// ago it was found (one posted a month out reaches the feed two weeks before); more the same
    /// day, not yet said, add up.
    func testANewCardOnTheFeedIsNew() {
        let (inbox, _) = inbox()
        let old = card("a", followed: "Clemens Library", found: "2026-10-01 06:00")
        inbox.look(at: [old], now: town("2026-10-21 09:00"))
        XCTAssertNil(inbox.next)
        inbox.look(at: [old, card("b", followed: "Clemens Library", found: "2026-10-02 06:00")], now: town("2026-10-21 10:00"))
        XCTAssertEqual(inbox.next?.id, "added:Clemens Library:2026-10-21")
        XCTAssertEqual(inbox.next?.at, town("2026-10-21 10:00"), "when it reached you")
        inbox.look(at: [old, card("b", followed: "Clemens Library", found: "2026-10-02 06:00"),
                        card("c", followed: "Clemens Library", found: "2026-10-21 11:00")], now: town("2026-10-21 11:30"))
        XCTAssertEqual(inbox.items.count, 1)
        guard case .added(let both) = inbox.next?.what else { return XCTFail("one item") }
        XCTAssertEqual(both.count, 2)
        XCTAssertEqual(both.eventId, "c")
        inbox.forgetAccount()
        XCTAssertNil(inbox.next)
        inbox.look(at: [card("d", followed: "Clemens Library", found: "2026-10-21 12:00")], now: town("2026-10-21 12:30"))
        XCTAssertNil(inbox.next, "another account looks afresh")
    }

    /// On the morning open it comes after your own day, as a contact who joined does.
    func testWhatYouFollowAddedWaitsForYourDay() {
        let night = card("a", followed: "Clemens Library", found: "2026-10-21 06:00")
        let added = HelloItem(what: .added(HelloItem.Added.found([night], now: town("2026-10-21 09:00"))[0]),
                              at: town("2026-10-21 06:00"))
        XCTAssertTrue(added.waitsForYourDay)
        XCTAssertFalse(HelloItem(what: .accepted(kate), at: Date()).waitsForYourDay)
        let rock = event("Rocktoberfest", "2026-10-21", "4 PM")
        let line = added.message(town: feed([night]), now: town("2026-10-21 09:00"))
        XCTAssertEqual(HelloDrop.message(now: town("2026-10-21 09:00"), lastSeen: nil, going: [rock], groups: [],
                                         town: [], waiting: line)?.text, "Rocktoberfest is today at 4")
        XCTAssertEqual(HelloDrop.message(now: town("2026-10-21 09:00"), lastSeen: nil, going: [], groups: [],
                                         town: [], waiting: line)?.text, "Clemens Library added an event")
    }

    // MARK: The "added" line opens its Events (added-pill 02)

    /// ROCORI's 6 new Events, made in one order, on six days in another.
    private var rocoriSix: [FeedCardItem] {
        [("g1", "2026-10-27"), ("g2", "2026-10-23"), ("g3", "2026-10-25"), ("g4", "2026-10-22"), ("g5", "2026-10-26"),
         ("g6", "2026-10-24")].enumerated().map { index, game in
            card(game.0, followed: "ROCORI", found: "2026-10-21 0\(index + 1):00", day: game.1)
        }
    }

    /// "ROCORI added 6 events" keeps all 6 and opens down into them, soonest first, as a count's list does; the words
    /// count only those still on the Town feed: 2 left say 2 and list 2, 1 opens its Event, none says nothing.
    func testAnAddedLineCountsAndOpensItsEventsStillOnTheFeed() {
        let now = town("2026-10-21 09:00")
        let six = rocoriSix
        guard let added = HelloItem.Added.found(six, now: now).first else { return XCTFail("one item") }
        XCTAssertEqual(Set(added.ids), ["g1", "g2", "g3", "g4", "g5", "g6"], "every Event's id")
        let item = HelloItem(what: .added(added), at: now)

        let all = item.message(town: feed(six), now: now)
        XCTAssertEqual(all?.text, "ROCORI added 6 events")
        guard case .events(let rows)? = all?.target else { return XCTFail("6 open the pill down") }
        XCTAssertEqual(rows.map(\.id), ["g4", "g2", "g6", "g3", "g5", "g1"], "soonest first")

        let two = item.message(town: feed([six[0], six[2]] + [card("z", followed: nil, found: "2026-10-21 08:00")]), now: now)
        XCTAssertEqual(two?.text, "ROCORI added 2 events", "the words' number is the rows")
        guard case .events(let left)? = two?.target else { return XCTFail("2 open the pill down") }
        XCTAssertEqual(left.map(\.id), ["g3", "g1"])

        let lone = feed([six[4]])
        let one = item.message(town: lone, now: now)
        XCTAssertEqual(one?.text, "ROCORI added an event")
        XCTAssertEqual(one?.target, .event(lone[0].item), "one opens its Event")

        XCTAssertNil(item.message(town: feed([card("z", followed: nil, found: "2026-10-21 08:00")]), now: now),
                     "none left: not said")
    }

    /// More of ROCORI's found later the same day join the same item and the same list, and the picture is picked
    /// again over them all: the morning's away game keeps ROCORI's logo though the later two give none.
    func testASameDayBatchJoinsTheSameList() {
        let (inbox, _) = inbox()
        let old = card("old", followed: "Clemens Library", found: "2026-10-01 06:00")
        let away = hosted("away", followed: "ROCORI", host: "Albany High School", picture: albanyHigh, game: awayGame())
        let concert = hosted("concert", followed: "ROCORI", host: "Paramount Center", found: "2026-10-21 10:00")
        let recital = hosted("recital", followed: "ROCORI", host: "Paramount Center", found: "2026-10-21 10:30")
        inbox.look(at: [old], now: town("2026-10-21 07:00"))
        inbox.look(at: [old, away], now: town("2026-10-21 09:00"))
        inbox.look(at: [old, away, concert, recital], now: town("2026-10-21 11:00"))

        XCTAssertEqual(inbox.items.count, 1, "one item a day")
        guard let item = inbox.next, case .added(let both) = item.what else { return XCTFail("one item") }
        XCTAssertEqual(Set(both.ids), ["away", "concert", "recital"])
        XCTAssertEqual(both.count, 3)
        XCTAssertEqual(both.eventId, "recital", "the newest")
        XCTAssertEqual(both.picture, URL(string: "https://x/rocori.png"), "still ROCORI's")
        let line = item.message(town: feed([old, away, concert, recital]), now: town("2026-10-21 11:00"))
        XCTAssertEqual(line?.text, "ROCORI added 3 events")
        guard case .events(let rows)? = line?.target else { return XCTFail("the same list") }
        XCTAssertEqual(Set(rows.map(\.id)), ["away", "concert", "recital"])
    }

    /// The page of what you follow is kept on the item as its Events show it when found, and picked again when a later
    /// batch joins, keeping the one known before once those Events have left the Town feed: your side's school in one
    /// of its games, else the Group putting one on (added-pill review). Never another's Group.
    func testAnAddedItemKeepsThePageItsEventsShowed() throws {
        let (inbox, _) = inbox()
        let json = """
        {"sport": "Boys Basketball", "occasion": null,
         "teams": [{"name": "Albany", "short": "Albany", "logo": "https://x/albany.png", "id": "u-albany"},
                   {"name": "ROCORI", "short": "ROCORI", "logo": "https://x/rocori.png", "id": "u-rocori", "local": true}]}
        """
        let game = try JSONDecoder().decode(Game.self, from: Data(json.utf8))
        let old = card("old", followed: nil, found: "2026-10-01 06:00")
        let away = hosted("away", followed: "ROCORI", host: "Albany High School", game: game, found: "2026-10-21 08:00")
        let concert = hosted("concert", followed: "ROCORI", host: "Paramount Center", found: "2026-10-21 10:00")
        let school = HelloItem.Added.Page.school(id: "u-rocori", name: "ROCORI", logo: URL(string: "https://x/rocori.png"))
        inbox.look(at: [old], now: town("2026-10-21 07:00"))
        inbox.look(at: [old, away], now: town("2026-10-21 09:00"))
        guard case .added(let found) = inbox.next?.what else { return XCTFail("found") }
        XCTAssertEqual(found.page, school, "ROCORI's page, from your side of the game")
        let item = HelloItem(what: .added(found), at: town("2026-10-21 09:00"))
        XCTAssertEqual(item.message(town: feed([away]), now: town("2026-10-21 09:00"))?.team, true, "a team keeps its letter")
        XCTAssertEqual(item.row(town: []).picture, .team(found.picture))
        inbox.look(at: [old, concert], now: town("2026-10-21 11:00"))
        guard case .added(let both) = inbox.next?.what else { return XCTFail("one item") }
        XCTAssertEqual(both.count, 2)
        XCTAssertEqual(both.page, school, "the game has left the Town feed: the page known before")

        var knit = hosted("knit", followed: "Joetown Knitters", host: "Joetown Knitters")
        knit.groupID = "g-knit"
        XCTAssertEqual(HelloItem.Added.found([knit], now: town("2026-10-21 09:00")).first?.page, .group(id: "g-knit"))
        var atTheHouse = hosted("house", followed: "The House", host: "Joetown Knitters")
        atTheHouse.groupID = "g-knit"
        XCTAssertNil(HelloItem.Added.found([atTheHouse], now: town("2026-10-21 09:00")).first?.page,
                     "a Group's Event at the Place you follow: not the Place's page")
        XCTAssertEqual(HelloItem.Added.found([knit], now: town("2026-10-21 09:00")).first?.isTeam, false, "a Group wears its circle")
    }

    /// The pill's memory saved before this change (no ids) still loads, and its item acts as its one Event.
    func testAPillMemorySavedBeforeStillLoads() {
        let (_, keep) = inbox()
        let at = town("2026-10-21 09:00")
        let saved = """
        [{"what": {"added": {"_0": {"name": "ROCORI", "day": "2026-10-21", "eventId": "g4",
                                    "title": "Board Game Night", "eventDate": "2026-10-22", "startTime": "6 PM",
                                    "count": 6, "picture": "https://x/albany-high.png", "pictureIsPhoto": false}}},
          "at": \(at.timeIntervalSinceReferenceDate), "told": false}]
        """
        keep.set(Data(saved.utf8), forKey: HelloInbox.itemsKey)
        let loaded = HelloInbox(keep: keep, now: town("2026-10-21 10:00"))
        guard case .added(let old) = loaded.next?.what else { return XCTFail("nothing waiting is lost") }
        XCTAssertEqual(old.ids, ["g4"], "one id")
        let line = loaded.next?.message(town: feed(rocoriSix), now: town("2026-10-21 10:00"))
        XCTAssertEqual(line?.text, "ROCORI added an event")
        guard case .event(let opens)? = line?.target else { return XCTFail("its one Event") }
        XCTAssertEqual(opens.id, "g4")
    }

    // MARK: Whose picture (added-pill 01)

    /// Albany at home to ROCORI: on Albany's calendar, so Albany hosts it.
    private func awayGame() -> Game {
        let json = """
        {"sport": "Boys Basketball", "occasion": null,
         "teams": [{"name": "Albany", "short": "Albany", "logo": "https://x/albany.png"},
                   {"name": "ROCORI", "short": "ROCORI", "logo": "https://x/rocori.png", "local": true}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    /// A card of what you follow, with its host as the Town feed names it.
    private func hosted(_ id: String, followed: String?, host: String, picture: PlacePicture? = nil, game: Game? = nil,
                        found: String = "2026-10-21 08:00") -> FeedCardItem {
        var made = card(id, followed: followed, found: found)
        made.hostName = host
        made.hostPicture = picture
        made.game = game
        return made
    }

    private var albanyHigh: PlacePicture { PlacePicture(url: URL(string: "https://x/albany-high.png")!, kind: .logo) }

    /// "ROCORI added 2 events" shows ROCORI's logo, also when its newest Event is an away game read from Albany's
    /// calendar with Albany as its host: your own follow's picture first; with the follows read failed, your side's
    /// logo; never another school's.
    func testAnAwayGameFromTheOtherSchoolsCalendarShowsYourSchoolsLogo() {
        let now = town("2026-10-21 09:00")
        let rocori = URL(string: "https://x/rocori.png")
        let cards = [hosted("concert", followed: "ROCORI", host: "ROCORI High School", found: "2026-10-21 06:00"),
                     hosted("away", followed: "ROCORI", host: "Albany High School", picture: albanyHigh, game: awayGame())]
        let failed = HelloItem.Added.found(cards, now: now, follows: nil)
        XCTAssertEqual(failed.first?.eventId, "away", "the newest")
        XCTAssertEqual(failed.first?.picture, rocori, "no follows: your side's logo, not Albany's")
        let item = HelloItem(what: .added(failed[0]), at: now)
        XCTAssertEqual(item.message(town: feed(cards), now: now)?.logo, rocori)
        XCTAssertEqual(item.message(town: feed(cards), now: now)?.photo, false, "a logo, whole on its white disc")
        XCTAssertEqual(item.row(now: now, town: []).picture, .logo(rocori), "the bell's row, the same")

        let crest = FollowRow(targetType: .team, targetId: "u-rocori", name: "ROCORI", kind: "team",
                              picture: "https://x/rocori-crest.png", pictureKind: "logo")
        XCTAssertEqual(HelloItem.Added.found(cards, now: now, follows: [crest]).first?.picture,
                       URL(string: "https://x/rocori-crest.png"), "your own follow's picture first")
        XCTAssertNil(HelloItem.Added.found([hosted("tourney", followed: "ROCORI", host: "Albany High School",
                                                   picture: albanyHigh)], now: now, follows: nil).first?.picture,
                     "another school's Event: never its picture")
        let own = PlacePicture(url: URL(string: "https://x/rocori-high.png")!, kind: .logo)
        let concert = hosted("concert", followed: "ROCORI", host: "ROCORI High School", picture: own)
        XCTAssertNil(HelloItem.Added.found([concert], now: now, follows: nil).first?.picture,
                     "a host is what you follow by its exact name only: ROCORI High School isn't ROCORI")
        XCTAssertEqual(HelloItem.Added.found([concert], now: now, follows: [crest]).first?.picture,
                       URL(string: "https://x/rocori-crest.png"), "its own school's Event: your follow's picture")
    }

    /// A followed Place's, person's and Town page's Events show its own picture; with none known, the name's first
    /// letter on the white disc, never another host's or Place's picture.
    func testWhatYouFollowShowsItsOwnPictureElseItsLetter() {
        let now = town("2026-10-21 09:00")
        func added(_ card: FeedCardItem, follows: [FollowRow]? = nil) -> HelloItem.Added? {
            HelloItem.Added.found([card], now: now, follows: follows).first
        }
        let badHabit = PlacePicture(url: URL(string: "https://x/bad-habit.png")!, kind: .logo)
        let own = added(hosted("a", followed: "Bad Habit Brewing", host: "Bad Habit Brewing", picture: badHabit))
        XCTAssertEqual(own?.picture, badHabit.url, "a Place putting on its own Event")
        XCTAssertEqual(own?.pictureIsPhoto, false)

        let drummers = PlacePicture(url: URL(string: "https://x/drummers.jpg")!, kind: .photo)
        let atBadHabit = hosted("b", followed: "Bad Habit Brewing", host: "Cardio Drumming", picture: drummers)
        XCTAssertNil(added(atBadHabit)?.picture, "another host at the Place you follow: never its picture")
        let place = FollowRow(targetType: .place, targetId: "p", name: "Bad Habit Brewing", kind: "bar",
                              picture: "https://x/bad-habit-follow.png", pictureKind: "logo")
        XCTAssertEqual(added(atBadHabit, follows: [place])?.picture, URL(string: "https://x/bad-habit-follow.png"))

        let kay = FollowRow(targetType: .profile, targetId: "k", name: "Kay Lindqvist", kind: nil,
                            picture: "https://x/kay.jpg", pictureKind: "photo")
        let porchNight = hosted("c", followed: "Kay Lindqvist", host: "")
        let porch = HelloItem(what: .added(added(porchNight, follows: [kay])!), at: now)
        XCTAssertEqual(porch.message(town: feed([porchNight]), now: now)?.logo, URL(string: "https://x/kay.jpg"))
        XCTAssertEqual(porch.message(town: feed([porchNight]), now: now)?.photo, true, "a person's photo, round")
        XCTAssertEqual(porch.row(now: now, town: []).picture, .place(URL(string: "https://x/kay.jpg")))

        let city = FollowRow(targetType: .page, targetId: "city", name: "City of St. Joseph", kind: "City government",
                             picture: "https://x/city.png", pictureKind: "logo")
        XCTAssertEqual(added(hosted("d", followed: "City of St. Joseph", host: "City of St. Joseph"), follows: [city])?.picture,
                       URL(string: "https://x/city.png"))

        var library = hosted("e", followed: "Clemens Library", host: "Friends of the Library", picture: drummers)
        library.place = .placePhoto(URL(string: "https://x/library.jpg")!, credit: nil)
        let none = HelloItem(what: .added(added(library, follows: [kay, city])!), at: now)
        XCTAssertNil(none.message(town: feed([library]), now: now)?.logo, "nothing known: no other host's or Place's picture")
        XCTAssertEqual(none.message(town: feed([library]), now: now)?.name, "Clemens Library", "its initials circle")
        XCTAssertEqual(none.row(now: now, town: []).picture, .logo(nil), "the bell, the same")
    }

    /// A post as a Place (business-accounts 15) carries no source name, only its host row: the Place's own Following
    /// row shows that row's mark, as its card does, before the follows are read, never its letter.
    func testAPlacesOwnPostShowsItsCardsMarkBeforeTheFollowsAreRead() {
        var post = hosted("a", followed: "Holistic Flower Farm", host: "")
        post.host = FollowRow(targetType: .place, targetId: "h", name: "Holistic Flower Farm", kind: nil,
                              picture: "https://x/holistic-logo.png", pictureKind: "logo")
        let picture = HelloItem.Added.picture(of: "Holistic Flower Farm", in: [post], follows: nil)
        XCTAssertEqual(picture?.url, URL(string: "https://x/holistic-logo.png"))
        XCTAssertEqual(picture?.photo, false)
        XCTAssertNil(HelloItem.Added.picture(of: "Bad Habit Brewing", in: [post], follows: nil), "never another Place's")
    }

    /// Your follow's picture is a logo only when the Following list says "logo"; any other kind is a photo, as that
    /// list draws it. The Town's own page ("town", no picture) is the app's own Town logo, read from nowhere
    /// (added-pill review).
    func testYourFollowsPictureIsALogoOnlyWhenItSaysSo() {
        let now = town("2026-10-21 09:00")
        func found(_ row: FollowRow) -> HelloItem.Added? {
            HelloItem.Added.found([hosted("a", followed: row.name, host: "")], now: now, follows: [row]).first
        }
        let kay = FollowRow(targetType: .profile, targetId: "k", name: "Kay Lindqvist", kind: nil,
                            picture: "https://x/kay.jpg", pictureKind: nil)
        XCTAssertEqual(found(kay)?.pictureIsPhoto, true, "no kind: a photo")
        let porch = FollowRow(targetType: .place, targetId: "p", name: "The Porch", kind: "cafe",
                              picture: "https://x/porch.jpg", pictureKind: "cover")
        XCTAssertEqual(found(porch)?.pictureIsPhoto, true, "any kind but a logo: a photo")
        let logo = FollowRow(targetType: .place, targetId: "b", name: "Bad Habit Brewing", kind: "bar",
                             picture: "https://x/bad-habit.png", pictureKind: "logo")
        XCTAssertEqual(found(logo)?.pictureIsPhoto, false)

        let joetown = FollowRow(targetType: .page, targetId: "joetown", name: Town.townPage, kind: nil, picture: nil,
                                pictureKind: FollowRow.townKind)
        let added = found(joetown)
        XCTAssertEqual(added?.picture, Town.logoURL, "the app's own Town logo")
        XCTAssertEqual(added?.pictureIsPhoto, false)
        let item = HelloItem(what: .added(added!), at: now)
        let line = item.message(town: feed([hosted("a", followed: Town.townPage, host: "")]), now: now)
        XCTAssertEqual(line?.logo, Town.logoURL)
        XCTAssertEqual(line?.pictures(), FeedPictures(), "in the app: nothing to read")
        XCTAssertEqual(item.row(now: now, town: []).picture, .logo(Town.logoURL), "the bell's row, the same")
    }

    /// One saved before this change with no picture (a photo, by its old default) still gets its initials on the bell.
    func testAnOldItemWithNoPictureShowsItsInitials() {
        let old = HelloItem(what: .added(HelloItem.Added(name: "Clemens Library", day: "2026-10-21", eventId: "e",
                                                         title: "Board Game Night", eventDate: nil, startTime: nil,
                                                         count: 1, picture: nil, pictureIsPhoto: true, photo: nil)),
                            at: town("2026-10-21 09:00"))
        XCTAssertEqual(old.row(town: []).picture, .logo(nil))
        XCTAssertEqual(old.message(town: [event("e", "2026-10-23", "6 PM")])?.photo, false)
        XCTAssertEqual(old.message(town: [event("e", "2026-10-23", "6 PM")])?.name, "Clemens Library")
    }

    /// Found while what you follow is known, an "added" item takes its own follow's picture; one found before takes
    /// it once they're read, so the pill and the bell show the same; another account's are forgotten.
    func testWhatYouFollowGivesAnAddedItemItsOwnPicture() {
        let (inbox, _) = inbox()
        let kay = FollowRow(targetType: .profile, targetId: "k", name: "Kay Lindqvist", kind: nil,
                            picture: "https://x/kay.jpg", pictureKind: "photo")
        let old = card("a", followed: "Kay Lindqvist", found: "2026-10-01 06:00")
        let porch = card("b", followed: "Kay Lindqvist", found: "2026-10-21 08:00")
        inbox.look(at: [old], now: town("2026-10-21 09:00"))
        inbox.look(at: [old, porch], now: town("2026-10-21 10:00"))
        guard case .added(let before) = inbox.next?.what else { return XCTFail("found") }
        XCTAssertNil(before.picture, "nothing of Kay's on the card")

        inbox.know(follows: [kay])
        guard let item = inbox.next, case .added(let after) = item.what else { return XCTFail("still waiting") }
        XCTAssertEqual(after.picture, URL(string: "https://x/kay.jpg"))
        XCTAssertTrue(after.pictureIsPhoto)
        XCTAssertEqual(item.at, town("2026-10-21 10:00"), "still when it reached you")

        inbox.look(at: [old, porch, card("c", followed: "Kay Lindqvist", found: "2026-10-21 11:00")],
                   now: town("2026-10-21 11:30"))
        guard case .added(let both) = inbox.next?.what else { return XCTFail("one item") }
        XCTAssertEqual(both.count, 2)
        XCTAssertEqual(both.picture, URL(string: "https://x/kay.jpg"), "found with the follows known")

        inbox.forgetAccount()
        XCTAssertNil(inbox.follows, "another account's follows are read again")
    }

    /// A count's game row with no photo of its own shows your side's logo when you follow one of its teams, as the
    /// "added" line does; a game you don't follow keeps who puts it on.
    func testACountsGameRowShowsYourSidesLogo() {
        let now = town("2026-10-21 09:00")
        let yours = HelloDrop.Listed(YouCalendar.event(from: hosted("away", followed: "ROCORI", host: "Albany High School",
                                                                     picture: albanyHigh, game: awayGame()))!, now: now)
        XCTAssertEqual(yours.picture, URL(string: "https://x/rocori.png"))
        XCTAssertTrue(yours.logo)
        let theirs = HelloDrop.Listed(YouCalendar.event(from: hosted("other", followed: nil, host: "Albany High School",
                                                                      picture: albanyHigh, game: awayGame()))!, now: now)
        XCTAssertEqual(theirs.picture, albanyHigh.url, "as before")
        XCTAssertTrue(theirs.logo)
    }

    /// A count's row of something you follow (added-pill review): the Event's own photo, else whose picture as the
    /// "added" line picks it, else the name's initials; never its Place's photo or another host's
    /// picture. A row of nothing you follow keeps its photo (its Place's too), else who puts it on, and its host's
    /// initials when that logo can't load.
    func testACountsRowOfWhatYouFollowNeverShowsItsPlaceOrAnotherHost() {
        func listed(_ title: String, followed: String?, photo: String? = nil, place: PlacePicture? = nil,
                    host: String = "", hostPicture: PlacePicture? = nil, game: Game? = nil) -> HelloDrop.Listed {
            var made = FeedCardItem(UpcomingEvent(id: title, title: title, eventDate: "2026-10-23", startTime: "6 PM",
                                                  location: nil, goingCount: 0, createdAt: "", imageUrl: photo,
                                                  placePicture: place))
            made.followed = followed
            made.hostName = host
            made.hostPicture = hostPicture
            made.game = game
            return HelloDrop.Listed(YouCalendar.event(from: made)!, now: town("2026-10-21 09:00"))
        }
        let arena = PlacePicture(url: URL(string: "https://x/albany-arena.jpg")!, kind: .photo)
        let paramount = PlacePicture(url: URL(string: "https://x/paramount.png")!, kind: .logo)

        let concert = listed("Winter Concert", followed: "ROCORI", photo: "https://x/concert.jpg", place: arena)
        XCTAssertEqual(concert.picture, URL(string: "https://x/concert.jpg"), "the Event's own photo")
        XCTAssertFalse(concert.logo)

        let away = listed("Albany vs ROCORI", followed: "ROCORI", place: arena, host: "Albany High School",
                          hostPicture: albanyHigh, game: awayGame())
        XCTAssertEqual(away.picture, URL(string: "https://x/rocori.png"), "your side's logo, not Albany's arena")
        XCTAssertTrue(away.logo)
        XCTAssertEqual(away.name, "ROCORI", "whose initials show when its logo can't load")

        let recital = listed("Spring Recital", followed: "ROCORI", place: arena, host: "Paramount Center",
                             hostPicture: paramount)
        XCTAssertNil(recital.picture, "never its Place's photo or another host's logo")
        XCTAssertEqual(recital.name, "ROCORI")

        let fair = listed("Fall Fair", followed: nil, place: arena)
        XCTAssertEqual(fair.picture, arena.url, "nothing you follow: as before")
        XCTAssertFalse(fair.logo)
        let trivia = listed("Trivia Night", followed: nil, host: "Paramount Center", hostPicture: paramount)
        XCTAssertEqual(trivia.picture, paramount.url)
        XCTAssertTrue(trivia.logo)
        XCTAssertEqual(trivia.name, "Paramount Center", "its host, as its small card")
    }

    /// Never an empty white disc on the pill: a logo that can't be drawn shows a team's letter, the line's own
    /// first, or the initials of what you follow.
    func testALogoThatCantBeDrawnShowsALetterOrInitials() {
        let score = HelloItem(what: .final(HelloItem.Final(TeamFinal.sample(won: true))!), at: Date())
        XCTAssertEqual(score.message(town: [])?.initial, "J", "Johnnies")
        let pint = event("e", "2026-10-23", "6 PM")
        let added = HelloItem(what: .added(HelloItem.Added(name: "Bad Habit Brewing", day: "2026-10-21", eventId: "e",
                                                           title: "Pint Night", eventDate: nil, startTime: nil, count: 1,
                                                           picture: URL(string: "https://x/bad-habit.png"),
                                                           pictureIsPhoto: false, photo: nil)),
                              at: Date())
        XCTAssertEqual(added.message(town: [pint])?.name, "Bad Habit Brewing")
    }

    /// Each kind as the pill and the bell say it.
    func testThePillAndTheBellSayEachKind() {
        let joined = HelloItem(what: .joined(sam), at: Date())
        XCTAssertEqual(joined.message(town: [])?.text, "Sam joined BlockParty")
        XCTAssertEqual(joined.row(town: []).name, "Sam Rivera")
        XCTAssertEqual(joined.row(town: []).words, "joined BlockParty.")
        XCTAssertEqual(joined.row(town: []).picture, .photo("https://x/sam.jpg"))
        let score = HelloItem(what: .final(HelloItem.Final(TeamFinal.sample(won: true))!), at: Date())
        XCTAssertEqual(score.message(town: [])?.text, "Johnnies beat Gusties 33–23")
        XCTAssertEqual(score.message(town: [])?.tint, 0xBC0E33)
        XCTAssertEqual(score.row(town: []).name, "Johnnies")
        XCTAssertEqual(score.row(town: []).words, "beat Gusties 33–23.")
        XCTAssertEqual(HelloItem.Final(final([33, 23], mine: 0))?.teamPage?.id, "4f0b2c1e-0000-4000-8000-000000000001",
                       "a final opens its team's page")
        XCTAssertNil(HelloItem.Final(final([23, 33], mine: 1))?.teamPage, "a team from away has none")
        XCTAssertEqual(HelloItem.Final(final([33, 23], mine: 0))?.teamPage?.oneSport, false, "a school has its activities")
        XCTAssertEqual(HelloItem.Final(final([33, 23], mine: 0, town: "St. Cloud"))?.teamPage?.oneSport, true,
                       "a town team's page opens with no activities skeleton, Search read or not (school-search 13)")
        let kept = try? JSONDecoder().decode(HelloItem.Final.Page.self, from: Data(#"{"id": "u1", "name": "Joes"}"#.utf8))
        XCTAssertEqual(kept?.oneSport, nil, "an item kept before reads as before")
        XCTAssertNil(HelloItem.Final(final([1, 0], mine: 5)), "a final with no side of yours isn't kept")
    }

    // MARK: A followed team's final (hello-drop 03)

    private func final(_ score: [Int], mine: Int, colors: [String]? = ["#BC0E33", "#02A2E2"], town: String? = nil) -> TeamFinal {
        let colorsJSON = colors.map { "[" + $0.map { "\"\($0)\"" }.joined(separator: ",") + "]" } ?? "null"
        let json = """
        {"event_id": "e1", "mine": \(mine), "game": {"sport": "Football", "occasion": null, "final": [\(score[0]), \(score[1])],
          "teams": [{"name": "Saint John's", "short": "Saint John's", "logo": "https://x/sju.png", "color": "#C20430",
                     "id": "4f0b2c1e-0000-4000-8000-000000000001", "local": true, "colors": \(colorsJSON),
                     "town": \(town.map { "\"\($0)\"" } ?? "null")},
                    {"name": "Gustavus Adolphus", "short": "Gustavus", "logo": null, "color": null, "local": false}]}}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try! decoder.decode(TeamFinal.self, from: Data(json.utf8))
    }

    func testYourTeamsScoreComesFirst() {
        XCTAssertEqual(final([33, 23], mine: 0).text, "Saint John's beat Gustavus 33–23")
        XCTAssertEqual(TeamFinal.sample(won: true).text, "Johnnies beat Gusties 33–23")
        XCTAssertEqual(final([33, 23], mine: 1).text, "Gustavus lost to Saint John's 23–33")
        XCTAssertEqual(final([7, 7], mine: 0).text, "Saint John's tied Gustavus 7–7")
    }

    /// `my_team_finals` sends the live score too, for a tied game's penalty kicks (game-card 15).
    func testAGameWonOnPenaltiesIsNoTie() throws {
        let finalOn = { (mine: Int) -> TeamFinal in
            let json = """
            {"event_id": "e1", "mine": \(mine), "game": {"sport": "Soccer", "occasion": null, "final": [1, 1],
              "live": {"score": [1, 1], "period": "OT", "complete": true, "clock_s": 6600, "shootout": {"score": [5, 4], "who": "CSB"}},
              "teams": [{"name": "Saint Benedict", "short": "Saint Ben's", "nickname": "Bennies", "local": true},
                        {"name": "Macalester", "short": "Macalester"}]}}
            """
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try! decoder.decode(TeamFinal.self, from: Data(json.utf8))
        }
        XCTAssertEqual(finalOn(0).text, "Bennies beat Macalester 5–4 on penalties")
        XCTAssertTrue(finalOn(0).won)
        XCTAssertEqual(finalOn(1).text, "Macalester lost to Bennies 4–5 on penalties")
        XCTAssertFalse(finalOn(1).won)
    }

    /// A win takes the team's logo colours, the pill the first and the confetti all; a loss neither.
    func testAWinTakesTheTeamsColours() {
        let win = HelloDrop.final(final([33, 23], mine: 0))
        XCTAssertEqual(win?.tint, 0xBC0E33)
        XCTAssertEqual(win?.confetti, [0xBC0E33, 0x02A2E2])
        XCTAssertNotNil(win?.logo)
        let loss = HelloDrop.final(final([23, 33], mine: 0))
        XCTAssertNil(loss?.tint)
        XCTAssertNil(loss?.confetti)
        // No logo colours yet: its one colour.
        XCTAssertEqual(HelloDrop.final(final([33, 23], mine: 0, colors: nil))?.tint, 0xC20430)
    }

    func testTheTeamsPageIsOnlyForLocalTeams() {
        let game = final([1, 0], mine: 0).game
        XCTAssertTrue(game.teams[0].hasPage)
        XCTAssertFalse(game.teams[1].hasPage)
    }

    /// Cathedral's gold takes ink words; Saint John's red takes white.
    func testLightTintsTakeInk() {
        XCTAssertTrue(HelloDrop.light(0xFEE291))
        XCTAssertFalse(HelloDrop.light(0xBC0E33))
    }

    // MARK: Town news (hello-drop 03)

    private func post(_ id: String, published: String) -> TownNews {
        TownNews(id: id, place: "Sal's", words: "Meat raffle moved to Saturday", post: URL(string: "https://instagram.com/p/x")!,
                 leavesAt: town("2026-10-30 00:00"), published: town(published))
    }

    /// The feed's first post newer than your last open; one you saw before stays quiet.
    func testTownNewsSinceYourLastOpen() {
        let old = post("old", published: "2026-10-20 09:00")
        let new = post("new", published: "2026-10-21 07:00")
        XCTAssertEqual(message("2026-10-21 09:00", lastSeen: "2026-10-20 20:00", news: [old, new]),
                       "Sal's: Meat raffle moved to Saturday")
        // With the place's picture beside them, the words stand alone.
        var pictured = new
        pictured.picture = PlacePicture(url: URL(string: "https://x/sals.png")!, kind: .logo)
        XCTAssertEqual(message("2026-10-21 09:00", lastSeen: "2026-10-20 20:00", news: [pictured]),
                       "Meat raffle moved to Saturday")
        XCTAssertNotEqual(message("2026-10-21 09:00", lastSeen: "2026-10-21 08:00", news: [old, new]),
                          "Sal's: Meat raffle moved to Saturday")
    }

    // MARK: The message

    /// Top down, the first true one wins.
    func testYourEventTodayComesFirst() {
        let rock = event("Rocktoberfest", "2026-10-21", "4 PM")
        XCTAssertEqual(message("2026-10-21 09:00", going: [rock], town: [event("x", "2026-10-21", "6 PM", friends: ["Sam"])]),
                       "Rocktoberfest is today at 4")
        XCTAssertNotEqual(message("2026-10-21 09:00", going: [event("Gone", "2026-10-21", "4 PM", cancelled: true)]),
                          "Gone is today at 4", "a called-off Event never leads")
    }

    func testYourGroupMeetsToday() {
        let lions = TownGroup(id: "l", name: "Lions Club",
                              meetings: [TownGroup.Meeting(what: "Meeting", day: "2026-10-21", time: "19:00")])
        XCTAssertEqual(message("2026-10-21 09:00", groups: [lions]), "Lions Club meets tonight at 7")
    }

    /// A St. Cloud club's run in St. Cloud is on its Group page, never the St. Joseph hello.
    func testAGroupsRunOutOfTownIsNoHello() {
        var runners = TownGroup(id: "r", name: "St. Cloud River Runners", meetings: [
            TownGroup.Meeting(what: "Old Timers Run/Walk", day: "2026-10-21", time: "10:00", away: true)])
        XCTAssertNil(message("2026-10-21 09:00", groups: [runners]))
        runners.meetings[0].away = false
        XCTAssertEqual(message("2026-10-21 09:00", groups: [runners]), "St. Cloud River Runners meets today at 10",
                       "the same run in town is one")
        let decoded = try? JSONDecoder().decode(TownGroup.Meeting.self, from: Data(
            #"{"what": "Coffee Run", "day": "2026-10-25", "time": "07:30", "where": "The Local Blend", "away": false}"#.utf8))
        XCTAssertEqual(decoded?.away, false, "a calendar's meeting decodes with its away")
    }

    func testFriendsGoingToday() {
        let town = [event("Trivia", "2026-10-21", "7 PM", friends: ["Sam", "Ana", "Kim"])]
        XCTAssertEqual(message("2026-10-21 09:00", town: town), "Sam and 2 friends are going tonight")
        XCTAssertEqual(message("2026-10-21 09:00", town: [event("Walk", "2026-10-21", "10 AM", friends: ["Sam"])]),
                       "Sam is going today")
    }

    func testYourEventTomorrow() {
        XCTAssertEqual(message("2026-10-21 09:00", going: [event("Farmers Market", "2026-10-22", "8 AM")]),
                       "Farmers Market is tomorrow")
    }

    // MARK: What you follow, today (hello-drop 09)

    private func game() -> Game {
        let json = """
        {"sport": "Football", "occasion": null,
         "teams": [{"name": "Gustavus Adolphus", "short": "Gustavus", "logo": "https://x/gus.png", "nickname": "Gusties"},
                   {"name": "Saint John's", "short": "Saint John's", "logo": "https://x/sju.png", "local": true,
                    "nickname": "Johnnies"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    private func followed(_ title: String, _ time: String?, followed: String? = "Saint John's", game: Game? = nil,
                          picture: PlacePicture? = nil, day: String = "2026-10-21") -> DailyEvent {
        var card = FeedCardItem(UpcomingEvent(id: title, title: title, eventDate: day, startTime: time, location: nil,
                                              goingCount: 0, createdAt: ""))
        card.followed = followed
        card.game = game
        card.hostPicture = picture
        return YouCalendar.event(from: card)!
    }

    private func line(_ now: String, going: [DailyEvent] = [], town: [DailyEvent]) -> HelloDrop.Message? {
        HelloDrop.message(now: self.town(now), lastSeen: nil, going: going, groups: [], town: town)
    }

    /// Your side first, by what you follow, with your team's logo; a tap opens the game.
    func testATeamYouFollowPlaysToday() {
        let football = followed("Football", "1 PM", game: game())
        let said = line("2026-10-21 09:00", town: [football])
        XCTAssertEqual(said?.text, "Johnnies vs Gusties today at 1")
        XCTAssertEqual(said?.logo, URL(string: "https://x/sju.png"))
        XCTAssertEqual(said?.target, .event(football.item))
        XCTAssertEqual(line("2026-10-21 09:00", town: [followed("Football", "7 PM", followed: "Gustavus Football",
                                                                 game: game())])?.text,
                       "Gusties vs Johnnies tonight at 7", "the side you follow, by its name")
        XCTAssertEqual(line("2026-10-21 09:00", town: [followed("Football", "1 PM", followed: "Clemens Field", game: game())])?.text,
                       "Football today at 1", "a game at a place you follow is that place's Event, not your team's")
        XCTAssertEqual(line("2026-10-21 13:30", town: [followed("Football", "1 PM", game: game())])?.text,
                       "Johnnies vs Gusties today", "on now: no time")
        XCTAssertEqual(line("2026-10-21 09:00", town: [followed("Football", "1 PM", followed: nil, game: game())])?.text,
                       "1 thing happening today", "a game you don't follow is a count")
        XCTAssertNotEqual(line("2026-10-21 09:00", town: [followed("Football", "1 PM", game: game(), day: "2026-10-22")])?.text
                          .hasPrefix("Johnnies"), true, "tomorrow's game isn't today's")
    }

    /// Anything else you follow (a place, a page, a person), its picture at the left and no name.
    func testSomethingYouFollowHasAnEventToday() {
        let logo = PlacePicture(url: URL(string: "https://x/bad-habit.png")!, kind: .logo)
        let said = line("2026-10-21 09:00", town: [followed("Cardio Drumming", "5 PM", followed: "Bad Habit Brewing",
                                                            picture: logo)])
        XCTAssertEqual(said?.text, "Cardio Drumming tonight at 5")
        XCTAssertEqual(said?.logo, logo.url)
        XCTAssertEqual(said?.photo, false)
        XCTAssertEqual(line("2026-10-21 09:00", town: [followed("Craft Sale", "2 PM", followed: "Church of St. Joseph"),
                                                        followed("Cardio Drumming", "5 PM", followed: "Bad Habit Brewing")])?.text,
                       "Craft Sale today at 2", "the soonest")
        XCTAssertEqual(line("2026-10-21 09:00", town: [followed("Cardio Drumming", "5 PM", followed: "Bad Habit Brewing"),
                                                        followed("Football", "7 PM", game: game())])?.text,
                       "Johnnies vs Gusties tonight at 7", "a game first")
    }

    /// One whose only picture is its place's cover shows its logo, else initials, never the cover (town-feed 111).
    func testSomethingYouFollowTodayNeverShowsItsPlacesCover() {
        let logo = URL(string: "https://x/city-logo.png")!
        var card = FeedCardItem(UpcomingEvent(id: "Floor Hockey", title: "Floor Hockey", eventDate: "2026-10-21",
                                              startTime: "6 PM", location: nil, goingCount: 0, createdAt: "",
                                              imageUrl: "https://x/gym.jpg"))
        card.followed = "City of St. Joseph"
        card.place = card.image
        card.placeCover = true
        card.placeLogo = logo
        let said = line("2026-10-21 09:00", town: [YouCalendar.event(from: card)!])
        XCTAssertEqual(said?.text, "Floor Hockey tonight at 6")
        XCTAssertEqual(said?.logo, logo)
        XCTAssertEqual(said?.photo, false)
        card.placeLogo = nil
        XCTAssertNil(line("2026-10-21 09:00", town: [YouCalendar.event(from: card)!])?.logo, "initials, never the cover")
    }

    /// Friends going still beats them; they beat your event tomorrow.
    func testWhatYouFollowSitsFourthAndFifth() {
        let football = followed("Football", "1 PM", game: game())
        XCTAssertEqual(line("2026-10-21 09:00", town: [football, event("Trivia", "2026-10-21", "7 PM", friends: ["Sam"])])?.text,
                       "Sam is going tonight")
        XCTAssertEqual(line("2026-10-21 09:00", going: [event("Farmers Market", "2026-10-22", "8 AM")], town: [football])?.text,
                       "Johnnies vs Gusties today at 1")
    }

    func testGameDaySaysHello() {
        func hello(_ now: String, lastSeen: String = "2026-10-20 20:00", yesterday: String? = nil) -> String {
            HelloDrop.hello(name: "Jesse", now: town(now), lastSeen: town(lastSeen), yesterday: yesterday, gameDay: true).text
        }
        XCTAssertEqual(hello("2026-10-21 08:00", yesterday: "Happy game day"), "Morning, Jesse", "never two days running")
        XCTAssertEqual(hello("2026-10-21 08:00"), "Happy game day, Jesse")
        XCTAssertEqual(hello("2026-10-25 08:00", lastSeen: "2026-10-24 20:00"), "Happy game day, Jesse", "beats Happy Sunday")
        XCTAssertEqual(hello("2026-10-31 08:00", lastSeen: "2026-10-30 20:00"), "Happy Halloween, Jesse")
        XCTAssertEqual(hello("2026-10-21 08:00", lastSeen: "2026-10-17 20:00"), "Welcome back, Jesse")
        let football = followed("Football", "1 PM", game: game())
        XCTAssertTrue(HelloDrop.gameDay(now: town("2026-10-21 08:00"), town: [football]))
        XCTAssertFalse(HelloDrop.gameDay(now: town("2026-10-21 23:00"), town: [football]), "over")
        XCTAssertFalse(HelloDrop.gameDay(now: town("2026-10-21 08:00"), town: [followed("Football", "1 PM", followed: nil,
                                                                                         game: game())]))
        XCTAssertFalse(HelloDrop.gameDay(now: town("2026-10-21 08:00"), town: [followed("Trivia", "7 PM")]), "not a game")
        XCTAssertFalse(HelloDrop.gameDay(now: town("2026-10-21 08:00"), town: [followed("Football", "1 PM", followed: "Clemens Field",
                                                                                         game: game())]), "a place, not a team")
    }

    // MARK: A contact who joined (hello-drop 04)

    private func person(_ id: String, _ name: String, since: String?, _ relation: Neighbor.Relation = .stranger,
                        photo: String? = nil) -> Neighbor {
        Neighbor(userId: id, displayName: name, avatarUrl: photo, since: since, relation: relation, mutualFriends: 0)
    }

    /// After your own events and friends going, ahead of the town's news and counts.
    func testAContactWhoJoinedComesAfterYourOwnDay() {
        let sam = person("1", "Sam Rivera", since: "2026-10-21T01:00:00Z")
        let news = [post("new", published: "2026-10-21 07:00")]
        XCTAssertEqual(message("2026-10-21 09:00", lastSeen: "2026-10-20 20:00", news: news, joined: sam),
                       "Sam joined BlockParty")
        XCTAssertEqual(message("2026-10-21 09:00", going: [event("Farmers Market", "2026-10-22", "8 AM")], joined: sam),
                       "Farmers Market is tomorrow")
        let said = HelloDrop.joined(person("1", "Sam Rivera", since: nil, photo: "https://x/sam.jpg"))
        XCTAssertEqual(said.target, .person(person("1", "Sam Rivera", since: nil, photo: "https://x/sam.jpg")))
        XCTAssertEqual(said.logo, URL(string: "https://x/sam.jpg"))
        XCTAssertTrue(said.photo, "their photo, round")
        XCTAssertNil(HelloDrop.joined(sam).logo, "no photo: the words alone")
    }

    /// Only someone you could still add, who joined after the cut-off, newest first.
    func testOnlyNewcomersYouCouldAddAreNamed() {
        let since = ISO8601DateFormatter().date(from: "2026-10-20T00:00:00Z")!
        let people = [
            person("old", "Old", since: "2026-10-19T12:00:00Z"),
            person("sam", "Sam", since: "2026-10-20T10:00:00Z"),
            person("kate", "Kate", since: "2026-10-21T10:00:00.123+00:00"),
            person("friend", "Fred", since: "2026-10-21T11:00:00Z", .friends),
            person("blocked", "Bo", since: "2026-10-21T11:00:00Z", .blocked),
            person("asked", "Al", since: "2026-10-21T11:00:00Z", .sent),
            person("odd", "Odd", since: "not a date"),
            person("blank", " ", since: "2026-10-21T11:00:00Z"),
        ]
        XCTAssertEqual(ContactsMatch.newcomers(people, since: since).map(\.userId), ["kate", "sam"])
    }

    func testNewSinceYourLastOpen() {
        let new = (1...9).map { event("n\($0)", "2026-10-24", "6 PM", added: town("2026-10-21 02:00")) }
        let old = event("old", "2026-10-24", "6 PM", added: town("2026-10-19 02:00"))
        XCTAssertEqual(message("2026-10-21 09:00", lastSeen: "2026-10-20 21:00", town: new + [old]),
                       "9 new events overnight")
        XCTAssertEqual(message("2026-10-21 09:00", lastSeen: "2026-10-18 21:00", town: new + [old]),
                       "10 new events since you were last here")
    }

    /// Never the same count two days running: the next one down says it, and with none left the
    /// hello says itself alone (hello-drop 08). Your own day always says itself.
    func testACountIsNeverSaidTwoDaysRunning() {
        let today = [event("a", "2026-10-23", "6 PM"), event("b", "2026-10-23", "7 PM")]
        let weekend = today + [event("c", "2026-10-24", "6 PM")]
        // Friday: today's 2, the weekend's 3, the week's 3.
        XCTAssertEqual(message("2026-10-23 09:00", town: weekend), "2 things happening today")
        XCTAssertEqual(message("2026-10-23 09:00", town: weekend, yesterday: "2 things happening today"),
                       "3 events this weekend")
        XCTAssertNil(message("2026-10-23 09:00", town: today, yesterday: "2 things happening today"),
                     "the weekend's would be today's same two in new words")
        // Wednesday, one count left, and it was yesterday's: the hello alone.
        let week = [event("d", "2026-10-23", "6 PM")]
        XCTAssertNil(message("2026-10-21 09:00", town: week, yesterday: "1 event this week"))
        let rock = event("Rocktoberfest", "2026-10-21", "4 PM")
        XCTAssertEqual(message("2026-10-21 09:00", going: [rock], yesterday: "Rocktoberfest is today at 4"),
                       "Rocktoberfest is today at 4", "your own day isn't a count")
        // Friday: the week is the weekend, so its count would be the same events in new words.
        let friday = [event("e", "2026-10-24", "6 PM"), event("f", "2026-10-25", "6 PM"), event("g", "2026-10-25", "8 PM")]
        XCTAssertNil(message("2026-10-23 09:00", town: friday, yesterday: "3 events this weekend"))
        // Sunday: the weekend is only today, and the week only today's two: nothing new to count.
        let sunday = [event("h", "2026-10-25", "6 PM"), event("i", "2026-10-25", "8 PM")]
        XCTAssertNil(message("2026-10-25 09:00", town: sunday, yesterday: "2 things happening today"))
        XCTAssertEqual(message("2026-10-25 09:00", town: sunday + [event("j", "2026-10-28", "6 PM")],
                               yesterday: "2 things happening today"), "3 events this week")
    }

    func testTheCounts() {
        let today = [event("a", "2026-10-21", "6 PM"), event("b", "2026-10-21", "7 PM")]
        XCTAssertEqual(message("2026-10-21 09:00", town: today), "2 things happening today")
        // Wednesday, nothing today: the week to Sunday.
        let week = [event("c", "2026-10-23", "6 PM"), event("d", "2026-10-25", "6 PM"), event("e", "2026-10-27", "6 PM")]
        XCTAssertEqual(message("2026-10-21 09:00", town: week), "2 events this week")
        // Thursday: the weekend, Friday to Sunday.
        XCTAssertEqual(message("2026-10-22 09:00", town: week + [event("f", "2026-10-24", "1 PM")]),
                       "3 events this weekend")
        XCTAssertNil(message("2026-10-21 09:00"), "nothing coming says nothing")
        // A quiet Sunday: the six days after it, not next weekend.
        XCTAssertEqual(message("2026-10-25 09:00", town: [event("g", "2026-10-27", "6 PM"),
                                                          event("h", "2026-10-30", "6 PM")]),
                       "2 events this week")
        XCTAssertEqual(message("2026-10-25 09:00", town: [event("i", "2026-10-25", "8 PM", cancelled: true),
                                                          event("j", "2026-10-31", "6 PM")]),
                       "1 event this week")
    }

    /// A count opens down into exactly the Events it counts, soonest first, each with its when and where;
    /// a count of one opens that Event (hello-drop 10).
    func testACountOpensItsEvents() {
        let today = [event("b", "2026-10-21", "7 PM"), event("a", "2026-10-21", "6 PM")]
        let said = HelloDrop.message(now: town("2026-10-21 09:00"), lastSeen: nil, going: [], groups: [], town: today)
        guard case .events(let rows)? = said?.target else { return XCTFail("a count of two opens its list") }
        XCTAssertEqual(rows.map(\.id), ["a", "b"])
        XCTAssertEqual(rows.map(\.line), ["6 PM", "7 PM"])
        // Thursday's weekend: another day's row names its day.
        let weekend = HelloDrop.message(now: town("2026-10-22 09:00"), lastSeen: nil, going: [], groups: [],
                                        town: [event("c", "2026-10-24", "6 PM"), event("d", "2026-10-25", nil)])
        guard case .events(let days)? = weekend?.target else { return XCTFail("the weekend opens its list") }
        XCTAssertEqual(days.map(\.line), ["Sat 6 PM", "Sunday"])
        let one = event("j", "2026-10-31", "6 PM")
        let single = HelloDrop.message(now: town("2026-10-25 09:00"), lastSeen: nil, going: [], groups: [], town: [one])
        XCTAssertEqual(single?.text, "1 event this week")
        XCTAssertEqual(single?.target, .event(one.item), "one Event opens straight to it")
    }

    /// A final opens its game; once that has left the Town feed, its school's page (added-pill 03).
    func testAFinalOpensItsGame() {
        let score = HelloItem(what: .final(HelloItem.Final(TeamFinal.sample(won: true))!), at: Date())
        guard case .eventID(let id, let page)? = score.message(town: [])?.target else { return XCTFail("a final opens its game") }
        XCTAssertEqual(id, "debug")
        XCTAssertEqual(page?.id, "65ff8993-eb57-4c99-bdf9-94e8523ce960", "gone from the Town feed: Saint John's page")
    }

    // MARK: The pill's model (`HelloPill`, codebase-health-2 14)

    /// The reads' answers and the clock, which a test moves; a pause moves the clock too.
    @MainActor
    private final class PillFakes {
        var now: Date
        var pauses = 0
        var day = HelloPill.Day()
        var finals: [TeamFinal]? = []
        var joined: [Neighbor]? = []
        var accepted: [Neighbor]? = []
        /// What you follow (added-pill 01); nil: the read failed.
        var follows: [FollowRow]? = []
        var followsReads = 0
        /// How many times the pill built the day (`Reads.day`).
        var dayReads = 0
        var acceptedReads = 0
        var finalsSince: [Date] = []
        var joinedSince: [Date] = []
        var prepares = 0
        var ready = true
        /// While true, that read doesn't answer.
        var finalsHang = false
        var followsHang = false
        /// The pictures the pill asked the loaders for (added-pill 05), and those never in memory.
        var asked: Set<URL> = []
        var missing: Set<URL> = []
        /// Runs at each pause, with how many there have been.
        var onPause: @MainActor (Int) -> Void = { _ in }
        init(now: Date) { self.now = now }
    }

    private struct PillRig {
        let pill: HelloPill
        let inbox: HelloInbox
        let fakes: PillFakes
        let phone: UserDefaults
    }

    /// A pill with fake reads, its own phone and its own clock, on a Wednesday morning. Every read
    /// answers at once with nothing found until the test says otherwise.
    private func pillRig(_ name: String = #function) -> PillRig {
        let phone = UserDefaults(suiteName: "HelloPillTests.\(name)")!
        phone.removePersistentDomain(forName: "HelloPillTests.\(name)")
        let start = town("2026-10-21 09:00")
        let inbox = HelloInbox(keep: phone, now: start)
        let fakes = PillFakes(now: start)
        let reads = HelloPill.Reads(
            prepare: { fakes.prepares += 1 },
            ready: { fakes.ready },
            day: {
                fakes.dayReads += 1
                return fakes.day
            },
            feedIn: { !fakes.day.town.isEmpty },
            name: { "Jesse" },
            finals: {
                fakes.finalsSince.append($0)
                while fakes.finalsHang { await Task.yield() }
                return fakes.finals
            },
            joined: {
                fakes.joinedSince.append($0)
                return fakes.joined
            },
            accepted: {
                fakes.acceptedReads += 1
                return fakes.accepted
            },
            follows: {
                fakes.followsReads += 1
                while fakes.followsHang { await Task.yield() }
                return fakes.follows
            },
            load: { fakes.asked.formUnion($0.photos.map(\.url) + $0.logos + $0.faces) },
            loaded: { pictures in
                (pictures.photos.map(\.url) + pictures.logos + pictures.faces).allSatisfy { !fakes.missing.contains($0) }
            })
        let pill = HelloPill(reads: reads, inbox: inbox, phone: phone, now: { fakes.now }, pause: { wait in
            fakes.now.addTimeInterval(Double(wait.components.seconds) + Double(wait.components.attoseconds) / 1e18)
            fakes.pauses += 1
            fakes.onPause(fakes.pauses)
            await Task.yield()
        })
        return PillRig(pill: pill, inbox: inbox, fakes: fakes, phone: phone)
    }

    /// A morning with every read back: the hello, then what goes on after it, up as the view puts it once its
    /// picture is in.
    private func wholeMorning(_ rig: PillRig) async -> HelloPill.Say? {
        guard let morning = rig.pill.morning() else {
            XCTFail("no hello")
            return nil
        }
        await morning.reads.value
        let said = await rig.pill.afterHello()
        if said != nil { rig.pill.shown() }
        return said
    }

    /// What drops, up as the view puts it once its picture is in: told, and counted toward the day's 3.
    private func dropShown(_ rig: PillRig) -> HelloPill.Say? {
        let said = rig.pill.drop()
        if said != nil { rig.pill.shown() }
        return said
    }

    private func words(_ said: HelloPill.Say?) -> String? {
        if case .line(let message) = said { message.text } else { nil }
    }

    private var bingoTonight: HelloPill.Day { HelloPill.Day(town: [event("Bingo", "2026-10-21", "6 PM")]) }

    func testTheMorningSaysItsHelloOnceAndKnowsTheVeryFirstOpen() async {
        let rig = pillRig()
        let first = rig.pill.morning()
        XCTAssertEqual(first?.hello, "Welcome to BlockParty, Jesse")
        XCTAssertEqual(first?.first, true)
        XCTAssertNil(rig.pill.morning(), "a second open the same day")
        await first?.reads.value

        rig.fakes.now = town("2026-10-22 20:00")
        XCTAssertFalse(rig.pill.wentAway())
        rig.fakes.now = town("2026-10-23 09:00")
        let next = rig.pill.morning()
        XCTAssertEqual(next?.hello, "Happy Friday, Jesse")
        XCTAssertEqual(next?.first, false)
        await next?.reads.value
    }

    /// An acceptance waiting takes the line the day's count would have had (hello-drop 06).
    func testAnAcceptanceWaitingBeatsTheDaysCount() async {
        let quiet = pillRig("beats.quiet")
        quiet.fakes.day = bingoTonight
        let count = await wholeMorning(quiet)
        XCTAssertEqual(words(count), "1 thing happening today", "with nothing waiting, the count")

        let rig = pillRig("beats.waiting")
        rig.fakes.day = bingoTonight
        rig.inbox.add(.accepted(kate), at: rig.fakes.now)
        let said = await wholeMorning(rig)
        XCTAssertEqual(words(said), "Kate accepted your friend request")
        XCTAssertNil(rig.inbox.next, "told")
        XCTAssertEqual(rig.phone.string(forKey: HelloPill.lastLineKey), "Kate accepted your friend request")
    }

    /// What you follow added comes after your own day, and stays new for a day with room for it.
    func testWhatYouFollowAddedWaitsForYourOwnDay() async {
        let rig = pillRig()
        let pint = event("e", "2026-10-24", "6 PM")
        rig.fakes.day = HelloPill.Day(going: [event("Rocktoberfest", "2026-10-21", "4 PM")], town: [pint])
        rig.inbox.add(.added(HelloItem.Added(name: "Bad Habit Brewing", day: "2026-10-21", eventId: "e", title: "Pint Night",
                                             eventDate: nil, startTime: nil, count: 1, picture: nil,
                                             pictureIsPhoto: true, photo: nil)),
                      at: rig.fakes.now)

        let wednesday = await wholeMorning(rig)
        XCTAssertEqual(words(wednesday), "Rocktoberfest is today at 4")
        XCTAssertEqual(rig.pill.waiting?.id, "added:Bad Habit Brewing:2026-10-21", "still new")

        rig.pill.gone()
        rig.fakes.now = town("2026-10-22 09:00")
        rig.fakes.day = HelloPill.Day(town: [pint])
        let thursday = await wholeMorning(rig)
        XCTAssertEqual(words(thursday), "Bad Habit Brewing added an event")
        XCTAssertNil(rig.pill.waiting, "told")
    }

    /// The pill reads what you follow once a session, so an "added" line shows its own follow's picture; a failed
    /// read leaves the picture as found and tries again on the next open (added-pill 01).
    func testThePillReadsWhatYouFollowOnceASession() async {
        let rig = pillRig()
        rig.fakes.follows = nil
        rig.inbox.add(.added(HelloItem.Added(name: "ROCORI", day: "2026-10-21", eventId: "e", title: "Winter Concert",
                                             eventDate: nil, startTime: nil, count: 1, picture: nil,
                                             pictureIsPhoto: false, photo: nil)),
                      at: rig.fakes.now)
        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.followsReads, 1)
        guard case .added(let found) = rig.inbox.next?.what else { return XCTFail("still waiting") }
        XCTAssertNil(found.picture, "a failed read leaves it as found")

        rig.fakes.follows = [FollowRow(targetType: .team, targetId: "u-rocori", name: "ROCORI", kind: "team",
                                       picture: "https://x/rocori.png", pictureKind: "logo")]
        await rig.pill.readLater()
        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.followsReads, 2, "once it has them, not again")
        rig.fakes.day = HelloPill.Day(town: [event("e", "2026-10-23", "6 PM")])
        guard case .line(let said)? = rig.pill.drop() else { return XCTFail("the added line") }
        XCTAssertEqual(said.text, "ROCORI added an event")
        XCTAssertEqual(said.logo, URL(string: "https://x/rocori.png"))
        XCTAssertEqual(said.photo, false)
    }

    /// The bell's page reads what you follow on every visit through the pill's own read, on the session's account, not
    /// once a session as the pill does; a read that lands after the account changed is dropped (added-pill review).
    func testTheBellReadsWhatYouFollowThroughThePillAndAStaleReadIsDropped() async {
        let rig = pillRig()
        let rocori = FollowRow(targetType: .team, targetId: "u-rocori", name: "ROCORI", kind: "team",
                               picture: "https://x/rocori.png", pictureKind: "logo")
        rig.fakes.follows = [rocori]
        await rig.pill.readLater()
        await rig.pill.readFollows(again: true)
        XCTAssertEqual(rig.fakes.followsReads, 2, "the bell's visit reads again")

        rig.fakes.followsHang = true
        let late = Task { await rig.pill.readFollows(again: true) }
        while rig.fakes.followsReads < 3 { await Task.yield() }
        rig.inbox.forgetAccount()
        rig.fakes.followsHang = false
        await late.value
        XCTAssertNil(rig.inbox.follows, "the last account's follows aren't this one's")

        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.followsReads, 4)
        XCTAssertEqual(rig.inbox.follows, [rocori], "the new account reads its own")
    }

    /// The pill says an "added" item as the Town feed has its Events now (added-pill 02): all 6 there say 6 and open
    /// down into 6; 2 left say 2 and list 2; none left isn't said, is told and spends none of the day's 3, so the next
    /// one comes down; while the feed isn't in, it waits.
    func testThePillSaysAnAddedItemAsTheFeedHasItsEvents() {
        let six = rocoriSix
        func rig(_ name: String, on cards: [FeedCardItem]) -> PillRig {
            let made = pillRig(name)
            made.inbox.add(.added(HelloItem.Added.found(six, now: made.fakes.now)[0]), at: made.fakes.now)
            made.fakes.day = HelloPill.Day(town: feed(cards))
            return made
        }
        let all = rig("added.all", on: six)
        guard case .line(let said)? = all.pill.drop(), case .events(let rows) = said.target else {
            return XCTFail("6 open the pill down")
        }
        XCTAssertEqual(said.text, "ROCORI added 6 events")
        XCTAssertEqual(rows.map(\.id), ["g4", "g2", "g6", "g3", "g5", "g1"])

        let two = rig("added.two", on: [six[1], six[3]])
        guard case .line(let left)? = two.pill.drop(), case .events(let still) = left.target else {
            return XCTFail("2 open the pill down")
        }
        XCTAssertEqual(left.text, "ROCORI added 2 events")
        XCTAssertEqual(still.map(\.id), ["g4", "g2"])

        let none = rig("added.none", on: [card("z", followed: nil, found: "2026-10-21 08:00")])
        XCTAssertNil(none.pill.drop(), "none left: not said")
        XCTAssertNil(none.inbox.next, "told")
        XCTAssertTrue(none.inbox.mayDrop(now: none.fakes.now), "no pill spent")

        let pint = card("pint", followed: "Bad Habit Brewing", found: "2026-10-21 08:00")
        let next = rig("added.next", on: [pint])
        next.inbox.add(.added(HelloItem.Added.found([pint], now: next.fakes.now)[0]), at: next.fakes.now)
        XCTAssertEqual(words(dropShown(next)), "Bad Habit Brewing added an event", "the next one comes down")
        XCTAssertNil(next.inbox.next)

        let early = rig("added.early", on: [])
        XCTAssertNil(early.pill.drop())
        XCTAssertEqual(early.inbox.next?.id, "added:ROCORI:2026-10-21", "the feed isn't in yet: it waits")
    }

    // MARK: The picture comes down with the pill (added-pill 05)

    /// An Event today with its own photo, "https://x/<id>.jpg".
    private func photographed(_ id: String, _ time: String) -> DailyEvent {
        YouCalendar.event(from: FeedCardItem(UpcomingEvent(id: id, title: id, eventDate: "2026-10-21", startTime: time,
                                                           location: nil, goingCount: 1, createdAt: "",
                                                           imageUrl: "https://x/\(id).jpg")))!
    }

    /// What the pill will say asks for its pictures before it drops: an "added" item as the Town feed lands with it, a
    /// final as its read comes back, and the day's count for every row of its list, so nothing pops in once it's down.
    func testFoundItemsAndTheDaysLineAskForTheirPictures() async {
        let rig = pillRig()
        let old = card("old", followed: nil, found: "2026-10-01 06:00")
        let away = hosted("away", followed: "ROCORI", host: "Albany High School", picture: albanyHigh, game: awayGame())
        rig.pill.look(at: [old])
        rig.fakes.day = HelloPill.Day(town: feed([old, away]))
        rig.pill.look(at: [old, away])
        XCTAssertEqual(rig.inbox.next?.id, "added:ROCORI:2026-10-21")
        XCTAssertEqual(rig.fakes.asked, [URL(string: "https://x/rocori.png")!], "ROCORI's logo, as it's found")

        rig.fakes.finals = [final([33, 23], mine: 0)]
        await rig.pill.readLater()
        XCTAssertTrue(rig.fakes.asked.contains(URL(string: "https://x/sju.png")!), "a final's logo, as its read lands")

        let morning = pillRig("asks.count")
        morning.fakes.day = HelloPill.Day(town: [photographed("a", "1 PM"), photographed("b", "2 PM"),
                                                 photographed("c", "3 PM"), photographed("d", "4 PM")])
        let said = await wholeMorning(morning)
        XCTAssertEqual(words(said), "4 things happening today")
        XCTAssertEqual(morning.fakes.asked, Set(["a", "b", "c", "d"].map { URL(string: "https://x/\($0).jpg")! }),
                       "every row of its list, as the line is decided")
    }

    /// Before a line shows, its picture is in memory, waited for 0.5 s at most: one there shows at once, one landing
    /// while it waits shows as it lands, one that never lands shows after 0.5 s. A count waits only for the three
    /// photos on the closed pill.
    func testALineWaitsForItsPictureHalfASecondAtMost() async {
        let rig = pillRig()
        let fakes = rig.fakes
        let face = URL(string: "https://x/sam.jpg")!
        rig.inbox.add(.joined(sam), at: fakes.now)
        guard let said = rig.pill.drop() else { return XCTFail("Sam joined") }
        XCTAssertTrue(fakes.asked.contains(face), "asked for as the line is decided")

        var started = fakes.now
        await rig.pill.waitForPicture(said)
        XCTAssertEqual(fakes.now, started, "in memory: at once")

        fakes.missing = [face]
        started = fakes.now
        await rig.pill.waitForPicture(said)
        XCTAssertEqual(fakes.now.timeIntervalSince(started), 0.5, accuracy: 0.001, "never lands: the line after 0.5 s")

        let before = fakes.pauses
        fakes.onPause = { if $0 == before + 3 { fakes.missing = [] } }
        fakes.missing = [face]
        started = fakes.now
        await rig.pill.waitForPicture(said)
        XCTAssertEqual(fakes.now.timeIntervalSince(started), 0.15, accuracy: 0.001, "the line as it lands")

        let count = pillRig("wait.count")
        count.fakes.day = HelloPill.Day(town: [photographed("a", "1 PM"), photographed("b", "2 PM"),
                                               photographed("c", "3 PM"), photographed("d", "4 PM")])
        guard let four = await wholeMorning(count) else { return XCTFail("the day's count") }
        count.fakes.missing = [URL(string: "https://x/d.jpg")!]
        started = count.fakes.now
        await count.pill.waitForPicture(four)
        XCTAssertEqual(count.fakes.now, started, "the fourth row's photo isn't on the closed pill")
        count.fakes.missing = [URL(string: "https://x/c.jpg")!]
        await count.pill.waitForPicture(four)
        XCTAssertEqual(count.fakes.now.timeIntervalSince(started), 0.5, accuracy: 0.001, "the third is")
    }

    /// A later open before the Town feed is in: the "added" item isn't waiting yet; once the feed lands it is, so the
    /// view drops it then, the day's 3 an hour apart as ever.
    func testAnAddedItemDropsOnceTheTownFeedLands() {
        let rig = pillRig()
        rig.inbox.add(.added(HelloItem.Added.found(rocoriSix, now: rig.fakes.now)[0]), at: rig.fakes.now)
        rig.inbox.dropped(now: rig.fakes.now.addingTimeInterval(-1800))
        XCTAssertNil(rig.pill.waiting, "the feed isn't in: nothing to drop yet")
        XCTAssertNil(rig.pill.drop())

        rig.fakes.day = HelloPill.Day(town: feed(rocoriSix))
        XCTAssertEqual(rig.pill.waiting?.id, "added:ROCORI:2026-10-21", "the feed landed: the view drops it")
        XCTAssertNil(rig.pill.drop(), "the last pill was half an hour ago")
        rig.fakes.now.addTimeInterval(1800)
        XCTAssertEqual(words(rig.pill.drop()), "ROCORI added 6 events")
    }

    /// A swipe while a line waits for its picture loses nothing (added-pill review): the item is told, and a drop
    /// counted toward the day's 3, only once its line shows; sent away first, it comes again.
    func testAnItemIsToldAndCountedOnlyOnceItsLineShows() async {
        let rig = pillRig()
        rig.inbox.add(.accepted(kate), at: rig.fakes.now)
        XCTAssertNotNil(rig.pill.drop())
        XCTAssertEqual(rig.inbox.next?.id, "accepted:kate", "waiting for its picture: not told yet")
        XCTAssertTrue(rig.inbox.mayDrop(now: rig.fakes.now), "nor counted")
        rig.pill.gone()
        XCTAssertEqual(words(rig.pill.drop()), "Kate accepted your friend request", "sent away first: it comes again")
        rig.pill.shown()
        XCTAssertNil(rig.inbox.next, "told once it shows")
        XCTAssertFalse(rig.inbox.mayDrop(now: rig.fakes.now), "and counted")

        let morning = pillRig("shown.morning")
        morning.inbox.add(.accepted(kate), at: morning.fakes.now)
        guard let hello = morning.pill.morning() else { return XCTFail("no hello") }
        await hello.reads.value
        let said = await morning.pill.afterHello()
        XCTAssertEqual(words(said), "Kate accepted your friend request")
        morning.pill.gone()
        XCTAssertEqual(morning.inbox.next?.id, "accepted:kate", "the hello swiped away during the wait: still new")
    }

    /// The view asks `waiting` on every body pass: it looks only whether the Town feed is in, never building the day
    /// (added-pill review).
    func testWaitingDoesNotBuildTheDay() {
        let rig = pillRig()
        rig.inbox.add(.added(HelloItem.Added.found(rocoriSix, now: rig.fakes.now)[0]), at: rig.fakes.now)
        rig.fakes.day = HelloPill.Day(town: feed(rocoriSix))
        let built = rig.fakes.dayReads
        XCTAssertEqual(rig.pill.waiting?.id, "added:ROCORI:2026-10-21")
        XCTAssertEqual(rig.fakes.dayReads, built, "the day wasn't built")
    }

    /// Left the app with an item on the pill: still new, for the bell's dot and the next pill.
    func testAPillGoneBeforeItWasReadStaysNew() {
        let rig = pillRig()
        rig.inbox.add(.accepted(kate), at: rig.fakes.now)
        XCTAssertEqual(words(dropShown(rig)), "Kate accepted your friend request")
        XCTAssertNil(rig.inbox.next, "told as it came up")

        XCTAssertTrue(rig.pill.wentAway(), "the view sends it away")
        XCTAssertEqual(rig.inbox.next?.id, "accepted:kate")
        XCTAssertEqual(rig.phone.double(forKey: HelloDrop.lastSeenKey), rig.fakes.now.timeIntervalSince1970)
    }

    /// One that went back up was read: leaving after it un-tells nothing.
    func testAPillThatWentBackUpStaysTold() {
        let rig = pillRig()
        rig.inbox.add(.accepted(kate), at: rig.fakes.now)
        _ = dropShown(rig)
        rig.pill.gone()
        XCTAssertFalse(rig.pill.wentAway())
        XCTAssertNil(rig.inbox.next)
    }

    /// The hello and a plain day's line aren't items: they stay up when you leave.
    func testLeavingDuringAPlainLineUnTellsNothing() async {
        let rig = pillRig()
        rig.fakes.day = bingoTonight
        let said = await wholeMorning(rig)
        XCTAssertEqual(words(said), "1 thing happening today")
        XCTAssertFalse(rig.pill.wentAway())
    }

    /// A swipe during the hello cancels the wait: nothing is told and the day's words stay.
    func testASwipeDuringTheHelloWritesNothing() async {
        let rig = pillRig()
        rig.phone.set("3 events this week", forKey: HelloPill.lastLineKey)
        rig.inbox.add(.accepted(kate), at: rig.fakes.now)
        let morning = rig.pill.morning()
        let after = Task { await rig.pill.afterHello() }
        after.cancel()
        let said = await after.value
        await morning?.reads.value
        XCTAssertNil(said)
        XCTAssertEqual(rig.inbox.next?.id, "accepted:kate")
        XCTAssertEqual(rig.phone.string(forKey: HelloPill.lastLineKey), "3 events this week")
        XCTAssertFalse(rig.pill.wentAway(), "nothing was put on the pill")
    }

    /// A read that never answers holds the line 1 s at most, then it says what it can.
    func testAReadThatNeverAnswersStillLetsTheLineCome() async {
        let rig = pillRig()
        rig.fakes.day = bingoTonight
        rig.fakes.finalsHang = true
        let morning = rig.pill.morning()
        let started = rig.fakes.now
        let said = await rig.pill.afterHello()
        XCTAssertEqual(words(said), "1 thing happening today")
        XCTAssertEqual(rig.fakes.pauses, 10)
        XCTAssertEqual(rig.fakes.now.timeIntervalSince(started), 1, accuracy: 0.001)
        rig.fakes.finalsHang = false
        await morning?.reads.value
    }

    /// A final found while the hello holds makes this pill, with no wait once the reads are back.
    func testAFinalLandingDuringTheHoldMakesThisPill() async {
        let rig = pillRig()
        rig.fakes.day = bingoTonight
        rig.fakes.finals = [final([33, 23], mine: 0)]
        let said = await wholeMorning(rig)
        XCTAssertEqual(words(said), "Saint John's beat Gustavus 33–23")
        XCTAssertEqual(rig.fakes.pauses, 0)
    }

    /// One landing in the 1 s after the hold makes it too: what goes on is decided after the wait.
    func testAFinalLandingDuringTheWaitMakesThisPill() async {
        let rig = pillRig()
        let fakes = rig.fakes
        fakes.day = bingoTonight
        fakes.finals = [final([33, 23], mine: 0)]
        fakes.finalsHang = true
        fakes.onPause = { if $0 == 2 { fakes.finalsHang = false } }
        let morning = rig.pill.morning()
        // Once the read has begun, only this test's pauses decide when it lands.
        while fakes.finalsSince.isEmpty { await Task.yield() }
        let said = await rig.pill.afterHello()
        XCTAssertEqual(words(said), "Saint John's beat Gustavus 33–23")
        await morning?.reads.value
    }

    /// A cold open: the line waits for the Going and the Town feed, which `prepare` asks for.
    func testTheLineWaitsForTheFeedToComeIn() async {
        let rig = pillRig()
        let fakes = rig.fakes
        let bingo = bingoTonight
        fakes.ready = false
        fakes.onPause = {
            if $0 == 3 {
                fakes.ready = true
                fakes.day = bingo
            }
        }
        let morning = rig.pill.morning()
        await morning?.reads.value
        let said = await rig.pill.afterHello()
        XCTAssertEqual(words(said), "1 thing happening today")
        XCTAssertEqual(fakes.pauses, 3)
        XCTAssertEqual(fakes.prepares, 1)
    }

    /// A failed accepted read (before the saved login is in) tries again at once; one that came
    /// back waits 30 s.
    func testAFailedAcceptedReadTriesAgainAtOnce() async {
        let rig = pillRig()
        rig.fakes.accepted = nil
        await rig.pill.readLater()
        rig.fakes.accepted = []
        await rig.pill.readLater()
        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.acceptedReads, 2)
        rig.fakes.now.addTimeInterval(31)
        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.acceptedReads, 3)
    }

    /// A failed finals read doesn't step past a final; one that came back moves the cut-off to an
    /// hour before it began (`HelloSchedule`).
    func testAFailedFinalsReadDoesNotMoveTheCutOff() async {
        let rig = pillRig()
        let start = rig.fakes.now
        rig.fakes.finals = nil
        await rig.pill.readLater()
        rig.fakes.now.addTimeInterval(60)
        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.finalsSince, [start.addingTimeInterval(-36 * 3600),
                                               start.addingTimeInterval(60 - 36 * 3600)], "still 36 hours back")

        rig.fakes.finals = []
        await rig.pill.readLater()
        let read = rig.fakes.now
        rig.fakes.now.addTimeInterval(60)
        await rig.pill.readLater()
        XCTAssertEqual(rig.fakes.finalsSince.last, read.addingTimeInterval(-3600))
    }

    /// The first contacts check that works sets the cut-off, so nobody already here is new; one
    /// that can't check leaves it for later. A week back at most.
    func testTheFirstContactsCheckSetsTheCutOff() async {
        let rig = pillRig()
        rig.fakes.joined = nil
        _ = await wholeMorning(rig)
        XCTAssertEqual(rig.phone.double(forKey: HelloPill.joinedSinceKey), 0, "Contacts not allowed yet")

        rig.fakes.joined = []
        rig.fakes.now = town("2026-10-22 09:00")
        _ = await wholeMorning(rig)
        XCTAssertEqual(rig.fakes.joinedSince.last, town("2026-10-22 09:00"), "nobody already here is new")

        rig.fakes.now = town("2026-10-23 09:00")
        _ = await wholeMorning(rig)
        XCTAssertEqual(rig.fakes.joinedSince.last, town("2026-10-22 09:00"), "since the first check")

        rig.fakes.now = town("2026-10-24 09:00")
        _ = await wholeMorning(rig)
        XCTAssertEqual(rig.fakes.joinedSince.last, town("2026-10-22 09:00"), "only the first check sets it")

        rig.fakes.joined = [sam]
        rig.fakes.now = town("2026-11-20 09:00")
        let said = await wholeMorning(rig)
        XCTAssertEqual(rig.fakes.joinedSince.last, town("2026-11-13 09:00"), "a week back at most")
        XCTAssertEqual(words(said), "Sam joined BlockParty")
    }

    /// A count isn't said two days running: the next one down stands in. A day with no line clears
    /// that memory (hello-drop 08).
    func testACountIsNotSaidTwoDaysRunning() async {
        let rig = pillRig()
        rig.fakes.day = HelloPill.Day(town: [event("a", "2026-10-21", "7 PM"), event("b", "2026-10-22", "7 PM"),
                                             event("c", "2026-10-23", "7 PM")])
        let wednesday = await wholeMorning(rig)
        XCTAssertEqual(words(wednesday), "1 thing happening today")

        rig.fakes.now = town("2026-10-22 09:00")
        let thursday = await wholeMorning(rig)
        XCTAssertEqual(words(thursday), "1 event this weekend", "not yesterday's words again")

        rig.fakes.day = HelloPill.Day()
        rig.fakes.now = town("2026-10-23 09:00")
        let friday = await wholeMorning(rig)
        XCTAssertNil(friday, "nothing to say: the pill goes back up")
        XCTAssertEqual(rig.phone.string(forKey: HelloPill.lastLineKey), "")
    }

    /// Straight down, an hour apart; what you made with a tap doesn't wait and doesn't count.
    func testDropKeepsThePillsLimitsAndWhatYouMadeDoesNotWait() {
        let rig = pillRig()
        rig.inbox.add(.accepted(kate), at: rig.fakes.now)
        XCTAssertNotNil(dropShown(rig))
        rig.pill.gone()

        rig.fakes.now.addTimeInterval(600)
        rig.inbox.add(.joined(sam), at: rig.fakes.now)
        XCTAssertNil(dropShown(rig), "ten minutes on")
        XCTAssertEqual(rig.pill.waiting?.id, "joined:sam", "kept for later")

        rig.inbox.add(.posted(.init(eventId: "e1", title: "Porch concert", photo: nil, live: false,
                                    eventDate: "2026-11-30", startTime: "19:00", location: "")), at: rig.fakes.now)
        XCTAssertEqual(words(dropShown(rig)), NewEventCopy.waiting, "yours, at once")
        rig.pill.gone()

        rig.fakes.now.addTimeInterval(3000)
        XCTAssertEqual(words(dropShown(rig)), "Sam joined BlockParty", "an hour after the last that counted")
        rig.pill.gone()

        rig.fakes.now.addTimeInterval(3600)
        rig.inbox.add(.accepted(sam), at: rig.fakes.now)
        XCTAssertEqual(words(dropShown(rig)), "Sam accepted your friend request", "the day's third")
        rig.pill.gone()

        rig.fakes.now.addTimeInterval(3600)
        rig.inbox.add(.joined(kate), at: rig.fakes.now)
        XCTAssertNil(dropShown(rig), "3 a day")
        XCTAssertEqual(rig.pill.waiting?.id, "joined:kate", "kept for tomorrow")
    }
}
