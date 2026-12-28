//
//  NewEventTests.swift
//  BlockPartyTests — New post, from the Town bar's + (BP app references/post-screen, town-feed 29), and
//  its Event chip, town-plus's New event (references/town-plus): what Post and Share send, how the
//  instant check's answer reads, and how the pill says it.
//

import XCTest
@testable import BlockParty

@MainActor
final class NewEventTests: XCTestCase {
    /// "2026-11-01 15:00" in St. Joseph.
    private func town(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Town.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    func testItStartsTonightAtSevenOrTomorrowOnceThatsPast() {
        XCTAssertEqual(NewEventDraft.defaultWhen(now: town("2026-11-01 15:00")), town("2026-11-01 19:00"))
        XCTAssertEqual(NewEventDraft.defaultWhen(now: town("2026-11-01 19:30")), town("2026-11-02 19:00"))
    }

    func testTheTimeGoesOutOnTheTownsTwentyFourHourClock() {
        XCTAssertEqual(NewEventDraft.clock(town("2026-11-01 19:00")), "19:00")
        XCTAssertEqual(NewEventDraft.clock(town("2026-11-07 09:05")), "09:05")
    }

    func testShareSendsTheTrimmedNameAndPlaceOnTheTownsDay() {
        var draft = NewEventDraft(now: town("2026-11-01 15:00"))
        draft.name = "  Porch concert \n"
        draft.place = " Millstream Park "
        draft.when = town("2026-11-07 23:30")
        let input = draft.input(id: "abc", imageURL: "https://example.com/p.jpg")
        XCTAssertEqual(input.id, "abc")
        XCTAssertEqual(input.title, "Porch concert")
        XCTAssertEqual(input.location, "Millstream Park")
        XCTAssertEqual(input.eventDate, "2026-11-07")
        XCTAssertEqual(input.startTime, "23:30")
        XCTAssertEqual(input.imageUrl, "https://example.com/p.jpg")
        XCTAssertEqual(input.category, EventCategory.other.rawValue)
    }

    // MARK: New event's page (BP app backlog 93)

    func testAnEventIsPublicWithNoEndUntilPicked() {
        var draft = NewEventDraft(now: town("2026-12-20 15:00"))
        draft.name = "Holiday Lights Walk"
        draft.place = "Millstream Park"
        let input = draft.input(id: "e1", imageURL: nil)
        XCTAssertFalse(input.friendsOnly)
        XCTAssertNil(input.endAt)
        draft.friendsOnly = true
        XCTAssertTrue(draft.input(id: "e1", imageURL: nil).friendsOnly, "Friends goes out")
    }

    func testEndTimeStartsTwoHoursAfterTheStart() {
        var draft = NewEventDraft(now: town("2026-12-20 15:00"))
        draft.when = town("2026-12-26 18:00")
        draft.ends = true
        XCTAssertEqual(draft.endsAt, town("2026-12-26 20:00"))
        XCTAssertEqual(draft.input(id: "e1", imageURL: nil).endAt, "2026-12-27T02:00:00Z", "the Town's 8 PM, as UTC")
        draft.ends = false
        XCTAssertNil(draft.endsAt, "switched off, no end")
    }

    func testAnEndBeforeTheStartIsTheNextDay() {
        var draft = NewEventDraft(now: town("2026-12-20 15:00"))
        draft.when = town("2026-12-26 22:00")
        draft.ends = true
        draft.end = town("2026-12-20 01:00")
        XCTAssertEqual(draft.endsAt, town("2026-12-27 01:00"), "only the end's clock counts")
    }

    func testAboutAloneAsksBeforeItsThrownAway() {
        let model = NewEventModel()
        XCTAssertFalse(model.edited)
        model.draft.about = "Bring a sled"
        XCTAssertTrue(model.edited)
    }

    func testPostingAsYourPlaceTakesFriendsOffItsEvent() {
        let model = NewPostModel()
        model.eventModel.draft.friendsOnly = true
        model.asPlace = PostingAs(kind: .place, id: "own-cafe", name: "Own Cafe")
        XCTAssertFalse(model.eventModel.draft.friendsOnly)
    }

    func testTheAtButtonTypesAnAtTheNameRowReads() {
        let (empty, at) = AtTyping.insertAt("", cursor: "".endIndex)
        XCTAssertEqual(empty, "@")
        XCTAssertNotNil(AtTyping.typed(empty, cursor: at), "the row comes up")
        let words = "Sledding with"
        let (spaced, after) = AtTyping.insertAt(words, cursor: words.endIndex)
        XCTAssertEqual(spaced, "Sledding with @", "a space so it doesn't touch the word")
        XCTAssertEqual(after, spaced.endIndex)
        let mid = "Hi  there"
        let (inMiddle, cursor) = AtTyping.insertAt(mid, cursor: mid.index(mid.startIndex, offsetBy: 3))
        XCTAssertEqual(inMiddle, "Hi @ there")
        XCTAssertEqual(inMiddle[..<cursor], "Hi @")
    }

    // MARK: Several places (BP app town-feed 54)

    func testOnePlaceSendsNoMorePlaces() {
        var draft = NewEventDraft()
        draft.place = "Millstream Park"
        XCTAssertEqual(draft.input(id: "abc", imageURL: nil).morePlaces, [])
    }

    func testMorePlacesGoOutTrimmedInOrderEachOnceAndNeverTheFirstAgain() {
        var draft = NewEventDraft()
        draft.place = "Milk & Honey Ciders"
        draft.morePlaces = [" Bad Habit Brewing ", "milk & honey ciders", "", "The Middy", "BAD HABIT BREWING"]
        let input = draft.input(id: "abc", imageURL: nil)
        XCTAssertEqual(input.location, "Milk & Honey Ciders")
        XCTAssertEqual(input.morePlaces, ["Bad Habit Brewing", "The Middy"])
    }

    func testAtMostFivePlacesInAll() {
        let more = NewEventDraft.extra(after: "A", ["B", "C", "D", "E", "F"])
        XCTAssertEqual(more, ["B", "C", "D", "E"])
    }

    func testThePlusShowsOnceAPlaceIsPickedAndHidesAtFive() {
        var draft = NewPostDraft()
        XCTAssertFalse(draft.canAddPlace)
        draft.place = "A"
        XCTAssertTrue(draft.canAddPlace)
        for name in ["B", "b", "C", "D", "E", "F"] { draft.addPlace(name) }
        XCTAssertEqual(draft.morePlaces, ["B", "C", "D", "E"])
        XCTAssertFalse(draft.canAddPlace)
    }

    func testANewFirstPlaceThatWasAnotherTakesItsRowAway() {
        var draft = NewPostDraft()
        draft.place = "A"
        draft.addPlace("B")
        draft.addPlace("C")
        draft.place = " B"
        XCTAssertEqual(draft.morePlaces, ["C"])
        XCTAssertEqual(draft.shownMorePlaces, ["C"])
    }

    func testNoOtherPlaceShowsWithoutAFirstAndTheyComeBackWithOne() {
        var draft = NewPostDraft()
        draft.place = "A"
        draft.addPlace("B")
        draft.addPlace("C")
        draft.place = ""
        XCTAssertEqual(draft.shownMorePlaces, [])
        XCTAssertEqual(draft.morePlaces, ["B", "C"])
        draft.place = "D"
        XCTAssertEqual(draft.shownMorePlaces, ["B", "C"])
    }

    // MARK: Filter (BP app town-feed 52)

    func testFilterSendsNothingUntilSomethingIsPicked() {
        let input = NewEventDraft().input(id: "abc", imageURL: nil)
        XCTAssertNil(input.forGender)
        XCTAssertNil(input.ages)
    }

    func testFilterSendsTheGenderAsOnboardingSavesItAndTheAgeAsTheCardSaysIt() {
        var draft = NewEventDraft()
        draft.gender = .female
        draft.ages = EventAges(youngest: 18, oldest: EventAges.top)
        let input = draft.input(id: "abc", imageURL: nil)
        XCTAssertEqual(input.forGender, "female")
        XCTAssertEqual(input.ages, "18+")
    }

    func testAnAgeRangeReadsInTheCardsShapes() {
        XCTAssertNil(EventAges().words, "all ages says nothing")
        XCTAssertEqual(EventAges(youngest: 21, oldest: EventAges.top).words, "21+")
        XCTAssertEqual(EventAges(youngest: 0, oldest: 12).words, "Ages 12 and under")
        XCTAssertEqual(EventAges(youngest: 6, oldest: 14).words, "Ages 6–14")
    }

    func testAnEndNeverPassesTheOtherOrTheSlidersEnds() {
        var ages = EventAges(youngest: 10, oldest: 20)
        ages.move(.youngest, to: 30)
        XCTAssertEqual(ages.youngest, 19)
        ages.move(.oldest, to: 5)
        XCTAssertEqual(ages.oldest, 20)
        ages.move(.youngest, to: -4)
        XCTAssertEqual(ages.youngest, 0)
        ages.move(.oldest, to: 200)
        XCTAssertEqual(ages.oldest, EventAges.top)
    }

    func testAFingerTakesTheEndItIsPastElseTheNearer() {
        let ages = EventAges(youngest: 10, oldest: 30)
        XCTAssertEqual(ages.end(nearest: 4), .youngest)
        XCTAssertEqual(ages.end(nearest: 50), .oldest)
        XCTAssertEqual(ages.end(nearest: 14), .youngest)
        XCTAssertEqual(ages.end(nearest: 26), .oldest)
    }

    func testAPairPushedToAnEndGoesTheWayTheFingerMoves() {
        // Youngest dragged up to 74 sits on Oldest at 75: a finger on the pair must be able to pull it back down.
        let top = EventAges(youngest: EventAges.top - 1, oldest: EventAges.top)
        XCTAssertTrue(top.onBoth(EventAges.top, reach: 3))
        XCTAssertEqual(top.end(movingUp: false), .youngest)
        var ages = top
        ages.move(top.end(movingUp: false), to: 60)
        XCTAssertEqual(ages.words, "60+")
        // And the same at the left end.
        let bottom = EventAges(youngest: 0, oldest: 1)
        XCTAssertTrue(bottom.onBoth(0, reach: 3))
        XCTAssertEqual(bottom.end(movingUp: true), .oldest)
        XCTAssertFalse(EventAges(youngest: 10, oldest: 30).onBoth(12, reach: 3), "apart, the nearer one")
    }

    func testTheFilterRowSumsUpThePicks() {
        XCTAssertNil(NewEventFilterCopy.summary(gender: nil, ages: EventAges()))
        XCTAssertEqual(NewEventFilterCopy.summary(gender: .female, ages: EventAges()), "Women")
        XCTAssertEqual(NewEventFilterCopy.summary(gender: .male, ages: EventAges(youngest: 21, oldest: EventAges.top)), "Men · 21+")
        XCTAssertEqual(NewEventFilterCopy.summary(gender: nil, ages: EventAges(youngest: 6, oldest: 14)), "Ages 6–14")
    }

    func testANameAndAPlaceAreBothNeeded() {
        var draft = NewEventDraft()
        XCTAssertFalse(draft.ready)
        draft.name = "Porch concert"
        XCTAssertFalse(draft.ready, "no place")
        draft.place = "   "
        XCTAssertFalse(draft.ready, "a blank place")
        draft.place = "Millstream Park"
        XCTAssertTrue(draft.ready)
    }

    func testLongWordsAreCut() {
        var draft = NewEventDraft()
        draft.name = String(repeating: "a", count: 300)
        draft.place = String(repeating: "b", count: 300)
        XCTAssertEqual(draft.title.count, NewEventDraft.nameLimit)
        XCTAssertEqual(draft.location.count, NewEventDraft.placeLimit)
    }

    func testPlaceListsParksAndPlacesToEatOrDrinkFirst() {
        let items = [
            SearchItem(id: "1", kind: .business, name: "Autobody 2000", keywords: ["car repair"]),
            SearchItem(id: "2", kind: .business, name: "Bad Habit Brewing", keywords: ["brewery"]),
            SearchItem(id: "3", kind: .park, name: "Millstream Park"),
            SearchItem(id: "4", kind: .restaurant, name: "Bello Cucina", keywords: ["italian restaurant"]),
            SearchItem(id: "5", kind: .business, name: "Barber Bros", keywords: ["barber shop"]),
            SearchItem(id: "6", kind: .coffee, name: "The Local Blend", keywords: ["coffee shop"]),
            SearchItem(id: "7", kind: .event, name: "Rocktoberfest"),
            SearchItem(id: "8", kind: .business, name: "Sal's", keywords: ["bar and grill"]),
        ]
        XCTAssertEqual(NewEventPlaces.ordered(items).map(\.name),
                       ["Bad Habit Brewing", "Bello Cucina", "Millstream Park", "Sal's", "The Local Blend",
                        "Autobody 2000", "Barber Bros"])
    }

    func testTheChecksAnswerReads() {
        XCTAssertEqual(CommunityAPI.check(ok: true, reason: ""), .live)
        XCTAssertEqual(CommunityAPI.check(ok: false, reason: "This reads like an ad."), .declined("This reads like an ad."))
        guard case .declined(let words) = CommunityAPI.check(ok: false, reason: "  ") else { return XCTFail("a no") }
        XCTAssertFalse(words.isEmpty, "a no without words still says something")
    }

    func testThePillSaysItAtOnceAndTheBellKeepsIt() {
        let photo = URL(string: "https://example.com/p.jpg")
        let live = HelloItem(what: .posted(.init(eventId: "e1", title: "Porch concert", photo: photo, live: true,
                                                 eventDate: "2026-11-30", startTime: "19:00", location: "Bad Habit Brewing")), at: Date())
        XCTAssertTrue(live.yours, "a tap's answer, outside the 3 a day")
        XCTAssertEqual(live.rank, 0)
        XCTAssertEqual(live.id, "posted:e1")
        XCTAssertEqual(live.message(town: [])?.text, "Your event is live")
        // Its page opens from the pill even while it's more than two weeks out and not on Town yet.
        guard case .event(let card)? = live.message(town: [])?.target else { return XCTFail("the pill opens its Event") }
        XCTAssertEqual(card.id, "e1")
        XCTAssertEqual(card.title, "Porch concert")
        XCTAssertEqual(card.eventDate, "2026-11-30")
        XCTAssertEqual(live.message(town: [])?.logo, photo)
        XCTAssertEqual(live.row(town: []).words, "shared Porch concert.")

        let waiting = HelloItem(what: .posted(.init(eventId: "e2", title: "Porch concert", photo: nil, live: false,
                                                    eventDate: "2026-11-30", startTime: "19:00", location: "Bad Habit Brewing")), at: Date())
        XCTAssertEqual(waiting.message(town: [])?.text, "Shared. It goes up once it's checked.")
        XCTAssertEqual(waiting.message(town: [])?.target, .town)
        XCTAssertEqual(waiting.row(town: []).words, "shared Porch concert. It goes up once it's checked.")
        XCTAssertEqual(waiting.row(town: []).picture, .clock, "waiting: the clock (BP app break-it 03)")
    }

    func testARetryCountsWhatAlreadyLandedAsSent() {
        XCTAssertTrue(SupabaseError(message: "duplicate key value violates unique constraint \"club_events_pkey\"", status: 409).alreadyThere)
        XCTAssertTrue(SupabaseError(message: "The resource already exists", status: 400).alreadyThere)
        XCTAssertFalse(SupabaseError(message: "new row violates row-level security policy", status: 403).alreadyThere)
        XCTAssertFalse(SupabaseError(message: "The server couldn't complete this request.", status: 0).alreadyThere)
    }

    func testAnotherAccountForgetsWhatThisOneShared() {
        let keep = UserDefaults(suiteName: "NewEventTests")!
        keep.removePersistentDomain(forName: "NewEventTests")
        let inbox = HelloInbox(keep: keep)
        inbox.add(.posted(.init(eventId: "e1", title: "Porch concert", photo: nil, live: true,
                                eventDate: "2026-11-30", startTime: "19:00", location: "Bad Habit Brewing")))
        XCTAssertEqual(inbox.next?.id, "posted:e1")
        inbox.forgetAccount()
        XCTAssertNil(inbox.next)
    }

    /// Your own Event's door (inside-cards 29): the card read for it, the feed's first, and a failed read keeps
    /// the one New post made.
    func testYourEventOpensTheCardReadForIt() async {
        let keep = UserDefaults(suiteName: "NewEventTests")!
        keep.removePersistentDomain(forName: "NewEventTests")
        let inbox = HelloInbox(keep: keep)
        let posted = HelloItem.Posted(eventId: "e1", title: "Porch concert", photo: nil, live: true,
                                      eventDate: "2026-11-30", startTime: "19:00", location: "Bad Habit Brewing")
        inbox.add(.posted(posted))
        inbox.add(.posted(.init(eventId: "e2", title: "Waiting", photo: nil, live: false,
                                eventDate: "2026-11-30", startTime: "19:00", location: "")))

        var asked: [String] = []
        await inbox.freshen(status: { _ in nil }, read: { asked.append($0); return nil })
        XCTAssertEqual(asked, ["e1"], "only a live one is read")
        XCTAssertFalse(inbox.card("e1", feed: [], or: posted.card).isLiked, "a failed read keeps New post's card")
        XCTAssertEqual(inbox.card("e1", feed: [], or: posted.card).title, "Porch concert")

        var read = posted.card
        read.isLiked = true
        read.likeCount = 3
        await inbox.freshen(status: { _ in nil }, read: { _ in read })
        XCTAssertTrue(inbox.card("e1", feed: [], or: posted.card).isLiked)
        XCTAssertEqual(inbox.card("e1", feed: [], or: posted.card).likeCount, 3)
        await inbox.freshen(status: { _ in nil }, read: { _ in nil })
        XCTAssertEqual(inbox.card("e1", feed: [], or: posted.card).likeCount, 3, "a later failed read keeps the last")

        var feed = posted.card
        feed.likeCount = 5
        XCTAssertEqual(inbox.card("e1", feed: [feed], or: posted.card).likeCount, 5, "the Town feed's card first")
    }

    /// Your Event waiting for Review (BP app break-it 03): its answer is asked once for all, and the row says it. Yes
    /// makes it live, no turns it down, each said once more on the pill; one deleted goes; a failed read keeps all.
    func testReviewsAnswerReachesYourEventsRow() async {
        let keep = UserDefaults(suiteName: "NewEventTests")!
        keep.removePersistentDomain(forName: "NewEventTests")
        let inbox = HelloInbox(keep: keep)
        func waiting(_ id: String) -> HelloItem.What {
            .posted(.init(eventId: id, title: "Pint Night", photo: nil, live: false, eventDate: "2026-11-30",
                          startTime: "19:00", location: "Bad Habit Brewing"))
        }
        for id in ["yes", "no", "gone", "still"] { inbox.add(waiting(id)) }
        inbox.add(.posted(.init(eventId: "live", title: "Porch concert", photo: nil, live: true, eventDate: "2026-11-30",
                                startTime: "19:00", location: "")))
        for item in inbox.items { inbox.tell(item.id) }
        let row = inbox.items[0].row(town: [])
        XCTAssertEqual(row.words, "shared Pint Night. It goes up once it's checked.")
        XCTAssertEqual(row.picture, .clock, "waiting: the clock, not the tick")

        await inbox.freshen(status: { _ in nil }, read: { _ in nil })
        XCTAssertEqual(inbox.items.count, 5, "a failed read keeps every row")

        var asked: [[String]] = []
        await inbox.freshen(status: { asked.append($0); return ["yes": "approved", "no": "rejected", "still": "pending"] },
                            read: { _ in nil })
        XCTAssertEqual(asked, [["yes", "no", "gone", "still"]], "one read for all waiting, none for a live one")
        func posted(_ id: String) -> (HelloItem.Posted, HelloItem)? {
            for item in inbox.items { if case .posted(let p) = item.what, p.eventId == id { return (p, item) } }
            return nil
        }
        XCTAssertNil(posted("gone"), "deleted while waiting: the row goes")
        let yes = try! XCTUnwrap(posted("yes"))
        XCTAssertTrue(yes.0.live)
        XCTAssertFalse(yes.1.told, "the pill says it once more")
        XCTAssertEqual(yes.1.row(town: []).words, "shared Pint Night.")
        XCTAssertEqual(yes.1.row(town: []).picture, .tick)
        XCTAssertEqual(yes.1.message(town: [])?.text, NewEventCopy.live)
        let no = try! XCTUnwrap(posted("no"))
        XCTAssertFalse(no.1.told)
        XCTAssertEqual(no.1.row(town: []).name, "Your event")
        XCTAssertEqual(no.1.row(town: []).words, "Pint Night didn't go up.")
        XCTAssertEqual(no.1.row(town: []).picture, .turnedDown)
        XCTAssertEqual(no.1.message(town: [])?.text, NewEventCopy.notLive)
        XCTAssertEqual(no.1.message(town: [])?.target, .newEvent(no.0))
        XCTAssertEqual(inbox.items.suffix(2).map(\.id), ["posted:yes", "posted:no"], "decided: to the top, stamped now")
        var draft = NewEventDraft(now: Date(timeIntervalSince1970: 1_900_000_000))
        draft.again(no.0, now: Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(draft.name, "Pint Night")
        XCTAssertEqual(draft.place, "Bad Habit Brewing")
        XCTAssertEqual(Town.day(draft.when), "2026-11-30")
        XCTAssertEqual(NewEventDraft.clock(draft.when), "19:00")
        let kept = draft.when
        draft.again(no.0, now: Date(timeIntervalSince1970: 1_900_000_000))
        XCTAssertEqual(draft.when, kept, "a day gone by keeps the time New post picked")
        XCTAssertTrue(try! XCTUnwrap(posted("still")).1.told, "still waiting: untouched")

        asked = []
        await inbox.freshen(status: { asked.append($0); return [:] }, read: { _ in nil })
        XCTAssertEqual(asked, [["still"]], "a decided one isn't asked again")
        let reread = HelloInbox(keep: keep)
        XCTAssertEqual(reread.items.count, 3, "kept on the phone")
    }

    /// Your post left waiting by the instant check (BP app break-it 55): kept with no pill and no row, asked about with
    /// your Events, and turned down it gets the row "Your post didn't go up." once, opening New post with its words and
    /// photos. Let up or deleted, it goes, as before.
    func testAPostReviewTurnsDownGetsItsRowOnce() async throws {
        let keep = UserDefaults(suiteName: "NewEventTests.post")!
        keep.removePersistentDomain(forName: "NewEventTests.post")
        let inbox = HelloInbox(keep: keep)
        let photo = try XCTUnwrap(URL(string: "https://example.com/p.jpg"))
        func waiting(_ id: String) -> HelloItem.What {
            var draft = NewPostDraft()
            draft.words = "Lost cat near the Middy"
            return .post(HelloItem.Post(PostOutbox.Sent(id: id, draft: draft, photos: [], name: "Ana", picture: nil,
                                                        photoURL: photo, morePhotos: [photo]), up: false, waiting: true))
        }
        for id in ["no", "yes", "gone", "still"] { inbox.add(waiting(id)) }
        XCTAssertNil(inbox.next, "waiting: no pill")
        XCTAssertEqual(inbox.recent(now: Date()), [], "waiting: no row")

        var asked: [[String]] = []
        await inbox.freshen(status: { asked.append($0); return ["no": "rejected", "yes": "approved", "still": "pending"] },
                            read: { _ in nil })
        XCTAssertEqual(asked, [["no", "yes", "gone", "still"]], "asked with your Events, in one read")
        XCTAssertEqual(inbox.items.map(\.id), ["post:still", "post:no"], "let up or deleted: gone; turned down: on top")
        let no = try XCTUnwrap(inbox.items.last)
        XCTAssertEqual(inbox.recent(now: Date()).map(\.id), ["post:no"], "the bell's one row")
        XCTAssertEqual(no.row(town: []).name, "Your post")
        XCTAssertEqual(no.row(town: []).words, "didn't go up.")
        XCTAssertEqual(no.row(town: []).picture, .place(photo), "its picture")
        guard case .post(let post) = no.what else { return XCTFail("a post") }
        XCTAssertEqual(post.words, "Lost cat near the Middy")
        XCTAssertEqual(post.photos, [photo, photo])
        XCTAssertEqual(no.bell, .hello(.postAgain(post)), "New post with its words and photos")
        XCTAssertEqual(no.message(town: [])?.target, .postAgain(post))
        XCTAssertEqual(inbox.next?.id, "post:no", "said once on the pill, as an Event's")

        inbox.toldAll()
        asked = []
        await inbox.freshen(status: { asked.append($0); return ["still": "rejected"] }, read: { _ in nil })
        XCTAssertEqual(asked, [["still"]], "a decided one isn't asked again")
        XCTAssertEqual(inbox.recent(now: Date()).filter { $0.id == "post:no" }.count, 1, "its row once")
        XCTAssertEqual(HelloInbox(keep: keep).items.count, 2, "kept on the phone")
    }

    /// The Review read sends only real Event ids (BP app backlog 98): a sample bell's made-up id sends no read at all,
    /// so the server never refuses one.
    func testReviewReadSendsOnlyRealEventIDs() {
        let real = "3F2504E0-4F89-11D3-9A0C-0305E82C3301"
        XCTAssertEqual(CommunityAPI.statusIDs([real]), "in.(\(real))")
        XCTAssertNil(CommunityAPI.statusIDs(["e1", real]), "one made-up id: no read")
        XCTAssertNil(CommunityAPI.statusIDs(["sample-quiz", "sample-swap"]))
        XCTAssertNil(CommunityAPI.statusIDs([]))
    }

    /// The bell's Event card read asks the server only for a real Event id (BP app backlog 105).
    func testBellCardReadAsksOnlyForARealEventID() async {
        let server = FakeServer()
        let api = CommunityAPI(Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send))
        _ = await api.eventCard(id: "sample-swap")
        XCTAssertTrue(server.requests.isEmpty, "a made-up id: no read")
        _ = await api.eventCard(id: "3F2504E0-4F89-11D3-9A0C-0305E82C3301")
        XCTAssertEqual(server.requests.last?.url?.lastPathComponent, "get_event_card")
    }

    /// An Event page's and a Profile's reads too: a sample's id is answered empty, never sent (BP app backlog 145).
    func testAMadeUpIDIsNeverSent() async throws {
        let server = FakeServer()
        let db = Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send)
        let api = CommunityAPI(db)
        func readAll(_ id: String) async {
            _ = await api.parts(event: id)
            _ = await api.morePlaces(event: id)
            _ = await api.playerStats(event: id)
            _ = try? await api.eventGoing(id)
            _ = try? await api.personPosts(id)
            _ = try? await ProfileAPI(db).getProfile(id)
        }
        await readAll("sample-swap")
        XCTAssertTrue(server.requests.isEmpty, "a made-up id: no read")
        let going = try await api.eventGoing("sample-swap")
        XCTAssertEqual(going, [], "empty, not a failure")
        await readAll("3F2504E0-4F89-11D3-9A0C-0305E82C3301")
        XCTAssertEqual(server.requests.count, 6, "a real one asks each time")
    }

