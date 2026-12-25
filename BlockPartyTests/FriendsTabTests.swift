//
//  FriendsTabTests.swift
//  BlockPartyTests — what the Friends tab reads from the session's models (BP app codebase-health-4 04,
//  codebase-health-5 05): Friends are going, the Town feed's cards then the calendar's friend games
//  (`EventCalendarModel.friendsGoing`); the page's rows and the faces row's contacts (friends 21).
//

import XCTest
@testable import BlockParty

@MainActor
final class FriendsTabTests: XCTestCase {
    private let sam = FeedFriend(name: "Sam", photo: nil)
    private let ana = FeedFriend(name: "Ana", photo: nil)
    private let day = Town.day(Date().addingTimeInterval(2 * 86_400))

    private func event(_ id: String, game: Bool, friends: [FeedFriend]) -> DailyEvent {
        var row = UpcomingEvent(id: id, title: id, eventDate: day, startTime: "7 PM", location: nil, goingCount: 0,
                                createdAt: "")
        if game {
            row.game = try! JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Hockey", "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Sartell", "short": "Sartell"}]}
            """.utf8))
        }
        var event = YouCalendar.event(from: row)!
        event.item.hostName = "Apollo"
        event.item.friendsGoing = friends
        return event
    }

    /// The feed's cards first, then each game a friend is Going to that the feed leaves out: never one the feed
    /// shows, one you hid, or one no friend is going to.
    func testFriendsAreGoingIsTheFeedThenItsMissingFriendGames() async throws {
        let calendar = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send))
        let concert = event("concert", game: false, friends: [sam])
        calendar.show([event("in-feed", game: true, friends: [sam]), event("game", game: true, friends: [ana]),
                       event("hidden", game: true, friends: [ana]), event("no-friends", game: true, friends: []),
                       concert], now: Date())
        let hides = FeedHides(choose: { _ in nil }, readMuted: { [] }, deletePost: { _ in })
        await hides.hide(id: "hidden", host: "Apollo", mute: false)
        await hides.hide(id: "elsewhere", host: "Library", mute: false)
        let feed = [concert.item, try XCTUnwrap(calendar.events?.first { $0.id == "in-feed" }).item]

        let going = calendar.friendsGoing(feed: feed, hides: hides, now: Date())

        XCTAssertEqual(going.map(\.item.id), ["concert", "in-feed", "game"])
    }

    private func person(_ name: String, _ relation: Neighbor.Relation = .friends) -> Neighbor {
        Neighbor(userId: name, displayName: name, avatarUrl: nil, since: nil, relation: relation, mutualFriends: 0)
    }

    /// Friends 21 (Jesse picked A): with nobody yet, no Invite friends line; the ways-in card comes first and Suggested
    /// for you under it, five at most. With friends, the card goes back to the foot.
    func testNobodyYetPutsTheWaysCardOverSuggestions() {
        let suggested = (1...7).map { person("s\($0)", .stranger) }
        XCTAssertEqual(FriendsHomePage.pageRowIDs(suggested: suggested),
                       ["ways", "title:Suggested for you"] + (1...5).map { "suggestion:s\($0)" })
        XCTAssertEqual(FriendsHomePage.pageRowIDs(), ["ways"], "nobody and no suggestions: the card alone")
        XCTAssertEqual(FriendsHomePage.pageRowIDs(friends: [person("ana")], suggested: [person("s1", .stranger)]),
                       ["title:Your friends", "friend:ana", "title:Suggested for you", "suggestion:s1", "ways"])
    }

    /// The faces row's contacts: only those with a phone number, a photo first then A to Z, a number saved twice once,
    /// twenty at most.
    func testFacesRowShowsPhotoContactsFirst() {
        func contact(_ name: String, phone: String?, photo: Bool, code: String? = nil) -> PhoneContact {
            PhoneContact(id: name, name: name, phone: phone, thumbnail: photo ? Data([1]) : nil,
                         phoneCodes: [code ?? name])
        }
        let picked = FriendsFacesPick.faces([
            contact("Zoe", phone: "1", photo: true), contact("Amy", phone: "2", photo: false),
            contact("Ben", phone: nil, photo: true), contact("Cal", phone: "3", photo: true),
            contact("Cal again", phone: "3", photo: true, code: "Cal"),
        ])
        XCTAssertEqual(picked.map(\.contact.name), ["Cal", "Zoe", "Amy"])
        let many = (0..<30).map { contact(String(format: "P%02d", $0), phone: "\($0)", photo: false) }
        XCTAssertEqual(FriendsFacesPick.faces(many).count, 20)
    }

    /// Friends 22: a contact the kept match found on BlockParty shows first with Add (their neighbour), never the
    /// invite; one found by email alone shows too; two cards for one neighbour show once.
    func testFacesRowPutsContactsOnBlockPartyFirstWithAdd() {
        func contact(_ name: String, phone: String?, photo: Bool = false, email: String? = nil) -> PhoneContact {
            PhoneContact(id: name, name: name, phone: phone, thumbnail: photo ? Data([1]) : nil,
                         emailCodes: email.map { [$0] } ?? [], phoneCodes: phone.map { ["p" + $0] } ?? [])
        }
        let anna = person("anna", .stranger), ben = person("ben", .stranger)
        let found = [ContactsKept.Found(code: "p2", neighbor: anna), ContactsKept.Found(code: "ben@", neighbor: ben),
                     ContactsKept.Found(code: "p4", neighbor: anna)]
        let faces = FriendsFacesPick.faces([
            contact("Emma", phone: "1", photo: true), contact("Anna", phone: "2"),
            contact("Ben", phone: nil, email: "ben@"), contact("Anna work", phone: "4"), contact("Jake", phone: "3"),
        ], found: found)
        XCTAssertEqual(faces.map(\.contact.name), ["Anna", "Ben", "Emma", "Jake"])
        XCTAssertEqual(faces.map(\.neighbor?.id), ["anna", "ben", nil, nil], "on BlockParty: Add, not the invite")
        XCTAssertEqual(FriendsFacesPick.faces([contact("Anna", phone: "2")]).map(\.neighbor), [nil], "nothing kept: invite")
    }

    /// The invite badge's arrow is a template image in the catalog; a name that misses it draws an empty badge
    /// (BP app post-card 10).
    func testFacesRowsArrowIsInTheCatalog() {
        XCTAssertNotNil(UIImage(named: "Tabler/share-fat"))
    }

    /// Friends 22: today's kept match spends no check however often the row shows; with none kept the first visit
    /// spends one and the next nine none; a failed check leaves yesterday's match standing.
    func testFacesRowSpendsAtMostOneCheckADay() async {
        let keep = UserDefaults(suiteName: "FacesRowTest")!
        keep.removePersistentDomain(forName: "FacesRowTest")
        defer { keep.removePersistentDomain(forName: "FacesRowTest") }
        let anna = person("anna", .stranger)
        var checks = 0

        ContactsKept.keep([(code: "c1", neighbor: anna)], account: "me", day: "2026-12-21", keep: keep)
        for _ in 0..<10 {
            let found = await ContactsKept.forRow("me", today: "2026-12-21", keep: keep) { checks += 1; return [] }
            XCTAssertEqual(found.map(\.neighbor.id), ["anna"])
        }
        XCTAssertEqual(checks, 0, "today's match is kept")

        for _ in 0..<10 {
            _ = await ContactsKept.forRow("new", today: "2026-12-21", keep: keep) { checks += 1; return [] }
        }
        XCTAssertEqual(checks, 1, "none kept: one check, then no more that day")

        let found = await ContactsKept.forRow("me", today: "2026-12-22", keep: keep) {
            checks += 1
            throw SupabaseError(message: "contacts_limit", status: 400)
        }
        XCTAssertEqual(checks, 2)
        XCTAssertEqual(found.map(\.neighbor.id), ["anna"], "a failed check keeps yesterday's match")

        ContactsKept.note(["anna": .sent], account: "me", keep: keep)
        XCTAssertEqual(ContactsKept.read("me", keep: keep)?.found.first?.neighbor.relation, .sent, "a sent request is kept")
    }
}