    // MARK: New post (town-feed 29)

    func testPostLightsUpWithWordsOrAPhoto() {
        var draft = NewPostDraft()
        XCTAssertFalse(draft.ready(photo: false))
        XCTAssertTrue(draft.ready(photo: true), "a photo alone")
        draft.words = "  \n "
        XCTAssertFalse(draft.ready(photo: false), "blank words")
        draft.words = "Sledding?"
        XCTAssertTrue(draft.ready(photo: false))
    }

    func testWordsAreBigWhileShortWithNoPhoto() {
        var draft = NewPostDraft()
        draft.words = String(repeating: "a", count: NewPostDraft.bigUntil)
        XCTAssertTrue(draft.big(photo: false))
        XCTAssertFalse(draft.big(photo: true), "a photo makes them small")
        draft.words += "a"
        XCTAssertFalse(draft.big(photo: false), "past 85 letters")
    }

    func testPostSendsTheTrimmedWordsPlaceAndTaggedFriends() {
        var draft = NewPostDraft()
        draft.words = "  Burger night \n"
        draft.place = " Sal's "
        draft.tagged = [Neighbor(userId: "u2", displayName: "Sam Lee", avatarUrl: nil, since: nil, relation: .friends,
                                 mutualFriends: 0)]
        XCTAssertEqual(draft.input(id: "p1", photos: ["https://x/p1.jpg"], aspect: 0.8),
                       NewPostInput(id: "p1", words: "Burger night", imageURL: "https://x/p1.jpg", aspect: 0.8,
                                    place: "Sal's", friendsOnly: false, tagged: ["u2"]))
        XCTAssertNil(draft.input(id: "p1", photos: [], aspect: 0.8).aspect, "no photo, no shape")
        draft.friendsOnly = true
        draft.place = "  "
        let friends = draft.input(id: "p1", photos: [], aspect: nil)
        XCTAssertTrue(friends.friendsOnly)
        XCTAssertNil(friends.place, "a blank Place is none")
        XCTAssertEqual(draft.line(name: "Jesse"), "Jesse is with Sam Lee.")
    }

    func testLongWordsAreCutAtTheChecksLimit() {
        var draft = NewPostDraft()
        draft.words = String(repeating: "a", count: 2500)
        XCTAssertEqual(draft.text.count, NewPostDraft.wordsLimit)
    }

    /// A photo is cut from its middle into Instagram's limits, 4:5 tall to 1.91:1 wide; one inside
    /// them keeps its shape.
    func testAPhotoIsCutIntoInstagramsLimits() {
        XCTAssertEqual(NewPostDraft.aspect(CGSize(width: 1000, height: 3000)), 0.8)
        XCTAssertEqual(NewPostDraft.aspect(CGSize(width: 4000, height: 1000)), 1.91)
        XCTAssertEqual(NewPostDraft.aspect(CGSize(width: 1200, height: 900)), 4.0 / 3.0, accuracy: 1e-9)
        XCTAssertEqual(NewPostDraft.cropRect(CGSize(width: 1000, height: 3000)), CGRect(x: 0, y: 875, width: 1000, height: 1250))
        let wide = NewPostDraft.cropRect(CGSize(width: 4000, height: 1000))
        XCTAssertEqual(wide.width, 1910, accuracy: 1)
        XCTAssertEqual(wide.midX, 2000, accuracy: 1, "from the middle")
        XCTAssertEqual(wide.height, 1000)
        XCTAssertEqual(NewPostDraft.cropRect(CGSize(width: 1200, height: 900)), CGRect(x: 0, y: 0, width: 1200, height: 900))
    }

    /// The Event chip shares an Event with New post's words as its description.
    func testAnEventCarriesThePostsWordsAsItsDescription() {
        var draft = NewEventDraft(now: town("2026-11-01 15:00"))
        draft.name = "Sledding"
        draft.place = "Millstream Park"
        draft.about = "  Bring a sled "
        XCTAssertEqual(draft.input(id: "e1", imageURL: nil).description, "Bring a sled")
        draft.about = " "
        XCTAssertNil(draft.input(id: "e1", imageURL: nil).description)
    }

    // MARK: Repeat (BP app backlog 100)

    private func repeating(_ repeats: EventRepeat, from start: String, until end: String? = nil) -> NewEventDraft {
        var draft = NewEventDraft(now: town("2026-12-20 15:00"))
        draft.name = "Holiday Lights Walk"
        draft.place = "Millstream Park"
        draft.when = town(start)
        draft.repeats = repeats
        draft.repeatEnd = end.map { town($0) }
        return draft
    }

    private func days(_ draft: NewEventDraft) -> [String] { draft.dates.map(Town.day) }

    func testAnEventDoesNotRepeatUntilPicked() {
        let draft = NewEventDraft(now: town("2026-12-20 15:00"))
        XCTAssertEqual(draft.repeats, .never)
        XCTAssertEqual(draft.dates, [draft.when])
        XCTAssertNil(draft.input(id: "e1", imageURL: nil).series)
        XCTAssertEqual(EventRepeat.allCases.map(\.words),
                       ["Does not repeat", "Every day", "Every week", "Every 2 weeks", "Every month"])
    }

    func testEveryWeekRunsThreeMonthsWithNoEndDayPicked() {
        let dates = days(repeating(.weekly, from: "2026-12-26 18:00"))
        XCTAssertEqual(dates.count, 13)
        XCTAssertEqual(dates.prefix(3), ["2026-12-26", "2027-01-02", "2027-01-09"])
        XCTAssertEqual(dates.last, "2027-03-20", "the last Saturday on or before Mar 26, 3 months after")
        XCTAssertEqual(days(repeating(.biweekly, from: "2026-12-26 18:00")),
                       ["2026-12-26", "2027-01-09", "2027-01-23", "2027-02-06", "2027-02-20", "2027-03-06", "2027-03-20"])
    }

    func testEndRepeatsDayIsCountedAndStaysInsideThreeMonths() {
        XCTAssertEqual(days(repeating(.weekly, from: "2026-12-26 18:00", until: "2027-01-09 00:00")),
                       ["2026-12-26", "2027-01-02", "2027-01-09"], "End repeat's own day counts")
        XCTAssertEqual(days(repeating(.weekly, from: "2026-12-26 18:00", until: "2027-06-01 00:00")).last, "2027-03-20",
                       "never past 3 months")
        XCTAssertEqual(days(repeating(.weekly, from: "2026-12-26 18:00", until: "2026-12-01 00:00")), ["2026-12-26"],
                       "an end before the start is the start")
    }

    func testEveryDayForThreeMonthsSavesWholeAtTheSameClock() {
        let draft = repeating(.daily, from: "2027-06-01 19:00")
        XCTAssertEqual(draft.dates.count, 93, "Jun 1 to Sep 1, both counted")
        XCTAssertTrue(draft.dates.allSatisfy { NewEventDraft.clock($0) == "19:00" })
        let fall = repeating(.weekly, from: "2027-03-06 19:00")
        XCTAssertEqual(fall.dates.map(NewEventDraft.clock), Array(repeating: "19:00", count: fall.dates.count),
                       "the clock holds across the change to daylight time on Mar 14")
    }

    func testEveryMonthKeepsTheDayNumberAndSkipsAMonthWithoutIt() {
        XCTAssertEqual(days(repeating(.monthly, from: "2027-01-31 10:00")), ["2027-01-31", "2027-03-31"],
                       "no Feb 31; Apr 30 is 3 months after")
        XCTAssertEqual(days(repeating(.monthly, from: "2027-01-15 10:00")),
                       ["2027-01-15", "2027-02-15", "2027-03-15", "2027-04-15"])
    }

    func testEachDateGoesOutAsItsOwnEventInOneSeries() {
        var draft = repeating(.weekly, from: "2026-12-26 18:00")
        draft.ends = true
        draft.end = town("2026-12-26 20:00")
        let second = draft.dates[1]
        let input = draft.input(id: "e2", imageURL: "https://example.com/e2.jpg", at: second, series: "s1")
        XCTAssertEqual(input.id, "e2")
        XCTAssertEqual(input.eventDate, "2027-01-02")
        XCTAssertEqual(input.startTime, "18:00")
        XCTAssertEqual(input.series, "s1")
        XCTAssertEqual(input.endAt, ISO8601DateFormatter().string(from: town("2027-01-02 20:00")), "its own end, 2 hours on")
        XCTAssertEqual(input.title, "Holiday Lights Walk")
    }

    func testTheDaysTenCountsASeriesOnce() {
        XCTAssertEqual(CommunityAPI.counted([("a", nil), ("b", "s1"), ("c", "s1"), ("d", "s1"), ("e", nil)]), 3)
        XCTAssertEqual(CommunityAPI.counted((0..<92).map { ("d\($0)", "s1") }), 1, "an Every day series is one")
    }

    /// feed-learns 17: Post first reads claim_submit's own count, your rows the check took in the last 24 hours, ten at most.
    func testTheDayLimitReadsYourCheckedRowsOfTheLastDay() {
        let now = ISO8601DateFormatter().date(from: "2026-12-02T15:30:00Z")!
        let query = CommunityAPI.checkedQuery(uid: "u1", now: now)
        XCTAssertEqual(Supabase.encode(query),
                       "select=id,series_id&submitted_by=eq.u1&as_place=is.null&as_page=is.null&checked_at=gt.2026-12-01T15:30:00Z&limit=1000")
        XCTAssertEqual(NewEventCopy.dayLimit, "You've posted 10 times today. Try again later.")
    }

    /// business-accounts 09: posting as your Place, the count is the Place's, not yours.
    func testAPlacesEventAtItselfShowsItsNameAlone() {
        XCTAssertEqual(TownPost.line(name: "Holistic Flower Farm", with: [], at: "Holistic Flower Farm"), "Holistic Flower Farm")
        XCTAssertEqual(TownPost.line(name: "Jesse", with: [], at: "Sal's"), "Jesse is at Sal's.")
    }

    func testTheDayLimitAsAPlaceReadsThePlacesRows() {
        let now = ISO8601DateFormatter().date(from: "2026-12-02T15:30:00Z")!
        let place = PostingAs(kind: .place, id: "own-cafe", name: "Own Cafe")
        XCTAssertEqual(Supabase.encode(CommunityAPI.checkedQuery(uid: "u1", now: now, asPlace: place)),
                       "select=id,series_id&as_place=eq.own-cafe&checked_at=gt.2026-12-01T15:30:00Z&limit=1000")
        let page = PostingAs(kind: .page, id: "p1", name: "Joetown Rocks")
        XCTAssertEqual(Supabase.encode(CommunityAPI.checkedQuery(uid: "u1", now: now, asPlace: page)),
                       "select=id,series_id&as_page=eq.p1&checked_at=gt.2026-12-01T15:30:00Z&limit=1000")
    }
}
